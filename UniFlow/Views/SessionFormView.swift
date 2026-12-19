import SwiftUI

struct SessionFormView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  var moduleID: String
  var initialKeys: [String] = []
  var timer: Record? = nil
  var contentOnly = false
  var initialDuration = 30
  var closePanel: (() -> Void)? = nil
  @UFState private var duration = "30"
  @UFState private var date = Dates.today
  @UFState private var kind = "review"
  @UFState private var rating = "partial"
  @UFState private var keys: Set<String> = []
  @UFState private var saved = false
  var body: some View {
    UFForm {
      UFGroup(store.workspace.module(moduleID).name) {
        if timer == nil {
          UFInputPanel(title: "Lerndauer", value: $duration, kind: .duration)
        } else {
          TextField("Minuten", text: $duration).keyboardType(.decimalPad)
        }
        DateInput(title: "Tag", value: $date)
        UFChoice(
          "Art", selection: $kind,
          options: [("review", "Nachbereitung"), ("exam", "Prüfungsvorbereitung")])
      }
      UFGroup("Verständnis nach dem Lernen") {
        UFChoice("Verständnis", selection: $rating, options: [] + LearningEngine.ratings)
      }
      UFGroup(contentOnly ? "Gelernte Einheiten" : "Gelernte Einheiten · optional") {
        ForEach(CalendarEngine.lessons(store.workspace, moduleID: moduleID)) { item in
          Toggle(
            isOn: Binding(
              get: { keys.contains(item.lessonKey) },
              set: { if $0 { keys.insert(item.lessonKey) } else { keys.remove(item.lessonKey) } })
          ) {
            VStack(alignment: .leading) {
              Text(LearningEngine.topic(store.workspace, item))
              Text(Dates.label(item.date, short: true)).font(UFTheme.font(11)).foregroundStyle(
                .secondary)
            }
          }.toggleStyle(UFSwitch(check: true))
        }
      }
      Button(contentOnly ? "Stoff eintragen" : "Lernen speichern") { save() }.buttonStyle(
        UFButtonStyle(primary: true)
      ).disabled(saved || (contentOnly && keys.isEmpty))
    }.ufTitle(contentOnly ? "Stoff gelernt" : "Lernen eintragen").navigationBarTitleDisplayMode(
      .inline
    ).onAppear {
      keys = Set(initialKeys)
      duration = String(initialDuration)
      if let timer {
        duration = String(format: "%.2f", max(0.01, LearningEngine.elapsed(timer) / 60000))
      }
    }
  }
  func save() {
    let text = duration.replacingOccurrences(of: ",", with: ".")
    let parts = text.split(separator: ":").compactMap { Double($0) }
    let value: Double?
    if text.contains(":"), parts.count == 2, parts[1] < 60 {
      value = parts[0] * 60 + parts[1]
    } else {
      value = Double(text)
    }
    guard let minutes = value, minutes > 0, minutes.isFinite else {
      store.error = "Bitte eine positive Lerndauer eingeben."
      return
    }
    if let timer,
      store.workspace.records("learningSessions").contains(where: { $0.s("timerId") == timer.id })
    {
      saved = true
      dismiss()
      return
    }
    store.edit { w in
      LearningEngine.session(
        &w, moduleID: moduleID, duration: minutes, rating: rating, kind: kind, date: date,
        keys: Array(keys).sorted(), timer: timer)
      if let timer, w["studyTimer"].string("id") == timer.id { w["studyTimer"] = .null }
    }
    saved = true
    if let closePanel { closePanel() } else { dismiss() }
  }
}
struct SessionHistoryView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String? = nil
  @UFState private var editing: Record?
  @UFState private var pendingDelete: Record?
  var sessions: [Record] {
    store.workspace.records("learningSessions").filter {
      moduleID == nil || $0.s("moduleId") == moduleID
    }.sorted { ($0.s("date"), $0.s("updatedAt")) > ($1.s("date"), $1.s("updatedAt")) }
  }
  var body: some View {
    UFList {
      ForEach(sessions) { s in
        Button {
          editing = s
        } label: {
          VStack(alignment: .leading, spacing: 4) {
            Text(store.workspace.module(s.s("moduleId")).name).font(UFTheme.font(15, .semibold))
            Text("\(s.n("duration").formatted()) Min. · \(Dates.label(s.s("date"), short: true))")
              .font(UFTheme.font(11))
            Text(LearningEngine.label(s.s("rating"))).font(UFTheme.font(11)).foregroundStyle(
              .secondary)
          }
        }
        HStack {
          Button("Löschen", role: .destructive) { pendingDelete = s }
        }.ufConfirmation(
          "Lernaktivität löschen?",
          isPresented: Binding(
            get: { pendingDelete?.id == s.id }, set: { if !$0 { pendingDelete = nil } })
        ) {
          Button("Löschen", role: .destructive) {
            pendingDelete = nil
            store.edit { w in
              w.remove("learningSessions", s.id)
              var events = w.records("scoreEvents")
              for i in events.indices where events[i].s("sourceId") == s.id {
                events[i]["reversedAt"] = .string(Dates.now)
              }
              w.set("scoreEvents", events)
            }
          }
        }
      }
      if sessions.isEmpty {
        EmptyState(
          title: "Noch keine Lernaktivitäten",
          detail: "Starte einen Fokus-Timer oder trage deine Lernzeit ein.", icon: "clock")
      }
    }.ufTitle("Lernaktivitäten").ufSheet(item: $editing) { s in
      NavigationStack { SessionEditView(session: s) }
    }
  }
}
struct SessionEditView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  @UFState var session: Record
  var body: some View {
    UFForm {
      TextField(
        "Minuten",
        value: Binding(get: { session.n("duration") }, set: { session["duration"] = .number($0) }),
        format: .number
      ).keyboardType(.decimalPad)
      DateInput(
        title: "Tag",
        value: Binding(get: { session.s("date") }, set: { session["date"] = .string($0) }))
      UFChoice(
        "Verständnis",
        selection: Binding(get: { session.s("rating") }, set: { session["rating"] = .string($0) }),
        options: [] + LearningEngine.ratings)
      Button("Speichern") {
        guard session.n("duration") > 0 else { return }
        session["updatedAt"] = .string(Dates.now)
        store.edit { w in
          w.upsert("learningSessions", session)
          LearningEngine.award(
            &w, id: "study-minutes:" + session.id, moduleID: session.s("moduleId"),
            type: "study-minutes", source: session.id, points: session.n("duration") * 2,
            label: "Lernzeit aktualisiert")
        }
        dismiss()
      }
    }.ufTitle("Lernaktivität bearbeiten")
  }
}
