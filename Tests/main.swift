import Foundation

var passed = 0
func check(_ condition: @autoclosure () -> Bool, _ title: String) {
  guard condition() else { fatalError("FEHLER: " + title) }
  passed += 1
  print("✓ " + title)
}
func offering(
  _ id: String = "o1", day: String = "2026-10-19", repeatEvery: String = "weekly",
  selected: Bool = true, group: String = "A"
) -> Record {
  Record([
    "id": .string(id), "moduleId": .string("m1"), "semesterId": .string("s1"),
    "name": .string("Vorlesung"), "category": .string("Vorlesung"), "contentId": .string("c1"),
    "alternativeId": .string(group), "date": .string(day), "endDate": .string("2027-02-15"),
    "from": .string("10:00"), "to": .string("12:00"), "recurrence": .string(repeatEvery),
    "selected": .bool(selected), "overrides": .object([:]),
    "futureField": .object(["keep": .bool(true)]),
  ])
}
var w = Workspace.empty
w["activeDegreeId"] = .string("d1")
w["activeSemesterId"] = .string("s1")
w.set(
  "degrees",
  [Record(["id": .string("d1"), "name": .string("Informatik"), "targetCredits": .number(180)])])
w.set(
  "semesters",
  [
    Record([
      "id": .string("s1"), "degreeId": .string("d1"), "start": .string("2026-10-01"),
      "end": .string("2027-03-31"), "lectureEnd": .string("2027-02-15"),
    ])
  ])
w.set(
  "modules",
  [
    Record([
      "id": .string("m1"), "degreeId": .string("d1"), "name": .string("Mathematik"),
      "credits": .number(6), "status": .string("current"),
    ])
  ])
w["unknownRoot"] = .object(["deep": .array([.number(99), .bool(true), .string("Wert")])])
w.set("offerings", [offering()])
check(Dates.weekday("2026-10-19") == 0, "Montag hat Index 0")
check(Dates.distance("2026-10-19", "2026-10-26") == 7, "Wochenabstand über Zeitumstellung")
check(Dates.add("2026-12-31", 1) == "2027-01-01", "Jahreswechsel")
check(!Dates.validDate("2026-02-30"), "Ungültiges Datum abweisen")
check(
  Dates.validTime("24:00", allow24: true) && !Dates.validTime("24:00"),
  "Mitternacht nur als Endzeit")
check(CalendarEngine.on("2026-10-26", workspace: w).count == 1, "Wöchentliche Serie")
check(
  CalendarEngine.occurs(offering(repeatEvery: "biweekly"), "2026-11-02"),
  "Zweiwöchige Serie nach zwei Wochen")
check(
  !CalendarEngine.occurs(offering(repeatEvery: "biweekly"), "2026-10-26"),
  "Zweiwöchige Serie überspringt Zwischenwoche")
let origin = CalendarEngine.on("2026-10-26", workspace: w)[0]
CalendarEngine.change(&w, item: origin, date: "2026-10-27", from: "14:00", to: "16:00")
check(
  CalendarEngine.on("2026-10-26", workspace: w).isEmpty, "Verschobener Termin am Ursprung entfernt")
check(
  CalendarEngine.on("2026-10-27", workspace: w).first?.origin == "2026-10-26",
  "Ursprungsschlüssel nach Verschiebung stabil")
check(
  CalendarEngine.on("2026-11-02", workspace: w).first?.from == "10:00",
  "Einzelausnahme verändert Folgewoche nicht")
let encoded = try JSONEncoder().encode(w)
let decoded = try JSONDecoder().decode(Workspace.self, from: encoded)
check(decoded["unknownRoot"] == w["unknownRoot"], "Unbekannte Workspace-Felder bleiben erhalten")
check(
  decoded.records("offerings")[0]["futureField"].bool("keep"),
  "Unbekannte verschachtelte Felder bleiben erhalten")
var open = offering("open")
open["to"] = .string("")
let openOccurrence = CalendarEngine.occurrence(open, "2026-10-19")!
check(
  openOccurrence.unknownEnd && openOccurrence.to == "10:30",
  "Offenes Ende bleibt unbekannt mit 30-Minuten-Darstellung")
CalendarEngine.change(&w, item: origin, cancel: true)
check(CalendarEngine.on("2026-10-27", workspace: w).isEmpty, "Ausfall blendet Termin aus")
check(
  CalendarEngine.on("2026-10-27", workspace: w, cancelled: true).first?.cancelled == true,
  "Ausfälle lassen sich anzeigen und wiederherstellen")
var groups = w
groups.set(
  "offerings", [offering(), offering("b", day: "2026-10-22", selected: false, group: "B")])
let a = CalendarEngine.on("2026-10-19", workspace: groups)[0]
let b = CalendarEngine.on("2026-10-22", workspace: groups, all: true)[0]
let countBefore = groups.records("offerings").count
CalendarEngine.choose(&groups, main: a, alternative: b, future: true, keepBoth: false)
check(
  groups.records("offerings").count == countBefore, "Gruppenwechsel erzeugt keine geklonten Serien")
