import SwiftUI

struct EventDetailView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let item: Occurrence
  @State private var future = false
  @State private var keepBoth = false
  @State private var moveDate = ""
  @State private var moveFrom = ""
  @State private var moveTo = ""
  @State private var moving = false
  @State private var editor: EditorRequest?
  @State private var feedback = false
  var current: Occurrence {
    let o =
      store.workspace.records("offerings").first { $0.id == item.offering.id } ?? item.offering
    return CalendarEngine.occurrence(o, item.origin, all: true, cancelled: true) ?? item
  }
  var body: some View {
    UFList {
      Section {
        EventRow(item: current)
        Text(Dates.label(current.date))
        if !current.offering.s("organizer").isEmpty {
          Label(current.offering.s("organizer"), systemImage: "person")
        }
        if let url = URL(string: current.offering.s("onlineLink")),
          ["https", "http"].contains(url.scheme ?? "")
        {
          Link("Online teilnehmen", destination: url)
        }
      }
      Section {
        NavigationLink {
          LessonFeedbackView(item: current)
        } label: {
          Label("Besuch und Verständnis eintragen", systemImage: "checkmark.bubble")
        }.disabled(current.date > Dates.today)
      }
      Section("Änderungen anwenden") {
        Picker("Umfang", selection: $future) {
          Text("Nur diesen Termin").tag(false)
          Text("Ab diesem Termin").tag(true)
        }.pickerStyle(.inline)
      }
      Section {
        Button("Termin verschieben", systemImage: "calendar.badge.clock") {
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
        Button(
          current.cancelled ? "Termin wiederherstellen" : "Termin ausfallen lassen",
          systemImage: current.cancelled ? "arrow.uturn.backward" : "calendar.badge.minus"
        ) {
          store.edit {
            CalendarEngine.change(&$0, item: current, cancel: !current.cancelled, future: future)
          }
        }
        Button("Besuch aussetzen", systemImage: "eye.slash") {
          store.edit { CalendarEngine.change(&$0, item: current, selected: false, future: future) }
          dismiss()
        }
        Button("Gesamte Serie bearbeiten", systemImage: "pencil") {
          editor = EditorRequest(.offering, current.offering)
        }
        Button("Alternative hinzufügen", systemImage: "plus") {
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
        Section("Alternativen und Überschneidungen") {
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
      .sheet(item: $editor) { RecordEditorView($0) }
  }
  var alternatives: [Occurrence] {
    let sameContent = store.workspace.records("offerings").filter { o in
      o.id != current.offering.id && o.s("moduleId") == current.offering.s("moduleId")
        && o.s("contentId", o.s("familyId", o.id)) == current.contentID
        && o.s("alternativeId", o.id) != current.offering.s("alternativeId", current.offering.id)
    }
    var result = sameContent.compactMap { o in
      CalendarEngine.occurrence(
        o, Dates.add(Dates.monday(current.origin), Dates.weekday(o.s("date"))), all: true)
    }
    for other in CalendarEngine.on(current.date, workspace: store.workspace, all: true)
    where other.id != current.id && !result.contains(where: { $0.id == other.id })
      && Dates.minutes(other.from) < Dates.minutes(current.to)
      && Dates.minutes(other.to) > Dates.minutes(current.from)
    { result.append(other) }
    return result
  }
  func choose(_ alt: Occurrence) {
    store.edit { w in
      CalendarEngine.choose(&w, main: current, alternative: alt, future: future, keepBoth: keepBoth)
    }
    dismiss()
  }
}
