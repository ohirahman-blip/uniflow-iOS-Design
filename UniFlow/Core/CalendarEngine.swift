import Foundation

enum Dates {
  static var calendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.firstWeekday = 2
    return c
  }
  static func date(_ iso: String) -> Date {
    let bits = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard bits.count == 3 else { return Date() }
    return calendar.date(
      from: DateComponents(year: bits[0], month: bits[1], day: bits[2], hour: 12)) ?? Date()
  }
  static func iso(_ date: Date) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
  }
  static var today: String { iso(Date()) }
  static var now: String { ISO8601DateFormatter().string(from: Date()) }
  static var timestamp: Double { Date().timeIntervalSince1970 * 1000 }
  static func add(_ day: String, _ count: Int) -> String {
    iso(calendar.date(byAdding: .day, value: count, to: date(day))!)
  }
  static func distance(_ a: String, _ b: String) -> Int {
    calendar.dateComponents([.day], from: date(a), to: date(b)).day ?? 0
  }
  static func weekday(_ day: String) -> Int {
    (calendar.component(.weekday, from: date(day)) + 5) % 7
  }
  static func monday(_ day: String) -> String { add(day, -weekday(day)) }
  static func minutes(_ time: String) -> Int {
    let a = time.split(separator: ":").compactMap { Int($0) }
    return (a.first ?? 0) * 60 + (a.count > 1 ? a[1] : 0)
  }
  static func clock(_ minutes: Int) -> String {
    String(format: "%02d:%02d", minutes / 60, minutes % 60)
  }
  static func validTime(_ time: String, allow24: Bool = false) -> Bool {
    if allow24 && time == "24:00" { return true }
    return time.range(of: #"^([01]\d|2[0-3]):[0-5]\d$"#, options: .regularExpression) != nil
  }
  static func validDate(_ day: String) -> Bool {
    day.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
      && iso(date(day)) == day
  }
  static func label(_ day: String, short: Bool = false) -> String {
    guard !day.isEmpty else { return "Ohne Termin" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "de_DE")
    f.dateFormat = short ? "EEE, d. MMM" : "EEEE, d. MMMM yyyy"
    return f.string(from: date(day))
  }
  static func semester(_ day: String = today, degreeID: String) -> Record {
    let c = calendar.dateComponents([.year, .month], from: date(day))
    let year = c.year!
    let month = c.month!
    let summer = (4...9).contains(month)
    let y = summer || month >= 10 ? year : year - 1
    return Record([
      "id": .string(Record.uid()), "degreeId": .string(degreeID),
      "name": .string(summer ? "Sommersemester \(y)" : "Wintersemester \(y)/\(String((y+1)%100))"),
      "start": .string("\(y)-\(summer ? "04-01" : "10-01")"),
      "end": .string(summer ? "\(y)-09-30" : "\(y+1)-03-31"),
      "lectureEnd": .string(summer ? "\(y)-07-20" : "\(y+1)-02-15"), "archived": .bool(false),
    ])
  }
}

struct Occurrence: Identifiable, Equatable {
  var offering: Record
  var origin: String
  var date: String
  var from: String
  var to: String
  var cancelled: Bool
  var unknownEnd: Bool
  var id: String { offering.id + ":" + origin }
  var contentID: String { offering.s("contentId", offering.s("familyId", offering.id)) }
  var lessonKey: String { offering.s("moduleId") + ":" + contentID + ":" + Dates.monday(origin) }
  var range: String { from + (unknownEnd ? " · Ende offen" : "–" + to) }
}