check(
  CalendarEngine.on("2026-11-02", workspace: groups).isEmpty
    && CalendarEngine.on("2026-11-05", workspace: groups).count == 1, "Zukünftiger Gruppenwechsel")
let futureB = CalendarEngine.on("2026-11-05", workspace: groups)[0]
let futureA = CalendarEngine.on("2026-11-02", workspace: groups, all: true)[0]
CalendarEngine.choose(&groups, main: futureB, alternative: futureA, future: true, keepBoth: false)
check(
  CalendarEngine.on("2026-11-09", workspace: groups).count == 1
    && groups.records("offerings").count == 2, "Rückwechsel bewahrt ursprüngliche IDs")
check(a.lessonKey == b.lessonKey, "Alternativgruppen teilen einen Lernschlüssel pro Woche")
var learning = Workspace.empty
LearningEngine.feedback(&learning, item: a, attended: true, rating: "understood", topic: "Matrizen")
LearningEngine.feedback(&learning, item: a, attended: true, rating: "understood", topic: "Matrizen")
check(
  learning.records("learningCheckins").count == 1 && learning.records("scoreEvents").count == 2,
  "Wiederholter Check-in gibt keine doppelten Einträge")
check(
  LearningEngine.progress(learning, key: a.lessonKey).yellow == 3,
  "Verstandener Besuch ergibt drei gelbe Stufen")
LearningEngine.session(
  &learning, moduleID: "m1", duration: 30, rating: "understood", kind: "review", date: "2026-10-19",
  keys: [a.lessonKey])
check(
  LearningEngine.progress(learning, key: a.lessonKey).green == 3,
  "Erste gute Lernsession ergibt drei grüne Stufen")
LearningEngine.session(
  &learning, moduleID: "m1", duration: 30, rating: "understood", kind: "review", date: "2026-10-20",
  keys: [a.lessonKey])
check(
  LearningEngine.progress(learning, key: a.lessonKey).green == 4,
  "Wiederholung festigt den Lernstoff")
var boost = Workspace.empty
boost["streakDays"] = .strings((1...6).map { Dates.add(Dates.today, -$0) })
let previous = boost
LearningEngine.award(
  &boost, id: "test", moduleID: "m1", type: "todo-completed", source: "t1", points: 20,
  label: "Test")
LearningEngine.applyAwards(previous: previous, next: &boost)
check(boost.records("scoreEvents")[0].n("points") == 30, "Siebentägige Serie gibt 1,5-fache Punkte")
var planW = w
planW.set("offerings", [offering()])
planW.set(
  "assessments",
  [
    Record([
      "id": .string("e1"), "moduleId": .string("m1"), "semesterId": .string("s1"),
      "type": .string("exam"), "title": .string("Klausur"), "date": .string("2026-11-10"),
    ])
  ])
planW["studySchedule"] = .object([
  "weekdays": .array([.number(0), .number(1), .number(2), .number(3), .number(4)]),
  "excludedDates": .strings(["2026-10-27"]),
])
let plan = StudyPlanner.build(planW, reference: "2026-10-19")
check(!plan.blocks.isEmpty, "Prüfung erzeugt einen Lernplan")
check(
  plan.blocks.allSatisfy {
    $0.date != "2026-10-27" && $0.date < "2026-11-10" && Dates.weekday($0.date) < 5
  }, "Lernplan respektiert Frist, freie Tage und Wochentage")
let windows = StudyPlanner.windows(planW, day: "2026-10-19", prefs: StudyPlanner.preferences(planW))
check(
  windows.allSatisfy { $0.to <= 590 || $0.from >= 730 },
  "Lernzeitfenster halten Veranstaltungspuffer frei")
let v: JSONValue = .object([
  "topics": .array([
    .object([
      "label": .string("Analysis"), "category": .string("Vorlesung"),
      "slots": .array([
        .object([
          "day": .number(2), "from": .string("08:00"), "duration": .number(90),
          "room": .string("MA 001"), "alternative": .string("A"),
        ])
      ]),
    ])
  ]), "assessments": .array([]), "exceptions": .array([]),
])
let imported = try ScheduleImporter.apply(v, moduleID: "m1", workspace: planW)
let importedAgain = try ScheduleImporter.apply(v, moduleID: "m1", workspace: imported)
check(
  imported.records("offerings").count == importedAgain.records("offerings").count,
  "KI-Import ist bei erneuter Übernahme idempotent")
var bad = v
bad["topics"] = .array([
  .object([
    "label": .string("Fehler"), "category": .string("Vorlesung"),
    "slots": .array([
      .object(["day": .number(9), "from": .string("28:00"), "duration": .number(-5)])
    ]),
  ])
])
check(
  (try? ScheduleImporter.apply(bad, moduleID: "m1", workspace: planW)) == nil,
  "Ungültige KI-Termine werden vor dem Speichern abgewiesen")
