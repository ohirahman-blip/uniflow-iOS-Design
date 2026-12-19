import SwiftUI

struct AssessmentsView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String? = nil
  @State private var editor: EditorRequest?
  @State private var allAttempts = false
  var assessments: [Record] {
    let all = store.workspace.records("assessments")
    return all.filter {
      (moduleID == nil || $0.s("moduleId") == moduleID)
        && $0.s("semesterId") == store.workspace.activeSemesterID
        && (allAttempts || CalendarEngine.selected($0, all: all))
    }.sorted { $0.s("date").isEmpty ? false : $1.s("date").isEmpty || $0.s("date") < $1.s("date") }
  }
  var body: some View {
    UFList {
      Toggle("Alle Alternativtermine zeigen", isOn: $allAttempts)
      ForEach(assessments) { a in
        NavigationLink {
          AssessmentDetailView(id: a.id)
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            Text(a.s("title")).font(UFTheme.font(15, .semibold)).strikethrough(a.b("completed"))
            Text(store.workspace.module(a.s("moduleId")).name).font(UFTheme.font(11))
              .foregroundStyle(
                .secondary)
            Text(
              Dates.label(a.s("date"), short: true)
                + (a.s("from").isEmpty ? "" : " · " + a.s("from"))
            ).font(UFTheme.font(11))
            if !a.s("date").isEmpty && a.s("date") >= Dates.today {
              Text("In \(Dates.distance(Dates.today, a.s("date"))) Tagen").font(UFTheme.font(11))
                .foregroundStyle(.orange)
            }
          }
        }
      }
      if assessments.isEmpty {
        EmptyState(
          title: "Noch keine Prüfungen",
          detail: "Füge Prüfungen und Abgaben mit Datum oder ohne Termin hinzu.",
          icon: "graduationcap")
      }
    }.ufTitle("Prüfungen & Abgaben").toolbar {
      Button {
        editor = EditorRequest(
          .assessment, RecordDefaults.make(.assessment, store.workspace, moduleID: moduleID))
      } label: {
        Image(systemName: "plus")
      }
    }.sheet(item: $editor) { RecordEditorView($0) }
  }
}
struct AssessmentDetailView: View {
  @EnvironmentObject var store: AppStore
  var id: String
  @State private var editor: EditorRequest?
  var a: Record { store.workspace.records("assessments").first { $0.id == id } ?? Record() }
  var body: some View {
    UFList {
      Section {
        Text(a.s("title")).font(UFTheme.font(22, .semibold))
        Text(store.workspace.module(a.s("moduleId")).name)
        Text(Dates.label(a.s("date")))
        if !a.s("from").isEmpty { Text(a.s("from") + (a.s("to").isEmpty ? "" : "–" + a.s("to"))) }
        Text(a.s("notes"))
        Text("Gewichtung: \(a.n("weight").formatted()) %").font(UFTheme.font(11)).foregroundStyle(
          .secondary)
      }
      Section {
        Toggle(
          "Erledigt",
          isOn: Binding(
            get: { a.b("completed") },
            set: { value in
              var next = a
              next["completed"] = .bool(value)
              store.save("assessments", next)
            }))
        Button("Bearbeiten") { editor = EditorRequest(.assessment, a) }
        Button("Weiteren Alternativtermin hinzufügen") {
          var next = a
          next["id"] = .string(Record.uid())
          next["componentId"] = .string(CalendarEngine.component(a))
          next["selected"] = .bool(false)
          next["completed"] = .bool(false)
          editor = EditorRequest(.assessment, next)
        }
      }
      Section("Terminauswahl") {
        ForEach(
          store.workspace.records("assessments").filter {
            CalendarEngine.component($0) == CalendarEngine.component(a)
          }
        ) { row in
          Button {
            store.edit { w in
              var all = w.records("assessments")
              for i in all.indices
              where CalendarEngine.component(all[i]) == CalendarEngine.component(a) {
                all[i]["selected"] = .bool(all[i].id == row.id)
              }
              w.set("assessments", all)
            }
          } label: {
            HStack {
              Text(Dates.label(row.s("date"), short: true))
              Spacer()
              if CalendarEngine.selected(row, all: store.workspace.records("assessments")) {
                Image(systemName: "checkmark")
              }
            }
          }
        }
      }
      if a.s("type") == "exam" {
        Section("Prüfungsstoff") {
          ForEach(CalendarEngine.lessons(store.workspace, moduleID: a.s("moduleId"))) { item in
            Toggle(
              LearningEngine.topic(store.workspace, item),
              isOn: Binding(
                get: {
                  !StudyPlanner.preferences(store.workspace)["excludedByExam"][a.id].array.contains(
                    .string(item.lessonKey))
                },
                set: { on in
                  var excluded = StudyPlanner.preferences(store.workspace)["excludedByExam"][a.id]
                    .array.filter { $0.string != item.lessonKey }
                  if !on { excluded.append(.string(item.lessonKey)) }
                  store.edit { $0["studySchedule"]["excludedByExam"][a.id] = .array(excluded) }
                }))
          }
        }
      }
    }.ufTitle("Prüfungsdetails").sheet(item: $editor) { RecordEditorView($0) }
  }
}
