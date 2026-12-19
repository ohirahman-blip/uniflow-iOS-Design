import Foundation

/// Lossless workspace representation: unknown fields survive every iOS edit.
indirect enum JSONValue: Codable, Equatable, Sendable {
  case object([String: JSONValue])
  case array([JSONValue])
  case string(String)
  case number(Double)
  case bool(Bool)
  case null
  init(from decoder: Decoder) throws {
    let c = try decoder.singleValueContainer()
    if c.decodeNil() {
      self = .null
    } else if let x = try? c.decode(Bool.self) {
      self = .bool(x)
    } else if let x = try? c.decode(Double.self) {
      self = .number(x)
    } else if let x = try? c.decode(String.self) {
      self = .string(x)
    } else if let x = try? c.decode([String: JSONValue].self) {
      self = .object(x)
    } else {
      self = .array(try c.decode([JSONValue].self))
    }
  }
  func encode(to encoder: Encoder) throws {
    var c = encoder.singleValueContainer()
    switch self {
    case .object(let x): try c.encode(x)
    case .array(let x): try c.encode(x)
    case .string(let x): try c.encode(x)
    case .number(let x): try c.encode(x)
    case .bool(let x): try c.encode(x)
    case .null: try c.encodeNil()
    }
  }
  var object: [String: JSONValue] {
    if case .object(let x) = self { return x }
    return [:]
  }
  var array: [JSONValue] {
    if case .array(let x) = self { return x }
    return []
  }
  var string: String {
    if case .string(let x) = self { return x }
    return ""
  }
  var number: Double {
    if case .number(let x) = self { return x }
    return 0
  }
  var bool: Bool {
    if case .bool(let x) = self { return x }
    return false
  }
  subscript(_ key: String) -> JSONValue {
    get { object[key] ?? .null }
    set {
      var x = object
      x[key] = newValue
      self = .object(x)
    }
  }
  func string(_ key: String, _ fallback: String = "") -> String {
    let x = self[key]
    return x == .null ? fallback : x.string
  }
  func number(_ key: String, _ fallback: Double = 0) -> Double {
    self[key] == .null ? fallback : self[key].number
  }
  func bool(_ key: String, _ fallback: Bool = false) -> Bool {
    self[key] == .null ? fallback : self[key].bool
  }
  func records(_ key: String) -> [Record] { self[key].array.map { Record(raw: $0) } }
  static func strings(_ values: [String]) -> JSONValue { .array(values.map(JSONValue.string)) }
  static func records(_ values: [Record]) -> JSONValue { .array(values.map(\.raw)) }
}

struct Record: Identifiable, Equatable, Codable, Sendable {
  var raw: JSONValue
  init(raw: JSONValue = .object([:])) { self.raw = raw }
  init(_ fields: [String: JSONValue]) { raw = .object(fields) }
  init(from decoder: Decoder) throws { raw = try JSONValue(from: decoder) }
  func encode(to encoder: Encoder) throws { try raw.encode(to: encoder) }
  var id: String {
    raw.string("id", raw.string("key", raw.string("friend_id", raw.string("user_id"))))
  }
  subscript(_ key: String) -> JSONValue {
    get { raw[key] }
    set { raw[key] = newValue }
  }
  func s(_ key: String, _ fallback: String = "") -> String { raw.string(key, fallback) }
  func n(_ key: String, _ fallback: Double = 0) -> Double { raw.number(key, fallback) }
  func b(_ key: String, _ fallback: Bool = false) -> Bool { raw.bool(key, fallback) }
  var name: String { s("name", s("title")) }
  static func uid() -> String { UUID().uuidString.lowercased() }
}

struct Workspace: Codable, Equatable, Sendable {
  var raw: JSONValue
  init(raw: JSONValue) { self.raw = raw }
  init(from decoder: Decoder) throws {
    raw = try JSONValue(from: decoder)
    try validate()
  }
  func encode(to encoder: Encoder) throws { try raw.encode(to: encoder) }
  func validate() throws {
    guard case .object = raw else { throw AppError.message("Ungültiger Workspace.") }
    for key in ["degrees", "semesters", "modules", "offerings"] {
      guard case .array = raw[key] else { throw AppError.message("Im Workspace fehlt \(key).") }
    }
    guard raw.number("version", 2) <= 2 else {
      throw AppError.message("Dieser Workspace benötigt eine neuere iOS-App.")
    }
  }
  subscript(_ key: String) -> JSONValue {
    get { raw[key] }
    set { raw[key] = newValue }
  }
  func records(_ key: String) -> [Record] { raw.records(key) }
  mutating func set(_ key: String, _ rows: [Record]) { raw[key] = .records(rows) }
  mutating func upsert(_ key: String, _ row: Record) {
    var rows = records(key)
    if let index = rows.firstIndex(where: { $0.id == row.id }) {
      rows[index] = row
    } else {
      rows.append(row)
    }
    set(key, rows)
  }
  mutating func remove(_ key: String, _ id: String) {
    set(key, records(key).filter { $0.id != id })
  }
  var activeDegreeID: String { raw.string("activeDegreeId") }
  var activeSemesterID: String { raw.string("activeSemesterId") }
  var degree: Record? { records("degrees").first { $0.id == activeDegreeID } }
  var semester: Record? { records("semesters").first { $0.id == activeSemesterID } }
  var modules: [Record] {
    records("modules").filter { $0.s("degreeId") == activeDegreeID && !$0.b("hidden") }
  }
  func module(_ id: String) -> Record {
    records("modules").first { $0.id == id }
      ?? Record(["id": .string(id), "name": .string("Freies Lernen"), "color": .string("#EC9A83")])
  }
  static var empty: Workspace {
    var v: [String: JSONValue] = [
      "version": .number(2), "profile": .string(""), "activeDegreeId": .string(""),
      "activeSemesterId": .string(""), "theme": .string("dark"), "firstHour": .number(0),
      "lastHour": .number(24), "lastUpdate": .number(0), "weekEndDay": .number(4),
    ]
    for key in [
      "degrees", "semesters", "modules", "offerings", "assessments", "creditGoals",
      "learningCheckins", "lessonTopics", "learningSessions", "learningPlans", "studyTasks",
      "scoreEvents", "alternatives", "streakDays",
    ] { v[key] = .array([]) }
    return Workspace(raw: .object(v))
  }
  var passedCredits: Double {
    modules.filter { ["passed", "recognized"].contains($0.s("status")) && $0.b("counted", true) }
      .reduce(0) { $0 + $1.n("credits") }
  }
  var average: Double? {
    let graded = modules.filter { $0.s("status") == "passed" && $0.b("counted", true) }.compactMap {
      m -> (Double, Double)? in
      guard let g = Double(m.s("grade").replacingOccurrences(of: ",", with: ".")), g > 0,
        m.n("credits") > 0
      else { return nil }
      return (g, m.n("credits"))
    }
    let weight = graded.reduce(0) { $0 + $1.1 }
    return weight > 0 ? graded.reduce(0) { $0 + $1.0 * $1.1 } / weight : nil
  }
}

enum AppError: LocalizedError {
  case message(String)
  case conflict
  var errorDescription: String? {
    switch self {
    case .message(let text): return text
    case .conflict:
      return
        "Auf einem anderen Gerät wurden Daten geändert. Exportiere deine lokale Kopie und lade danach die Cloud-Version. Deine Änderungen wurden nicht überschrieben."
    }
  }
}
