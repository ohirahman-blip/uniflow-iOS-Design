import SwiftUI

struct StudyPlanView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String? = nil
  @UFState private var editor: EditorRequest?
  @UFState private var plan = StudyPlan()
  var blocks: [StudyBlock] { plan.blocks.filter { moduleID == nil || $0.moduleID == moduleID } }
  var body: some View {
    UFList {
      UFGroup {
        NavigationLink {
          StudyPlanSettingsView()
        } label: {
          Label {
            Text("Lerntage und Zeitfenster")
          } icon: {
            UFIcon("slider.horizontal.3", 17)
          }
        }
      }
      ForEach(Array(Set(blocks.map(\.date))).sorted(), id: \.self) { date in
        UFGroup(Dates.label(date, short: true)) {
          ForEach(blocks.filter { $0.date == date }) { block in
            NavigationLink {
              SessionFormView(moduleID: block.moduleID, initialKeys: [block.key])
            } label: {
              VStack(alignment: .leading, spacing: 5) {
                Text(store.workspace.module(block.moduleID).name).font(UFTheme.font(11))
                  .foregroundStyle(
                    .secondary)
                Text(block.title).font(UFTheme.font(15, .semibold))
                Text(
                  "\(block.minutes) Min. · "
                    + (block.target == 4
                      ? "Wiederholung" : block.target == 3 ? "Vertiefen" : "Erarbeiten")
                ).font(UFTheme.font(11))
                LessonProgressView(key: block.key)
              }
            }
          }
        }
      }
      UFGroup("Eigene Lernblöcke") {
        ForEach(
          store.workspace.records("learningPlans").filter {
            moduleID == nil || $0.s("moduleId") == moduleID
          }.sorted { $0.s("date") < $1.s("date") }
        ) { row in
          Button {
            editor = EditorRequest(.plan, row)
          } label: {
            VStack(alignment: .leading) {
              Text(row.s("title"))
              Text("\(Dates.label(row.s("date"), short: true)) · \(Int(row.n("duration"))) Min.")
                .font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
            }
          }
        }
        UFAction("Lernblock hinzufügen", "plus") {
          editor = EditorRequest(
            .plan, RecordDefaults.make(.plan, store.workspace, moduleID: moduleID))
        }
      }
      if !plan.notices.isEmpty {
        UFGroup("Hinweise") {
          ForEach(Array(plan.notices.enumerated()), id: \.offset) { _, notice in
            Text(notice).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
          }
        }
      }
    }.ufTitle("Lernplan").ufSheet(item: $editor) { RecordEditorView($0) }
      .task(id: store.workspace["lastUpdate"]) { plan = StudyPlanner.build(store.workspace) }
  }
}
struct StudyPlanSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var day = Dates.today
  @UFState private var startTime = "09:00"
  @UFState private var endTime = "20:00"
  var prefs: JSONValue { StudyPlanner.preferences(store.workspace) }
  func flag(_ key: String) -> Binding<Bool> {
    Binding(
      get: { prefs.bool(key) },
      set: { value in store.edit { $0["studySchedule"][key] = .bool(value) } })
  }
  var body: some View {
    UFForm {
      UFGroup {
        Toggle("Automatisch planen", isOn: flag("enabled"))
        Text(
          "Vollständige Lernblöcke und Wiederholungen werden auf freie Zeitfenster verteilt. Es gibt kein festes Tagesbudget."
        ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
      }
      UFGroup("Lerntage") {
        ForEach(
          Array(
            ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
              .enumerated()), id: \.offset
        ) { index, label in
          Toggle(
            label,
            isOn: Binding(
              get: { prefs["weekdays"].array.contains(.number(Double(index))) },
              set: { on in
                var days = prefs["weekdays"].array.filter { $0 != .number(Double(index)) }
                if on { days.append(.number(Double(index))) }
                store.edit {
                  $0["studySchedule"]["weekdays"] = .array(days.sorted { $0.number < $1.number })
                }
              }))
        }
      }
      UFGroup("Zeitfenster") {
        TimeInput(title: "Frühestens", value: $startTime)
        TimeInput(title: "Spätestens", value: $endTime)
        Toggle("Ende offen", isOn: flag("windowEndOpen"))
        Button("Zeitfenster speichern") {
          guard Dates.validTime(startTime), Dates.validTime(endTime, allow24: true),
            prefs.bool("windowEndOpen") || Dates.minutes(endTime) >= Dates.minutes(startTime) + 30
          else {
            store.error = "Bitte ein gültiges Zeitfenster von mindestens 30 Minuten eingeben."
            return
          }
          store.edit { w in
            w["studySchedule"]["windowStart"] = .number(Double(Dates.minutes(startTime)))
            w["studySchedule"]["windowEnd"] = .number(Double(Dates.minutes(endTime)))
          }
        }
      }
      UFGroup("Einzelne Tage freihalten") {
        DateInput(title: "Tag", value: $day)
        Button("Freihalten") {
          var days = Set(prefs["excludedDates"].array.map(\.string))
          days.insert(day)
          store.edit { $0["studySchedule"]["excludedDates"] = .strings(days.sorted()) }
        }
        ForEach(prefs["excludedDates"].array.map(\.string).sorted(), id: \.self) { day in
          HStack {
            Text(Dates.label(day, short: true))
            Spacer()
            Button(role: .destructive) {
              store.edit {
                $0["studySchedule"]["excludedDates"] = .array(
                  prefs["excludedDates"].array.filter { $0.string != day })
              }
            } label: {
              UFIcon("xmark.circle", 18)
            }
          }
        }
      }
    }.ufTitle("Lernplan einstellen").navigationBarTitleDisplayMode(.inline)
      .onAppear {
        startTime = Dates.clock(Int(prefs.number("windowStart", 540)))
        endTime = Dates.clock(Int(prefs.number("windowEnd", 1200)))
      }
  }
}


