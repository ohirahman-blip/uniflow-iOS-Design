import Foundation

enum ScheduleImporter {
  static func apply(_ preview: JSONValue, moduleID: String, workspace: Workspace) throws
    -> Workspace
  {
    guard case .object = preview, let semester = workspace.semester else {
      throw AppError.message("Keine gültige Vorschau oder kein Semester.")
    }
    let topics = preview["topics"].array
    let exams = preview["assessments"].array
    let exceptions = preview["exceptions"].array
    guard topics.count <= 25, exams.count <= 30, exceptions.count <= 30,
      !topics.isEmpty || !exams.isEmpty || !exceptions.isEmpty
    else { throw AppError.message("Die Vorschau enthält keine gültigen Termine.") }
    var w = workspace
    for topic in topics {
      let label = topic.string("label")
      let category = topic.string("category")
      let slots = topic["slots"].array
      guard !label.isEmpty,
        ["Vorlesung", "Übung", "Tutorium", "Seminar", "Freies Lernen"].contains(category),
        !slots.isEmpty, slots.count <= 52
      else { throw AppError.message("Ungültiger Veranstaltungsinhalt in der Vorschau.") }
      let current = w.records("offerings").filter {
        $0.s("moduleId") == moduleID && $0.s("semesterId") == w.activeSemesterID
          && $0.s("contentLabel").lowercased() == label.lowercased() && $0.s("category") == category
      }
      let contentID = current.first?.s("contentId", current.first?.id ?? "") ?? Record.uid()
      var groups: [String: String] = [:]
      var firstGroup: String?
      for slot in slots {
        let dayNumber = slot.number("day", -1)
        guard dayNumber.isFinite, (0...6).contains(dayNumber) else {
          throw AppError.message("Ungültiger Wochentag.")
        }
        let day = Int(dayNumber)
        let amount = slot.number("duration")
        guard amount.isFinite, (5...1440).contains(amount) else {
          throw AppError.message("Ungültige Lerndauer.")
        }
        let duration = Int(amount)
        let from = slot.string("from")
        let recurrence = slot.string("recurrence", "weekly")
        let group = slot.string("alternative", "A").uppercased()
        guard Double(day) == dayNumber, Double(duration) == amount, (0...6).contains(day),
          Dates.validTime(from), (5...1440).contains(duration),
          Dates.minutes(from) + duration <= 1440,
          ["once", "weekly", "biweekly"].contains(recurrence),
          group.range(of: "^[A-Z]$", options: .regularExpression) != nil
        else {
          throw AppError.message("Ungültige Zeiten, Gruppen oder Wiederholungen in der Vorschau.")
        }
        let date =
          slot.string("date").isEmpty
          ? Dates.add(semester.s("start"), (day - Dates.weekday(semester.s("start")) + 7) % 7)
          : slot.string("date")
        let end =
          recurrence == "once"
          ? date
          : slot.string("endDate").isEmpty
            ? max(date, semester.s("lectureEnd", semester.s("end"))) : slot.string("endDate")
        guard Dates.validDate(date), Dates.validDate(end), Dates.weekday(date) == day,
          date >= semester.s("start"), date <= end, end <= semester.s("end"),
          recurrence != "once" || !slot.string("date").isEmpty
        else {
          throw AppError.message(
            "Ein erkannter Termin liegt außerhalb des Semesters oder hat kein passendes Datum.")
        }
        let link = slot.string("onlineLink")
        if !link.isEmpty && !["http", "https"].contains(URL(string: link)?.scheme ?? "") {
          throw AppError.message("Ungültiger Online-Link.")
        }
        if groups[group] == nil { groups[group] = Record.uid() }
        if firstGroup == nil { firstGroup = group }
        let duplicate = w.records("offerings").contains {
          $0.s("moduleId") == moduleID && $0.s("contentLabel") == label
            && $0.s("category") == category && $0.s("date") == date && $0.s("endDate") == end
            && $0.s("recurrence") == recurrence && $0.s("from") == from
            && $0.s("to") == Dates.clock(Dates.minutes(from) + duration)
            && $0.s("room") == slot.string("room")
        }
        if duplicate { continue }
        let collides = CalendarEngine.on(date, workspace: w).contains {
          Dates.minutes($0.from) < Dates.minutes(from) + duration
            && Dates.minutes($0.to) > Dates.minutes(from)
        }
        let selected = current.isEmpty && group == firstGroup && !collides
        let r = Record([
          "id": .string(Record.uid()), "moduleId": .string(moduleID),
          "semesterId": .string(w.activeSemesterID), "name": .string(label),
          "contentLabel": .string(label), "category": .string(category),
          "contentId": .string(contentID), "alternativeId": .string(groups[group]!),
          "date": .string(date), "endDate": .string(end), "from": .string(from),
          "to": .string(Dates.clock(Dates.minutes(from) + duration)),
          "recurrence": .string(recurrence), "room": .string(slot.string("room")),
          "organizer": .string(slot.string("organizer")), "onlineLink": .string(link),
          "selected": .bool(selected), "overrides": .object([:]),
        ])
        w.upsert("offerings", r)
      }
    }
    for exam in exams {
      guard ["exam", "homework"].contains(exam.string("type")), !exam.string("title").isEmpty,
        Dates.validDate(exam.string("date")),
        exam.string("from").isEmpty || Dates.validTime(exam.string("from")),
        exam.string("to").isEmpty
          || Dates.validTime(exam.string("to"), allow24: true)
            && exam.string("to") > exam.string("from"),
        exam.number("weight", 100) >= 0, exam.number("weight", 100) <= 100
      else { throw AppError.message("Ungültiger Prüfungsbestandteil.") }
      if w.records("assessments").contains(where: {
        $0.s("moduleId") == moduleID && $0.s("title") == exam.string("title")
          && $0.s("date") == exam.string("date")
      }) {
        continue
      }
      var r = Record(raw: exam)
      r["id"] = .string(Record.uid())
      r["moduleId"] = .string(moduleID)
      r["semesterId"] = .string(w.activeSemesterID)
      let matching = w.records("assessments").first {
        CalendarEngine.component($0) == CalendarEngine.component(r)
      }
      r["componentId"] = .string(matching.map(CalendarEngine.component) ?? r.id)
      r["selected"] = .bool(matching == nil)
      w.upsert("assessments", r)
    }
    for exception in exceptions {
      let date = exception.string("date")
      let action = exception.string("action")
      guard Dates.validDate(date), ["move", "cancel"].contains(action),
        !exception.string("topicLabel").isEmpty
      else { throw AppError.message("Ungültige Ausnahme.") }
      if action == "move" {
        guard Dates.validDate(exception.string("targetDate")),
          Dates.validTime(exception.string("from")),
          Dates.validTime(exception.string("to"), allow24: true),
          exception.string("to") > exception.string("from")
        else { throw AppError.message("Ungültige Terminverschiebung.") }
      }
      for o in w.records("offerings")
      where o.s("moduleId") == moduleID
        && o.s("contentLabel", o.s("category")).lowercased()
          == exception.string("topicLabel").lowercased()
      {
        if let item = CalendarEngine.occurrence(o, date, all: true, cancelled: true) {
          CalendarEngine.change(
            &w, item: item, date: action == "move" ? exception.string("targetDate") : nil,
            from: action == "move" ? exception.string("from") : nil,
            to: action == "move" ? exception.string("to") : nil,
            cancel: action == "cancel" ? true : nil)
        }
      }
    }
    return w
  }
}
