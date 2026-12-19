import Foundation

extension CalendarEngine {
  static func choose(
    _ w: inout Workspace, main: Occurrence, alternative: Occurrence, future: Bool, keepBoth: Bool
  ) {
    apply(
      &w, main, "choose", future: future,
      extra: ["other": alternative.pointer, "both": .bool(keepBoth)])
  }
  static func calculation(
    _ w: Workspace, _ item: Occurrence, _ kind: String, future: Bool = false,
    extra: [String: JSONValue] = [:]
  ) -> JSONValue {
    var values = extra
    values["source"] = item.pointer
    values["kind"] = .string(kind)
    values["scope"] = .string(future ? "future" : "single")
    let data = Workspace(raw: .object(["offerings": w["offerings"]]))
    return WebRules.call("calendar", data, date: extra["date"]?.string ?? item.date, extra: values)
  }
  static func apply(
    _ w: inout Workspace, _ item: Occurrence, _ kind: String, future: Bool = false,
    extra: [String: JSONValue] = [:]
  ) {
    let result = calculation(w, item, kind, future: future, extra: extra)
    guard case .array(let offers) = result, offers.count == w["offerings"].array.count else {
      return
    }
    w["offerings"] = result
  }
}
extension Occurrence {
  var pointer: JSONValue { .object(["id": .string(offering.id), "origin": .string(origin)]) }
  var inPlan: Bool { offering["overrides"][origin].bool("selected", offering.b("selected", true)) }
}
extension CalendarEngine {
  static func alternatives(_ current: Occurrence, workspace: Workspace) -> [Occurrence] {
    let rows = workspace.records("offerings")
    return calculation(workspace, current, "linked").array.compactMap { ref in
      guard let row = rows.first(where: { $0.id == ref.string("id") }) else { return nil }
      return occurrence(row, ref.string("origin"), all: true)
    }
  }
}

struct CalendarLanes: Identifiable {
  let item: Occurrence
  var lane: Int
  var count: Int
  var id: String { item.id }
  // Allocate columns over each connected interval, including chained overlaps.
  static func arrange(_ items: [Occurrence]) -> [Self] {
    var rows = [Self]()
    var ends = [Int]()
    var start = 0
    for item in items.sorted(by: { ($0.from, $0.id) < ($1.from, $1.id) }) {
      let minute = Dates.minutes(item.from)
      if ends.allSatisfy({ $0 <= minute }) {
        start = rows.count
        ends = []
      }
      let lane = ends.firstIndex(where: { $0 <= minute }) ?? ends.count
      if lane == ends.count { ends.append(0) }
      ends[lane] = Dates.minutes(item.to)
      rows.append(Self(item: item, lane: lane, count: ends.count))
      for i in start..<rows.count { rows[i].count = ends.count }
    }
    return rows
  }
}

extension CalendarEngine {
  // Occupied time slots expose alternatives through the expanded course instead.
  static func visible(_ day: String, workspace: Workspace, focus: String = "") -> [Occurrence] {
    let show = workspace["calendarPreferences"].bool("showAlternatives", true)
    let rows = on(day, workspace: workspace, all: show, cancelled: true).filter {
      focus.isEmpty || $0.offering.s("moduleId") == focus
    }
    let active = rows.filter { $0.inPlan || $0.cancelled }
    return rows.filter { item in
      item.inPlan || item.cancelled
        || !active.contains {
          Dates.minutes($0.from) < Dates.minutes(item.to)
            && Dates.minutes(item.from) < Dates.minutes($0.to)
        }
    }
  }
}
