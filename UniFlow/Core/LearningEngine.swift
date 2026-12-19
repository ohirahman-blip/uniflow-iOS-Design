import Foundation

enum LearningEngine {
  static let ratings = [
    ("understood", "Gut verstanden"), ("partial", "Teilweise verstanden"),
    ("struggling", "Noch schwierig"),
  ]
  static func label(_ rating: String) -> String {
    ratings.first { $0.0 == rating }?.1 ?? "Noch offen"
  }
  static func award(
    _ w: inout Workspace, id: String, moduleID: String, type: String, source: String,
    points: Double, label: String, group: String? = nil
  ) {
    if points <= 0 && !w.records("scoreEvents").contains(where: { $0.id == id }) { return }
    var event =
      w.records("scoreEvents").first { $0.id == id }
      ?? Record([
        "id": .string(id), "moduleId": .string(moduleID), "type": .string(type),
        "sourceId": .string(source),
      ])
    event["basePoints"] = .number(points)
    event["points"] = .number(points)
    event["multiplier"] = .number(1)
    if event.s("occurredAt").isEmpty { event["occurredAt"] = .string(Dates.now) }
    if let group { event["groupId"] = .string(group) }
    event["label"] = .string(label)
    event["reversedAt"] = points > 0 ? .null : .string(Dates.now)
    w.upsert("scoreEvents", event)
  }
  static func total(_ w: Workspace, moduleID: String) -> Double {
    let events = w.records("scoreEvents").filter { $0.s("moduleId") == moduleID }
    return max(100, events.first { $0.s("type") == "module-created" }?.n("points") ?? 0)
      + events.filter { $0.s("type") != "module-created" && $0.s("reversedAt").isEmpty }.reduce(0) {
        $0 + $1.n("points")
      }
  }
  static func feedback(
    _ w: inout Workspace, item: Occurrence, attended: Bool, rating: String?, topic: String
  ) {
    let key = item.lessonKey
    let moduleID = item.offering.s("moduleId")
    let category = item.offering.s("category")
    var row = w.records("learningCheckins").first { $0.id == key } ?? Record()
    for (k, v) in [
      "key": key, "moduleId": moduleID, "contentId": item.contentID, "date": item.date,
      "rating": rating ?? (attended ? "partial" : "absent"), "updatedAt": Dates.now,
    ] { row[k] = .string(v) }
    row["attended"] = .bool(attended)
    row["understandingSelected"] = .bool(rating != nil)
    w.upsert("learningCheckins", row)
    award(
      &w, id: "attendance:" + key, moduleID: moduleID, type: "attendance", source: key,
      points: attended ? (category.lowercased().contains("vorles") ? 100 : 50) : 0,
      label: "Veranstaltung besucht")
    award(
      &w, id: "checkin:" + key, moduleID: moduleID, type: "checkin", source: key,
      points: rating == "understood" ? 50 : rating == "partial" ? 5 : 0,
      label: "Verständnis eingetragen")
    if !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      var title =
        w.records("lessonTopics").first { $0.id == key }
        ?? Record([
          "key": .string(key), "moduleId": .string(moduleID), "contentId": .string(item.contentID),
          "date": .string(item.date),
        ])
      title["title"] = .string(topic.trimmingCharacters(in: .whitespacesAndNewlines))
      title["updatedAt"] = .string(Dates.now)
      w.upsert("lessonTopics", title)
    }
  }
  static func session(
    _ w: inout Workspace, moduleID: String, duration: Double, rating: String, kind: String,
    date: String, keys: [String], timer: Record? = nil
  ) {
    var row = Record([
      "id": .string(Record.uid()), "moduleId": .string(moduleID), "duration": .number(duration),
      "date": .string(date), "rating": .string(rating), "kind": .string(kind),
      "lessonKeys": .strings(keys), "updatedAt": .string(Dates.now),
    ])
    if let key = keys.first { row["lessonKey"] = .string(key) }
    if let timer {
      row["timerId"] = .string(timer.id)
      row["startedAt"] = timer["startedAt"]
      row["endedAt"] = .string(Dates.now)
      row["elapsedSeconds"] = .number(elapsed(timer) / 1000)
    }
    let group = (keys.isEmpty ? "study:" : "content-study:") + row.id
    w.upsert("learningSessions", row)
    award(
      &w, id: "study-minutes:" + row.id, moduleID: moduleID, type: "study-minutes", source: row.id,
      points: duration * 2, label: "\(Int(duration)) Min. gelernt", group: group)
    let lessons = CalendarEngine.lessons(w, moduleID: moduleID)
    for key in keys
    where !w.records("scoreEvents").contains(where: {
      $0.id == "content-learned:" + key && $0.s("reversedAt").isEmpty
    }) {
      let category = lessons.first { $0.lessonKey == key }?.offering.s("category") ?? "Vorlesung"
      award(
        &w, id: "content-learned:" + key, moduleID: moduleID, type: "content-learned", source: key,
        points: category.lowercased().contains("vorles") ? 100 : 50, label: "Stoff gelernt",
        group: group)
    }
  }
  static func markStreak(_ w: inout Workspace) {
    var days = w["streakDays"].array.map(\.string)
    if !days.contains(Dates.today) {
      days.append(Dates.today)
      w["streakDays"] = .strings(days.sorted())
    }
  }
  static func streak(_ w: Workspace) -> Int {
    let days = Set(w["streakDays"].array.map(\.string))
    var day = days.contains(Dates.today) ? Dates.today : Dates.add(Dates.today, -1)
    var count = 0
    while days.contains(day) && count < 5000 {
      count += 1
      day = Dates.add(day, -1)
    }
    return count
  }
  static func elapsed(_ timer: Record) -> Double {
    timer.n("elapsedMs")
      + (timer["runningSince"] == .null ? 0 : max(0, Dates.timestamp - timer.n("runningSince")))
  }
  static func progress(_ w: Workspace, key: String) -> (green: Int, yellow: Int) {
    let events = w.records("scoreEvents")
    let reversed = Set(
      events.filter { $0.s("type") == "study-minutes" && !$0.s("reversedAt").isEmpty }.map {
        $0.s("sourceId")
      })
    let sessions = w.records("learningSessions").filter {
      !reversed.contains($0.id)
        && ($0.s("lessonKey") == key || $0["lessonKeys"].array.contains(.string(key)))
    }.sorted {
      ($0.s("date"), $0.s("endedAt", $0.s("updatedAt")), $0.id) < (
        $1.s("date"), $1.s("endedAt", $1.s("updatedAt")), $1.id
      )
    }
    let checkin = w.records("learningCheckins").first { $0.id == key }
    var yellow = 0
    var green =
      events.contains {
        $0.s("type") == "content-learned" && $0.s("sourceId") == key && $0.s("reversedAt").isEmpty
      } ? 1 : 0
    if let c = checkin, c.b("attended", c.s("rating") != "absent") {
      yellow =
        c.b("understandingSelected", true) && c.s("rating") == "understood"
        ? 3 : c.b("understandingSelected", true) && c.s("rating") == "partial" ? 2 : 1
    }
    var good = 0
    for session in sessions {
      good = session.s("rating") == "understood" ? good + 1 : 0
      green =
        session.s("rating") == "understood"
        ? (good >= 2 ? 4 : 3) : session.s("rating") == "partial" ? 2 : 1
    }
    return (green, yellow)
  }
  static func topic(_ w: Workspace, _ item: Occurrence) -> String {
    w.records("lessonTopics").first { $0.id == item.lessonKey }?.s("title")
      ?? item.offering.s("contentLabel", item.offering.s("category", item.offering.name))
  }
}

extension LearningEngine {
  static func applyAwards(previous: Workspace, next: inout Workspace) {
    let old = Dictionary(
      previous.records("scoreEvents").map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    let earned = Set(
      next.records("scoreEvents").filter { e in
        let before = old[e.id]
        return e.s("reversedAt").isEmpty && e.n("basePoints") > 0
          && (before == nil || !(before?.s("reversedAt").isEmpty ?? true)
            || e.n("basePoints") > (before?.n("basePoints") ?? 0))
      }.map(\.id))
    next["streakDays"] = .strings(
      Set((previous["streakDays"].array + next["streakDays"].array).map(\.string)).sorted())
    if !earned.isEmpty { markStreak(&next) }
    let multiplier = streak(next) >= 7 ? 1.5 : 1.0
    let events = next.records("scoreEvents").map { row -> Record in
      var row = row
      guard row["basePoints"] != .null else { return row }
      let value =
        earned.contains(row.id)
        ? multiplier : old[row.id]?.n("multiplier", 1) ?? row.n("multiplier", 1)
      row["multiplier"] = .number(value)
      row["points"] = .number((row.n("basePoints") * value).rounded())
      return row
    }
    next.set("scoreEvents", events)
  }
}
