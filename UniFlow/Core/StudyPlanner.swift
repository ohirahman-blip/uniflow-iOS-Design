import Foundation

struct StudyBlock: Identifiable {
  var date: String
  var moduleID: String
  var examID: String
  var key: String
  var title: String
  var minutes: Int
  var target: Int
  var id: String { date + ":" + key + ":" + String(target) }
}
struct StudyPlan {
  var blocks: [StudyBlock] = []
  var notices: [String] = []
}

/// Native port of adaptive-study-plan.ts. Entire learning blocks, real free windows,
/// deadline order, difficulty, importance, exclusions and spaced review.
enum StudyPlanner {
  struct Window {
    var from: Int
    var to: Int
  }
  struct Unit {
    var item: Occurrence
    var examID: String
    var deadline: String
    var loose: Bool
    var release: String
    var level: Int
    var base: Int
    var priority: Int
    var last: String
  }
  static func preferences(_ w: Workspace) -> JSONValue {
    var v = w["studySchedule"]
    if v == .null { v = .object([:]) }
    let defaults: [String: JSONValue] = [
      "enabled": .bool(true), "weekdays": .array((0...6).map { .number(Double($0)) }),
      "windowStart": .number(540), "windowEnd": .number(1200), "excludedDates": .array([]),
      "excludedByExam": .object([:]), "lessonDifficulty": .object([:]), "reviewAfter": .object([:]),
    ]
    for (key, value) in defaults where v[key] == .null { v[key] = value }
    return v
  }
  static func windows(_ w: Workspace, day: String, prefs: JSONValue) -> [Window] {
    guard prefs["weekdays"].array.contains(.number(Double(Dates.weekday(day)))),
      !prefs["excludedDates"].array.contains(.string(day))
    else { return [] }
    let start = Int(prefs.number("windowStart", 540))
    let end = prefs.bool("windowEndOpen") ? 1440 : Int(prefs.number("windowEnd", 1200))
    var busy = CalendarEngine.on(day, workspace: w).map {
      Window(from: Dates.minutes($0.from) - 10, to: $0.unknownEnd ? end : Dates.minutes($0.to) + 10)
    }
    let assessments = w.records("assessments")
    for a in assessments
    where a.s("date") == day && a.s("type") == "exam" && !a.b("completed")
      && CalendarEngine.selected(a, all: assessments)
    {
      busy.append(
        Window(
          from: a.s("from").isEmpty ? start : Dates.minutes(a.s("from")) - 15,
          to: a.s("to").isEmpty ? end : Dates.minutes(a.s("to")) + 15))
    }
    var cursor = start
    var free: [Window] = []
    for block in busy.sorted(by: { $0.from < $1.from }) {
      if block.to <= cursor || block.from >= end { continue }
      if block.from > cursor { free.append(Window(from: cursor, to: min(block.from, end))) }
      cursor = max(cursor, block.to)
    }
    if cursor < end { free.append(Window(from: cursor, to: end)) }
    return free.filter { $0.to - $0.from >= 15 }
  }
  static func build(_ w: Workspace, reference: String = Dates.today) -> StudyPlan {
    let prefs = preferences(w)
    var result = StudyPlan()
    guard prefs.bool("enabled", true) else { return result }
    guard !prefs["weekdays"].array.isEmpty else {
      result.notices = ["Wähle mindestens einen Lerntag."]
      return result
    }
    let ids = Set(
      w.modules.filter { !["planned", "passed", "recognized"].contains($0.s("status")) }.map(\.id))
    let allExams = w.records("assessments")
    let exams = allExams.filter {
      $0.s("type") == "exam" && !$0.b("completed") && ids.contains($0.s("moduleId"))
        && CalendarEngine.selected($0, all: allExams)
        && ($0.s("date").isEmpty || $0.s("date") >= reference)
    }.sorted { $0.s("date", "9999") < $1.s("date", "9999") }
    guard !exams.isEmpty else {
      result.notices = ["Mit einer anstehenden Prüfung entsteht dein Lernplan."]
      return result
    }
    let events = w.records("scoreEvents")
    let reversed = Set(
      events.filter { $0.s("type") == "study-minutes" && !$0.s("reversedAt").isEmpty }.map {
        $0.s("sourceId")
      })
    let sessions = w.records("learningSessions").filter { !reversed.contains($0.id) }
    var history: [String: String] = [:]
    var updated: [String: String] = [:]
    for s in sessions {
      for key in Set(
        s["lessonKeys"].array.map(\.string) + (s.s("lessonKey").isEmpty ? [] : [s.s("lessonKey")]))
      {
        history[key] = max(history[key] ?? "", s.s("date"))
        updated[key] = max(updated[key] ?? "", s.s("endedAt", s.s("updatedAt")))
      }
    }
    let reviews = Set(
      prefs["reviewAfter"].object.filter { $0.value.string > (updated[$0.key] ?? "") }.map(\.key))
    var seen = Set<String>()
    var units: [Unit] = []
    for exam in exams {
      var scope = w
      scope["activeSemesterId"] = exam["semesterId"]
      let lessons = CalendarEngine.lessons(scope, moduleID: exam.s("moduleId")).filter {
        exam.s("date").isEmpty || $0.date < exam.s("date")
      }
      if lessons.isEmpty {
        result.notices.append(
          w.module(exam.s("moduleId")).name + ": Noch kein Stoff im Stundenplan.")
      }
      for item in lessons {
        let key = item.lessonKey
        if !seen.insert(key).inserted
          || prefs["excludedByExam"][exam.id].array.contains(.string(key))
        {
          continue
        }
        let actual = LearningEngine.progress(w, key: key).green
        let level = actual >= 4 && reviews.contains(key) ? 3 : actual
        if level >= 4 { continue }
        let importance = item.offering.s("importance", "normal")
        let difficulty = prefs["lessonDifficulty"].string(key)
        let legacy = prefs["lessonMinutes"].number(key, 60)
        let base =
          difficulty == "easy"
          ? 30.0
          : difficulty == "hard"
            ? 120.0
            : difficulty == "medium" ? 60.0 : legacy <= 45 ? 30.0 : legacy <= 75 ? 60.0 : 120.0
        let amount = max(
          30,
          min(
            180,
            Int(
              (base * (importance == "high" ? 1.25 : importance == "low" ? 0.75 : 1) / 15).rounded()
            ) * 15))
        units.append(
          Unit(
            item: item, examID: exam.id,
            deadline: exam.s("date").isEmpty
              ? Dates.add(reference, 13) : Dates.add(exam.s("date"), -1),
            loose: exam.s("date").isEmpty, release: max(item.date, reference), level: level,
            base: amount, priority: importance == "high" ? 2 : importance == "low" ? 0 : 1,
            last: reviews.contains(key) ? "" : history[key] ?? ""))
      }
    }
    let dated = exams.filter { !$0.s("date").isEmpty }.map { Dates.add($0.s("date"), -1) }
    let end = min(
      Dates.add(reference, 365),
      (dated + [Dates.add(reference, exams.contains { $0.s("date").isEmpty } ? 13 : 0)]).max()
        ?? reference)
    var days: [String] = []
    var day = reference
    var free: [String: [Window]] = [:]
    var loads: [String: Int] = [:]
    while day <= end {
      days.append(day)
      var windows = windows(w, day: day, prefs: prefs)
      var done = Int(sessions.filter { $0.s("date") == day }.reduce(0) { $0 + $1.n("duration") })
      loads[day] = done
      for i in windows.indices {
        let spent = min(done, windows[i].to - windows[i].from)
        windows[i].from += spent
        done -= spent
      }
      free[day] = windows
      day = Dates.add(day, 1)
    }
    var balance: [String: Double] = [:]
    for deadline in Set(units.map(\.deadline)) {
      let count = days.filter {
        $0 <= deadline && (free[$0] ?? []).contains { $0.to - $0.from >= 30 }
      }.count
      let work = units.filter { $0.level < 3 && $0.deadline <= deadline }.reduce(0) { $0 + $1.base }
      balance[deadline] = max(60, Double(work) / max(1, Double(count) * 0.45))
    }
    units.sort { a, b in
      if a.deadline != b.deadline { return a.deadline < b.deadline }
      if a.priority != b.priority { return a.priority > b.priority }
      return (a.item.date, a.item.from, a.item.lessonKey) < (
        b.item.date, b.item.from, b.item.lessonKey
      )
    }
    var allocated: [String: String] = [:]
    var levels: [String: Int] = [:]
    var missing: [String: Int] = [:]
    @discardableResult func schedule(
      _ u: Unit, target: Int, earliest: String, optional: Bool = false
    ) -> String? {
      var best = Double.infinity
      var chosen: (String, Int, Int)?
      for date in days where date >= earliest && date >= u.release && date <= u.deadline {
        if u.loose {
          let weekdays = prefs["weekdays"].array.map { Int($0.number) }
          let hash = u.item.offering.s("moduleId").utf16.reduce(0) { $0 + Int($1) }
          let offset = hash % weekdays.count
          let index = weekdays.firstIndex(of: Dates.weekday(date)) ?? -1
          if index != offset
            && index != (offset + Int(ceil(Double(weekdays.count) / 2))) % weekdays.count
          {
            continue
          }
        }
        let release =
          u.item.date == date
          ? Dates.minutes(u.item.to) + 10 : Int(prefs.number("windowStart", 540))
        guard let windows = free[date],
          let i = windows.firstIndex(where: { $0.to - max($0.from, release) >= u.base })
        else { continue }
        let score =
          Double(Dates.distance(earliest, date)) * 20 + Double(loads[date] ?? 0)
          / (balance[u.deadline] ?? 60) * 24
        if score < best {
          best = score
          chosen = (date, i, max(windows[i].from, release))
        }
      }
      guard let (date, index, start) = chosen else {
        if !optional { missing[u.item.offering.s("moduleId"), default: 0] += 1 }
        return nil
      }
      var windows = free[date] ?? []
      let oldStart = windows[index].from
      windows[index].from = start + u.base
      if start > oldStart { windows.append(Window(from: oldStart, to: start)) }
      free[date] = windows.sorted { $0.from < $1.from }
      loads[date, default: 0] += u.base
      result.blocks.append(
        StudyBlock(
          date: date, moduleID: u.item.offering.s("moduleId"), examID: u.examID,
          key: u.item.lessonKey, title: LearningEngine.topic(w, u.item), minutes: u.base,
          target: target))
      allocated[u.item.lessonKey] = date
      levels[u.item.lessonKey] = target
      return date
    }
    var firstDates: [String: String] = [:]
    for u in units where u.level < 3 {
      let earliest = [
        reference, u.last.isEmpty ? reference : Dates.add(u.last, 1),
        firstDates[u.item.offering.s("moduleId")] ?? reference, u.release,
      ].max()!
      if let date = schedule(u, target: u.level < 2 ? 2 : 3, earliest: earliest) {
        firstDates[u.item.offering.s("moduleId")] = date
      }
    }
    for u in units where u.level < 2 {
      if let first = allocated[u.item.lessonKey],
        schedule(u, target: 3, earliest: Dates.add(first, 3), optional: true) == nil
      {
        schedule(u, target: 3, earliest: Dates.add(first, 1))
      }
    }
    for u in units where (levels[u.item.lessonKey] ?? u.level) >= 3 {
      let last = allocated[u.item.lessonKey] ?? u.last
      schedule(
        u, target: 4, earliest: last.isEmpty ? reference : Dates.add(last, u.level == 3 ? 3 : 7),
        optional: true)
    }
    for (id, count) in missing {
      result.notices.append(
        "\(w.module(id).name): \(count) vollständige Lernblöcke passen vor der Prüfung nicht mehr auf deine Lerntage."
      )
    }
    result.blocks.sort { ($0.date, $0.moduleID, $0.key) < ($1.date, $1.moduleID, $1.key) }
    return result
  }
}
