import CryptoKit
import Foundation
import SwiftUI
import UIKit

private struct WorkspaceCache: Codable {
  var workspace: Workspace
  var revision: String?
  var dirty: Bool
}

@MainActor final class AppStore: ObservableObject {
  @Published var prize: UFPrize?
  @Published var workspace = Workspace.empty
  @Published var signedIn = false
  @Published var localMode = false
  @Published var ready = false
  @Published var busy = false
  @Published var status = "Nicht verbunden"
  @Published var error: String?
  @Published var conflict = false
  @Published var premium = false
  @Published var admin = false
  @Published var hasUnsavedChanges = false
  let client = SupabaseClient()
  var aiConsent: Bool {
    get { UserDefaults.standard.bool(forKey: "aiConsent:" + client.baseURL + ":" + client.userID) }
    set {
      objectWillChange.send()
      UserDefaults.standard.set(
        newValue, forKey: "aiConsent:" + client.baseURL + ":" + client.userID)
    }
  }
  private var revision: String?
  private var generation = 0
  private var saving = false
  private var saveTask: Task<Void, Never>?
  private var notificationTask: Task<Void, Never>?
  private var cacheURL: URL {
    let directory = FileManager.default.urls(
      for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
        "UniFlow", isDirectory: true)
    let owner = localMode ? "local" : client.baseURL + ":" + client.userID
    let hash = SHA256.hash(data: Data(owner.utf8)).map { String(format: "%02x", $0) }.joined()
    return directory.appendingPathComponent(hash + ".json")
  }
  func start() async {
    signedIn = !client.userID.isEmpty
    if signedIn { await loadAccount() }
  }
  func configure(url: String, key: String) async {
    do {
      try client.configure(url: url, key: key)
      await start()
    } catch { self.error = error.localizedDescription }
  }
  func login(email: String, code: String) async throws {
    try await client.verify(email: email, code: code)
    signedIn = true
    localMode = false
    await loadAccount()
  }
  func useLocally() {
    localMode = true
    signedIn = false
    revision = nil
    conflict = false
    hasUnsavedChanges = false
    workspace = .empty
    restoreCache()
    ready = true
    status = "Auf diesem Gerät"
  }
  private func restoreCache() {
    if let data = try? Data(contentsOf: cacheURL),
      let cache = try? JSONDecoder().decode(WorkspaceCache.self, from: data)
    {
      workspace = cache.workspace.normalized()
      revision = cache.revision
      hasUnsavedChanges = cache.dirty
    }
  }
  private func persist() throws {
    try FileManager.default.createDirectory(
      at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    let data = try JSONEncoder().encode(
      WorkspaceCache(workspace: workspace, revision: revision, dirty: hasUnsavedChanges))
    try data.write(to: cacheURL, options: [.atomic, .completeFileProtectionUnlessOpen])
  }
  func loadAccount() async {
    ready = false
    workspace = .empty
    revision = nil
    hasUnsavedChanges = false
    restoreCache()
    let cached = revision != nil || hasUnsavedChanges
    do {
      try await refreshRemote()
      ready = true
    } catch {
      ready = cached
      status = "Offline · lokale Kopie"
      self.error = error.localizedDescription
    }
    await refreshPrivileges()
  }
  func refreshPrivileges() async {
    guard signedIn else { return }
    do {
      let roles = try await client.select(
        "user_roles",
        query: [
          URLQueryItem(name: "user_id", value: "eq." + client.userID),
          URLQueryItem(name: "role", value: "eq.admin"),
        ])
      admin = !roles.isEmpty
      let own = try await client.select(
        "account_directory",
        query: [
          URLQueryItem(name: "user_id", value: "eq." + client.userID),
          URLQueryItem(name: "select", value: "premium"),
        ])
      premium = own.first?.b("premium") == true
    } catch { /* Optional privileges do not block access to the private workspace. */  }
  }
  private func refreshRemote(discard: Bool = false) async throws {
    let rows = try await client.select(
      "private_workspaces",
      query: [
        URLQueryItem(name: "user_id", value: "eq." + client.userID),
        URLQueryItem(name: "select", value: "payload,updated_at"),
      ])
    let remoteRevision = rows.first?.s("updated_at")
    if hasUnsavedChanges && !discard {
      if remoteRevision != revision {
        conflict = true
        status = "Synchronisationskonflikt"
        throw AppError.conflict
      }
      return
    }
    if let payload = rows.first?["payload"], payload != .null {
      let w = Workspace(raw: payload)
      try w.validate()
      workspace = w.normalized()
    } else {
      workspace = .empty
    }
    revision = remoteRevision
    hasUnsavedChanges = false
    conflict = false
    generation += 1
    ready = true
    status = "Synchronisiert"
    try persist()
  }
  func reloadDiscardingLocal() async {
    guard !saving else { return }
    saveTask?.cancel()
    busy = true
    do { try await refreshRemote(discard: true) } catch { self.error = error.localizedDescription }
    busy = false
  }
  func foreground() async {
    guard signedIn, ready, !busy, !saving, !conflict else { return }
    if hasUnsavedChanges {
      await sync()
    } else {
      do { try await refreshRemote() } catch { status = "Offline · lokale Kopie" }
    }
    await NotificationService.schedule(workspace)
  }
  func edit(_ change: (inout Workspace) -> Void) {
    guard ready, !busy else { return }
    var next = workspace
    change(&next)
    guard next != workspace else { return }
    LearningEngine.applyAwards(previous: workspace, next: &next)
    next["lastUpdate"] = .number(Dates.timestamp)
    guard next != workspace else { return }
    if next["learningSessions"].array.count > workspace["learningSessions"].array.count,
      let session = next.records("learningSessions").last
    {
      let events = next.records("scoreEvents")
      if let group = events.first(where: { $0.id == "study-minutes:" + session.id })?.s("groupId"),
        !group.isEmpty
      {
        let points = events.filter { $0.s("groupId") == group && $0.s("reversedAt").isEmpty }
          .reduce(0) { $0 + Int(max(0, $1.n("points"))) }
        if points > 0 {
          prize = UFPrize(id: group, moduleID: session.s("moduleId"), points: points)
        }
      }
    }
    workspace = next
    generation += 1
    hasUnsavedChanges = true
    if workspace["soundEffects"].bool { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    notificationTask?.cancel()
    notificationTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled, let self else { return }
      await NotificationService.schedule(self.workspace)
    }
    do { try persist() } catch {
      self.error = "Lokale Sicherung fehlgeschlagen: " + error.localizedDescription
    }
    if localMode {
      status = "Auf diesem Gerät"
      return
    }
    status = conflict ? "Synchronisationskonflikt" : "Änderungen ausstehend"
    saveTask?.cancel()
    saveTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(800))
      guard !Task.isCancelled else { return }
      await self?.sync()
    }
  }
  func sync() async {
    guard signedIn, ready, hasUnsavedChanges, !saving, !conflict else { return }
    saving = true
    status = "Speichert …"
    let snapshot = workspace
    let serial = generation
    do {
      let query = [URLQueryItem(name: "user_id", value: "eq." + client.userID)]
      // PATCH with exact revision provides an atomic compare-and-swap.
      let rows: JSONValue
      let updated = ISO8601DateFormatter()
      updated.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      let fields: [String: JSONValue] = [
        "user_id": .string(client.userID), "payload": snapshot.raw,
        "updated_at": .string(updated.string(from: Date())),
      ]
      if let revision {
        rows = try await client.request(
          "/rest/v1/private_workspaces", method: "PATCH", body: .object(fields),
          query: query + [URLQueryItem(name: "updated_at", value: "eq." + revision)],
          prefer: "return=representation")
      } else {
        // Insert only: a concurrently created cloud workspace must never be replaced.
        rows = try await client.request(
          "/rest/v1/private_workspaces", method: "POST", body: .object(fields),
          prefer: "return=representation")
      }
      guard let saved = rows.array.first else {
        conflict = true
        throw AppError.conflict
      }
      revision = saved.string("updated_at")
      hasUnsavedChanges = serial != generation
      try persist()
      status = hasUnsavedChanges ? "Änderungen ausstehend" : "Synchronisiert"
    } catch {
      if case AppError.conflict = error { conflict = true }
      self.error = error.localizedDescription
      status = conflict ? "Synchronisationskonflikt" : "Speichern fehlgeschlagen · lokal gesichert"
    }
    saving = false
    if !conflict && hasUnsavedChanges && generation != serial { await sync() }
  }
  func logout() async {
    saveTask?.cancel()
    if !localMode {
      await sync()
      guard !hasUnsavedChanges else {
        error =
          "Bitte die ausstehenden Änderungen synchronisieren oder als JSON exportieren, bevor du dich abmeldest."
        return
      }
      do { try await client.signOut() } catch {
        self.error = error.localizedDescription
        return
      }
    }
    signedIn = false
    localMode = false
    ready = false
    workspace = .empty
    revision = nil
    premium = false
    admin = false
    conflict = false
  }
  func save(_ collection: String, _ record: Record) { edit { $0.upsert(collection, record) } }
  func delete(_ collection: String, _ id: String) { edit { $0.remove(collection, id) } }
  func setValue(_ key: String, _ value: JSONValue) { edit { $0[key] = value } }
  func toggleTask(_ task: Record) {
    var next = task
    let done = task.s("completedAt").isEmpty
    next["completedAt"] = done ? .string(Dates.now) : .null
    next["updatedAt"] = .string(Dates.now)
    edit { w in
      w.upsert("studyTasks", next)
      LearningEngine.award(
        &w, id: "todo-completed:" + task.id, moduleID: task.s("moduleId"), type: "todo-completed",
        source: task.id, points: done ? task.n("points", 20) : 0, label: "Aufgabe erledigt")
    }
  }
  func importData(_ data: Data) throws {
    let imported = try JSONDecoder().decode(Workspace.self, from: data).normalized()
    edit { $0 = imported }
  }
}