let pair = WebRules.call(
  "days", date: "2026-10-23",
  extra: ["mode": .string("two"), "end": .number(4), "shift": .number(1)])
check(
  pair == .strings(["2026-10-26", "2026-10-27"]), "Zwei-Tage-Wechsel überspringt das Wochenende")
check(
  WebRules.call("time", date: "930").string == "09:30"
    && WebRules.call("time", date: "24:01").string.isEmpty,
  "Kompakte Uhrzeit und ungültige Mitternacht")
var changeW = planW
CalendarEngine.change(&changeW, item: a, date: "2026-10-20", from: "09:00", to: "", future: true)
check(
  changeW.records("offerings")[0]["scheduleChanges"].array.count == 1
    && CalendarEngine.on("2026-11-03", workspace: changeW).first?.unknownEnd == true,
  "Zukünftiges Verschieben bewahrt offenes Ende und erstellt genau eine Zeitregel")
var onceW = planW
onceW.set("offerings", [a.offering, b.offering])
CalendarEngine.choose(&onceW, main: a, alternative: b, future: false, keepBoth: false)
let chosen = CalendarEngine.on(b.date, workspace: onceW).first
check(
  chosen?.id == b.id && CalendarEngine.on(a.date, workspace: onceW).isEmpty, "Einzelne Ersatzgruppe"
)
if let chosen { CalendarEngine.apply(&onceW, chosen, "undo") }
check(
  CalendarEngine.on(a.date, workspace: onceW).first?.id == a.id
    && CalendarEngine.on(b.date, workspace: onceW).isEmpty,
  "Rücknahme stellt beide Seiten der Auswahl wieder her")
var c = a
c.offering["id"] = .string("c")
c.from = "11:00"
c.to = "13:00"
var d = b
d.from = "12:00"
d.to = "14:00"
let lanes = CalendarLanes.arrange([a, c, d])
check(
  lanes.map(\.lane) == [0, 1, 0] && lanes.allSatisfy { $0.count == 2 },
  "Kettenüberschneidung hat stabile Spalten")
check(WebRules.call("directory", planW) != .null, "Modulverzeichnis lädt auch ohne optionale Daten")
check(
  WebRules.call("timeline", planW, date: "2026-10-19", id: "m1").array.count > 1,
  "Lernzeitachse liefert Stationen")
check(
  WebRules.call("trend", planW, date: "2026-10-19", id: "m1")["points"].array.count > 0,
  "Punkteverlauf liefert Grundlinie")

let firstGroup = "content-study:" + learning.records("learningSessions")[0].id
let firstAwards = learning.records("scoreEvents").filter { $0.s("groupId") == firstGroup }
check(
  firstAwards.count == 2 && firstAwards.contains { $0.s("type") == "content-learned" },
  "Lernzeit und erstmalig gelernter Stoff gehören zur selben Belohnung")
let secondGroup = "content-study:" + learning.records("learningSessions")[1].id
check(
  learning.records("scoreEvents").filter { $0.s("groupId") == secondGroup }.map { $0.n("points") }
    == [60], "Wiederholung belohnt nur die neuen Minuten")
var attendance = Workspace.empty
LearningEngine.feedback(&attendance, item: a, attended: false, rating: nil, topic: "")
check(attendance.records("scoreEvents").isEmpty, "Abwesenheit erzeugt keine Null-Punkte-Ereignisse")
LearningEngine.feedback(&attendance, item: a, attended: true, rating: "partial", topic: "")
var originalEvents = attendance.records("scoreEvents")
originalEvents[0]["occurredAt"] = .string("2026-10-19T10:00:00Z")
originalEvents[0]["custom"] = .string("vorhanden")
attendance.set("scoreEvents", originalEvents)
LearningEngine.feedback(&attendance, item: a, attended: true, rating: "understood", topic: "")
let corrected = attendance.records("scoreEvents")[0]
check(
  corrected["occurredAt"] == originalEvents[0]["occurredAt"]
    && corrected.s("custom") == "vorhanden",
  "Korrektur erhält ursprünglichen Zeitpunkt und unbekannte Felder")

var display = w
var late = offering("late", selected: false, group: "C")
late["from"] = .string("12:00")
late["to"] = .string("14:00")
display.set("offerings", [offering(), offering("same", selected: false, group: "B"), late])
check(
  CalendarEngine.visible("2026-10-19", workspace: display).map { $0.offering.id } == [
    "o1", "late",
  ], "Alternativen in belegten Zeiten bleiben im Detail, angrenzende erscheinen im Plan")
display["calendarPreferences"]["showAlternatives"] = .bool(false)
check(
  CalendarEngine.visible("2026-10-19", workspace: display).map { $0.offering.id } == ["o1"],
  "Ausgeblendete Alternativen fehlen auch in freien Zeitfenstern")
print("\n\(passed) Logikprüfungen erfolgreich.")
