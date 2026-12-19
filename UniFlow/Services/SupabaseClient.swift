import Foundation
import Security

/// Public project configuration only. Never put a service_role or secret key here.
enum UniFlowConfiguration {
  static let supabaseURL = ""
  static let publishableKey = ""
}

enum KeychainStore {
  static let service = (Bundle.main.bundleIdentifier ?? "de.uniflow.ios") + ".auth"
  static func read(_ account: String) -> Data? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
      kSecAttrAccount as String: account, kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var result: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
    return result as? Data
  }
  static func save(_ data: Data?, account: String) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    guard let data else {
      SecItemDelete(query as CFDictionary)
      return
    }
    let status = SecItemUpdate(
      query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    if status == errSecItemNotFound {
      var entry = query
      entry[kSecValueData as String] = data
      entry[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      guard SecItemAdd(entry as CFDictionary, nil) == errSecSuccess else {
        throw AppError.message("Anmeldung konnte nicht sicher gespeichert werden.")
      }
    } else if status != errSecSuccess {
      throw AppError.message("Schlüsselbund konnte nicht aktualisiert werden.")
    }
  }
}

@MainActor final class SupabaseClient {
  var baseURL: String
  var key: String
  private(set) var session: JSONValue?
  private var refreshTask: Task<Void, Error>?
  var userID: String { session?["user"].string("id") ?? "" }
  var email: String { session?["user"].string("email") ?? "" }
  var configured: Bool { URL(string: baseURL)?.scheme == "https" && !key.isEmpty }
  private var keychainAccount: String { "session:" + baseURL }
  init() {
    baseURL =
      UserDefaults.standard.string(forKey: "supabaseURL") ?? UniFlowConfiguration.supabaseURL
    key = UserDefaults.standard.string(forKey: "supabaseKey") ?? UniFlowConfiguration.publishableKey
    if let data = KeychainStore.read("session:" + baseURL) {
      session = try? JSONDecoder().decode(JSONValue.self, from: data)
    }
  }
  func configure(url: String, key: String) throws {
    let clean = url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(
      in: CharacterSet(charactersIn: "/"))
    guard let parsed = URL(string: clean), parsed.scheme == "https", parsed.host != nil,
      parsed.user == nil, parsed.query == nil,
      !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      throw AppError.message(
        "Bitte eine gültige HTTPS-Projekt-URL und den öffentlichen Supabase-Key eingeben.")
    }
    guard !key.hasPrefix("sb_secret_") else {
      throw AppError.message("Hier gehört der öffentliche Publishable-Key hinein.")
    }
    baseURL = clean
    self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
    UserDefaults.standard.set(baseURL, forKey: "supabaseURL")
    UserDefaults.standard.set(self.key, forKey: "supabaseKey")
    session = nil
    if let data = KeychainStore.read(keychainAccount) {
      session = try? JSONDecoder().decode(JSONValue.self, from: data)
    }
  }
  func request(
    _ path: String, method: String = "GET", body: JSONValue? = nil, query: [URLQueryItem] = [],
    auth: Bool = true, prefer: String? = nil
  ) async throws -> JSONValue {
    if auth { try await ensureSession() }
    return try await perform(
      path, method: method, body: body, query: query, auth: auth, prefer: prefer)
  }
  private func perform(
    _ path: String, method: String, body: JSONValue?, query: [URLQueryItem], auth: Bool,
    prefer: String?
  ) async throws -> JSONValue {
    guard configured, var components = URLComponents(string: baseURL + path) else {
      throw AppError.message("Supabase ist noch nicht eingerichtet.")
    }
    if !query.isEmpty { components.queryItems = query }
    guard let url = components.url else { throw AppError.message("Ungültige Anfrage.") }
    var req = URLRequest(url: url)
    req.httpMethod = method
    req.timeoutInterval = path.contains("/functions/") ? 90 : 30
    req.setValue(key, forHTTPHeaderField: "apikey")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if auth, let token = session?.string("access_token"), !token.isEmpty {
      req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    }
    if let prefer { req.setValue(prefer, forHTTPHeaderField: "Prefer") }
    if let body { req.httpBody = try JSONEncoder().encode(body) }
    let (bytes, response) = try await URLSession.shared.data(for: req)
    guard let response = response as? HTTPURLResponse else {
      throw AppError.message("Keine Serverantwort.")
    }
    let value = (try? JSONDecoder().decode(JSONValue.self, from: bytes)) ?? .null
    guard (200..<300).contains(response.statusCode) else {
      if path == "/rest/v1/private_workspaces" && response.statusCode == 409 {
        throw AppError.conflict
      }
      throw AppError.message(
        value.string(
          "msg",
          value.string(
            "message",
            value.string(
              "error_description", value.string("error", "Serverfehler \(response.statusCode)")))))
    }
    return value
  }
  func sendCode(_ email: String) async throws {
    _ = try await request(
      "/auth/v1/otp", method: "POST",
      body: .object([
        "email": .string(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()),
        "create_user": .bool(true),
      ]), auth: false)
  }
  func verify(email: String, code: String) async throws {
    let value = try await request(
      "/auth/v1/verify", method: "POST",
      body: .object([
        "email": .string(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()),
        "token": .string(code), "type": .string("email"),
      ]), auth: false)
    try accept(value)
  }
  private func accept(_ value: JSONValue) throws {
    guard !value.string("access_token").isEmpty, !value["user"].string("id").isEmpty else {
      throw AppError.message("Die Anmeldung war unvollständig.")
    }
    var value = value
    if value["expires_at"] == .null {
      value["expires_at"] = .number(Date().timeIntervalSince1970 + value.number("expires_in", 3600))
    }
    try KeychainStore.save(JSONEncoder().encode(value), account: keychainAccount)
    session = value
  }
  func ensureSession() async throws {
    guard let session else { throw AppError.message("Bitte zuerst anmelden.") }
    if session.number("expires_at") > Date().timeIntervalSince1970 + 60 { return }
    if let refreshTask { return try await refreshTask.value }
    let token = session.string("refresh_token")
    let task = Task { @MainActor in
      let result = try await perform(
        "/auth/v1/token", method: "POST", body: .object(["refresh_token": .string(token)]),
        query: [URLQueryItem(name: "grant_type", value: "refresh_token")], auth: false, prefer: nil)
      try accept(result)
    }
    refreshTask = task
    do {
      try await task.value
      refreshTask = nil
    } catch {
      refreshTask = nil
      throw error
    }
  }
  func signOut() async throws {
    if session != nil { _ = try await request("/auth/v1/logout", method: "POST") }
    try KeychainStore.save(nil, account: keychainAccount)
    session = nil
  }
  func select(_ table: String, query: [URLQueryItem] = []) async throws -> [Record] {
    try await request("/rest/v1/" + table, query: query).array.map { Record(raw: $0) }
  }
  func rpc(_ name: String, _ arguments: [String: JSONValue] = [:]) async throws -> JSONValue {
    try await request("/rest/v1/rpc/" + name, method: "POST", body: .object(arguments))
  }
  func function(_ name: String, _ arguments: [String: JSONValue]) async throws -> JSONValue {
    try await request("/functions/v1/" + name, method: "POST", body: .object(arguments))
  }
  func upsert(_ table: String, fields: [String: JSONValue], conflict: String = "user_id")
    async throws
  {
    _ = try await request(
      "/rest/v1/" + table, method: "POST", body: .object(fields),
      query: [URLQueryItem(name: "on_conflict", value: conflict)],
      prefer: "resolution=merge-duplicates")
  }
}