enum CalendarEngine {
  static func occurs(_ o: Record, _ origin: String) -> Bool {
    guard origin >= o.s("date"), origin <= o.s("endDate", o.s("date")) else { return false }
    if o.s("recurrence") == "once" { return origin == o.s("date") }
    guard Dates.weekday(origin) == Dates.weekday(o.s("date")) else { return false }
    return o.s("recurrence") != "biweekly" || (Dates.distance(o.s("date"), origin) / 7) % 2 == 0
  }
  static func occurrence(_ o: Record, _ origin: String, all: Bool = false, cancelled: Bool = false)
    -> Occurrence?
  {
    guard occurs(o, origin) else { return nil }
    let override = o["overrides"][origin]
    if override.bool("cancelled") && !cancelled { return nil }
    let schedule =
      o["scheduleChanges"].array.filter { $0.string("fromOrigin") <= origin }.sorted {
        $0.string("fromOrigin") < $1.string("fromOrigin")
      }.last ?? .null
    if !all && !override.bool("cancelled") && !override.bool("selected", o.b("selected", true)) {
      return nil
    }
    let from = override.string("from", schedule.string("from", o.s("from")))
    let end = override.string("to", schedule.string("to", o.s("to")))
    return Occurrence(
      offering: o, origin: origin,
      date: override.string("date", Dates.add(origin, Int(schedule.number("shiftDays")))),
      from: from, to: end.isEmpty ? Dates.clock(min(1440, Dates.minutes(from) + 30)) : end,
      cancelled: override.bool("cancelled"), unknownEnd: end.isEmpty)
  }
  static func on(_ day: String, workspace: Workspace, all: Bool = false, cancelled: Bool = false)
    -> [Occurrence]
  {
    var items: [Occurrence] = []
    for o in workspace.records("offerings") where o.s("semesterId") == workspace.activeSemesterID {
      var origins: Set<String> = [day]
      for change in o["scheduleChanges"].array {
        origins.insert(Dates.add(day, -Int(change.number("shiftDays"))))
      }
      for (origin, override) in o["overrides"].object where override.string("date") == day {
        origins.insert(origin)
      }
      for origin in origins {
        if let item = occurrence(o, origin, all: all, cancelled: cancelled), item.date == day {
          items.append(item)
        }
      }
    }
    return items.sorted { $0.from == $1.from ? $0.id < $1.id : $0.from < $1.from }
  }
  static func lessons(_ workspace: Workspace, moduleID: String? = nil) -> [Occurrence] {
    guard let semester = workspace.semester else { return [] }
    var day = semester.s("start")
    let end = min(semester.s("lectureEnd", semester.s("end")), semester.s("end"))
    var result: [Occurrence] = []
    var seen = Set<String>()
    for _ in 0..<370 {
      if day > end { break }
      for item in on(day, workspace: workspace)
      where item.offering.s("category") != "Freies Lernen"
        && (moduleID == nil || item.offering.s("moduleId") == moduleID)
      {
        if seen.insert(item.lessonKey).inserted { result.append(item) }
      }
      day = Dates.add(day, 1)
    }
    return result
  }
  static func component(_ a: Record) -> String {
    if !a.s("componentId").isEmpty { return a.s("componentId") }
    if a.s("type") != "exam" { return a.id }
    let base = a.s("title").replacingOccurrences(
      of:
        #"(?:[-–—,:]?\s*)(?:erst(?:er|e|es)?\s*termin|zweit(?:er|e|es)?\s*termin|[12]\.?\s*termin|[12]\.\s*versuch|versuch\s*[12])\s*$"#,
      with: "", options: [.regularExpression, .caseInsensitive]
    ).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    return a.s("semesterId") + ":" + a.s("moduleId") + ":" + base
  }
  static func selected(_ a: Record, all: [Record]) -> Bool {
    if a.s("type") != "exam" { return true }
    let group = all.filter { component($0) == component(a) }.sorted {
      $0.s("date") == $1.s("date") ? $0.id < $1.id : $0.s("date") < $1.s("date")
    }
    return group.contains { $0.b("selected") } ? a.b("selected") : group.first?.id == a.id
  }
  static func change(
    _ workspace: inout Workspace, item: Occurrence, date: String? = nil, from: String? = nil,
    to: String? = nil, cancel: Bool? = nil, selected: Bool? = nil, future: Bool = false
  ) {
    if let selected {
      apply(&workspace, item, "selected", future: future, extra: ["both": .bool(selected)])
      return
    }
    if let date, let from, let to {
      apply(
        &workspace, item, "move", future: future,
        extra: ["date": .string(date), "from": .string(from), "to": .string(to)])
      return
    }
    if cancel == false, item.offering["overrides"][item.origin].string("scope") == "single", !future
    {
      apply(&workspace, item, "undo")
      return
    }
    var o = workspace.records("offerings").first { $0.id == item.offering.id } ?? item.offering
    var origins = [item.origin]
    if future {
      var day = item.origin
      origins = []
      for _ in 0..<1500 {
        if day > o.s("endDate") { break }
        if occurs(o, day) { origins.append(day) }
        day = Dates.add(day, 1)
      }
    }
    for origin in origins {
      var v = o["overrides"][origin]
      if v == .null { v = .object([:]) }
      if let date { v["date"] = .string(Dates.add(origin, Dates.distance(item.origin, date))) }
      if let from { v["from"] = .string(from) }
      if let to { v["to"] = .string(to) }
      if let cancel {
        v["cancelled"] = .bool(cancel)
        v["reason"] = .string("removal")
      }
      if let selected { v["selected"] = .bool(selected) }
      v["scope"] = .string(future ? "future" : "single")
      o["overrides"][origin] = v
    }
    workspace.upsert("offerings", o)
  }
}
