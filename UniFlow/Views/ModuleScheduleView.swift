import SwiftUI

struct ModuleScheduleView: View {
  @EnvironmentObject var store: AppStore
  let moduleID: String
  @UFState private var editor: EditorRequest?
  var offerings: [Record] {
    store.workspace.records("offerings").filter {
      $0.s("moduleId") == moduleID && $0.s("semesterId") == store.workspace.activeSemesterID
    }.sorted {
      ($0.s("category"), $0.s("date"), $0.s("from")) < (
        $1.s("category"), $1.s("date"), $1.s("from")
      )
    }
  }
  var body: some View {
    UFList {
      UFGroup {
        NavigationLink {
          QuickScheduleView(moduleID: moduleID)
        } label: {
          Label {
            Text("Schnelleingabe mit KI")
          } icon: {
            UFIcon("sparkles", 17)
          }
        }
      }
      ForEach(offerings) { o in
        UFGroup(o.s("contentLabel", o.s("category"))) {
          Button {
            editor = EditorRequest(.offering, o)
          } label: {
            VStack(alignment: .leading, spacing: 4) {
              Text(o.name).font(UFTheme.font(15, .semibold))
              Text(Dates.label(o.s("date"), short: true) + " · " + o.s("from") + "–" + o.s("to"))
                .font(UFTheme.font(11))
              Text(
                o.s("room") + " · "
                  + (o.s("recurrence") == "weekly"
                    ? "Wöchentlich"
                    : o.s("recurrence") == "biweekly" ? "Alle 2 Wochen" : "Einmalig")
              ).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
            }
          }
          Toggle(
            "In meinem Plan",
            isOn: Binding(
              get: { o.b("selected", true) },
              set: { value in
                var next = o
                next["selected"] = .bool(value)
                store.save("offerings", next)
              }))
          Button("Gruppe / Alternative hinzufügen") {
            var draft = o
            let id = Record.uid()
            draft["id"] = .string(id)
            draft["alternativeId"] = .string(id)
            draft["selected"] = .bool(false)
            draft["overrides"] = .object([:])
            draft["name"] = .string(o.name + " · Alternative")
            editor = EditorRequest(.offering, draft)
          }
          ForEach(o["overrides"].object.keys.sorted(), id: \.self) { day in
            HStack {
              Text(Dates.label(day, short: true))
              Text(o["overrides"][day].bool("cancelled") ? "Entfällt" : "Geändert").font(
                UFTheme.font(11)
              )
              .foregroundStyle(UFTheme.muted)
              Spacer()
              Button("Zurücksetzen") {
                var next = o
                var overrides = next["overrides"].object
                overrides.removeValue(forKey: day)
                next["overrides"] = .object(overrides)
                store.save("offerings", next)
              }.font(UFTheme.font(11))
            }
          }
        }
      }
      if offerings.isEmpty {
        EmptyState(
          title: "Noch keine Veranstaltungen",
          detail: "Ergänze deine Vorlesungen, Übungen und Tutorien.", icon: "calendar")
      }
    }.ufTitle("Veranstaltungen") {
      Button {
        editor = EditorRequest(
          .offering, RecordDefaults.make(.offering, store.workspace, moduleID: moduleID))
      } label: {
        UFIcon("plus", 18)
      }
    }.ufSheet(item: $editor) { RecordEditorView($0) }
  }
}
