import SwiftUI

struct EventDetailView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let item: Occurrence
  @UFState private var future = false
  @UFState private var keepBoth = false
  @UFState private var moveDate = ""
  @UFState private var moveFrom = ""
  @UFState private var moveTo = ""
  @UFState private var moving = false
  @UFState private var editor: EditorRequest?
  @UFState private var feedback = false
  var current: Occurrence {
    let o =
      store.workspace.records("offerings").first { $0.id == item.offering.id } ?? item.offering
    return CalendarEngine.occurrence(o, item.origin, all: true, cancelled: true) ?? item
  }
  var body: some View {
    UFList {
      UFGroup {
        EventRow(item: current)
        Text(Dates.label(current.date))
        if !current.offering.s("organizer").isEmpty {
          HStack {
            UFIcon("User", 17)
            Text(current.offering.s("organizer"))
          }
        }
        if let url = URL(string: current.offering.s("onlineLink")),
          ["https", "http"].contains(url.scheme ?? "")
        {
          Link("Online teilnehmen", destination: url)
        }
      }
      UFGroup {
        NavigationLink {
          LessonFeedbackView(item: current)
        } label: {
          Label {
            Text("Besuch und Verständnis eintragen")
          } icon: {
            UFIcon("checkmark.bubble", 17)
          }
        }.disabled(current.date > Dates.today)
      }
      UFGroup("Änderungen anwenden") {
        UFChoice(
          "Umfang", selection: $future,
          options: [(false, "Nur diesen Termin"), (true, "Ab diesem Termin")])
      }
      UFGroup {
        UFAction("Termin verschieben", "calendar.badge.clock") {
          moving.toggle()
          moveDate = current.date
          moveFrom = current.from
          moveTo = current.unknownEnd ? "" : current.to
        }
        if moving {
          DateInput(title: "Neuer Tag", value: $moveDate)
          TimeInput(title: "Beginn", value: $moveFrom)
          TimeInput(title: "Ende", value: $moveTo, optional: true)
          Button("Verschiebung speichern") {
            guard Dates.validTime(moveFrom),
              moveTo.isEmpty || Dates.validTime(moveTo, allow24: true) && moveTo > moveFrom
            else {
              store.error = "Prüfe die Uhrzeiten."
              return
            }
            store.edit {
              CalendarEngine.change(
                &$0, item: current, date: moveDate, from: moveFrom, to: moveTo, future: future)
            }
            moving = false
          }
        }
        UFAction(
          current.cancelled ? "Termin wiederherstellen" : "Termin ausfallen lassen",
          current.cancelled ? "Undo2" : "CircleX"
        ) {
          store.edit {
            CalendarEngine.change(&$0, item: current, cancel: !current.cancelled, future: future)
          }
        }
        UFAction("Besuch aussetzen", "eye.slash") {
          store.edit { CalendarEngine.change(&$0, item: current, selected: false, future: future) }
          dismiss()
        }
        UFAction("Gesamte Serie bearbeiten", "pencil") {
          editor = EditorRequest(.offering, current.offering)
        }
        UFAction("Alternative hinzufügen", "plus") {
          var draft = current.offering
          let id = Record.uid()
          draft["id"] = .string(id)
          draft["alternativeId"] = .string(id)
          draft["overrides"] = .object([:])
          draft["selected"] = .bool(false)
          draft["name"] = .string(current.offering.name + " · Alternative")
          editor = EditorRequest(.offering, draft)
        }
      }
      if !alternatives.isEmpty {
        UFGroup("Alternativen und Überschneidungen") {
          Toggle("Beide Termine behalten", isOn: $keepBoth)
          ForEach(alternatives) { alt in
            Button {
              choose(alt)
            } label: {
              VStack(alignment: .leading) {
                EventRow(item: alt)
                Text(Dates.label(alt.date, short: true)).font(UFTheme.font(11))
              }
            }
          }
        }
      }
    }.ufTitle(current.offering.name).navigationBarTitleDisplayMode(.inline)
      .ufSheet(item: $editor) { RecordEditorView($0) }
  }
  var alternatives: [Occurrence] {
    CalendarEngine.alternatives(current, workspace: store.workspace)
  }
  func choose(_ alt: Occurrence) {
    store.edit { w in
      CalendarEngine.choose(&w, main: current, alternative: alt, future: future, keepBoth: keepBoth)
    }
    dismiss()
  }
}
