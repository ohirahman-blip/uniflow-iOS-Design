import CryptoKit
import Foundation

enum AIService {
  static func context(_ w: Workspace) -> JSONValue {
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    let now = (c.hour ?? 0) * 60 + (c.minute ?? 0)
    var next: Occurrence?
    var until = 0
    for offset in 0..<15 {
      let day = Dates.add(Dates.today, offset)
      if let item = CalendarEngine.on(day, workspace: w).first(where: {
        $0.offering.s("category") != "Freies Lernen" && (offset > 0 || Dates.minutes($0.from) > now)
      }) {
        next = item
        until = offset * 1440 + Dates.minutes(item.from) - now
        break
      }
    }
    let past = CalendarEngine.lessons(w).filter {
      $0.date < Dates.today
        || $0.date == Dates.today && !$0.unknownEnd && Dates.minutes($0.to) <= now
    }.sorted { ($0.date, $0.from) > ($1.date, $1.from) }
    func rating(_ item: Occurrence) -> String {
      let checkin = w.records("learningCheckins").first { $0.id == item.lessonKey }
      let reversed = Set(
        w.records("scoreEvents").filter {
          $0.s("type") == "study-minutes" && !$0.s("reversedAt").isEmpty
        }.map { $0.s("sourceId") })
      let session = w.records("learningSessions").filter {
        !reversed.contains($0.id)
          && ($0.s("lessonKey") == item.lessonKey
            || $0["lessonKeys"].array.contains(.string(item.lessonKey)))
      }.sorted { $0.s("updatedAt") > $1.s("updatedAt") }.first
      if let session, session.s("updatedAt") > (checkin?.s("updatedAt") ?? "") {
        return session.s("rating")
      }
      return checkin?.b("understandingSelected", true) == true
        ? checkin?.s("rating") ?? "unrated" : "unrated"
    }
    func weak(_ item: Occurrence) -> JSONValue {
      .object([
        "moduleId": .string(item.offering.s("moduleId")),
        "moduleName": .string(String(w.module(item.offering.s("moduleId")).name.prefix(85))),
        "topic": .string(String(LearningEngine.topic(w, item).prefix(100))),
        "lessonKey": .string(item.lessonKey), "date": .string(item.date),
        "rating": .string(rating(item)),
      ])
    }
    let pending = past.first { rating($0) == "unrated" }
    let weakItems = past.filter { !["understood", "unrated"].contains(rating($0)) }
    let previous = next.flatMap { n in
      past.first {
        $0.contentID == n.contentID && $0.offering.s("moduleId") == n.offering.s("moduleId")
      }
    }
    let previousWeak = previous.flatMap { item in
      weakItems.contains { $0.lessonKey == item.lessonKey } ? weak(item) : nil
    }
    let all = w.records("assessments")
    let exams = all.filter {
      $0.s("type") == "exam" && !$0.b("completed") && !$0.s("date").isEmpty
        && $0.s("date") >= Dates.today && CalendarEngine.selected($0, all: all)
    }.sorted { $0.s("date") < $1.s("date") }.prefix(4)
    let current = CalendarEngine.on(Dates.today, workspace: w).contains {
      Dates.minutes($0.from) <= now && now < Dates.minutes($0.to)
    }
    let progress = JSONValue.object([
      "checkins": w["learningCheckins"], "sessions": w["learningSessions"],
      "offerings": w["offerings"],
    ])
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let digest = SHA256.hash(data: (try? encoder.encode(progress)) ?? Data()).map {
      String(format: "%02x", $0)
    }.joined()
    let nextValue: JSONValue =
      next.map { item in
        .object([
          "moduleId": .string(item.offering.s("moduleId")),
          "moduleName": .string(String(w.module(item.offering.s("moduleId")).name.prefix(85))),
          "topic": .string(String(LearningEngine.topic(w, item).prefix(100))),
          "lessonKey": .string(item.lessonKey), "date": .string(item.date),
          "time": .string(item.from), "minutesUntil": .number(Double(until)),
        ])
      } ?? .null
    let examValues: [JSONValue] = exams.map { a in
      .object([
        "moduleId": a["moduleId"],
        "moduleName": .string(String(w.module(a.s("moduleId")).name.prefix(85))), "date": a["date"],
        "daysUntil": .number(Double(Dates.distance(Dates.today, a.s("date")))),
      ])
    }
    return .object([
      "today": .string(Dates.today), "localTime": .string(Dates.clock(now)),
      "timeZone": .string(TimeZone.current.identifier), "progressRevision": .string(digest),
      "freeMinutes": .number(current || next?.date != Dates.today ? 0 : Double(min(180, until))),
      "nextLecture": nextValue, "previousWeak": previousWeak ?? .null,
      "pendingFeedback": pending.map(weak) ?? .null,
      "otherWeak": .array(weakItems.prefix(6).map(weak)), "exams": .array(examValues),
    ])
  }
  static func localAdvice(_ w: Workspace) -> (String, String) {
    let context = context(w)
    if let exam = context["exams"].array.first, exam.number("daysUntil") <= 3 {
      return (
        "Deine Prüfung hat Vorrang",
        "Die Prüfung in \(exam.string("moduleName")) ist in \(Int(exam.number("daysUntil"))) Tagen. Nutze die nächste Lernphase für gezielte Übungen."
      )
    }
    if context["previousWeak"] != .null {
      return (
        "Kurz wiederholen",
        "Schau dir \(context["previousWeak"].string("topic")) noch einmal an, bevor du mit neuem Stoff weitermachst."
      )
    }
    if context["pendingFeedback"] != .null {
      return (
        "Wie lief die letzte Einheit?",
        "Trage Besuch und Verständnis ein, damit dein Lernplan zu deinem Stand passt."
      )
    }
    return (
      "Dein nächster Schritt", "Öffne deinen Lernplan oder trage eine abgeschlossene Lernphase ein."
    )
  }
}
