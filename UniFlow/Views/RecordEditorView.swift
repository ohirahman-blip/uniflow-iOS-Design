import PhotosUI
import SwiftUI

enum EditorKind: String {
  case module, degree, semester, offering, assessment, goal, task, plan
  var collection: String {
    switch self {
    case .module: "modules"
    case .degree: "degrees"
    case .semester: "semesters"
    case .offering: "offerings"
    case .assessment: "assessments"
    case .goal: "creditGoals"
    case .task: "studyTasks"
    case .plan: "learningPlans"
    }
  }
  var title: String {
    switch self {
    case .module: "Modul"
    case .degree: "Studium"
    case .semester: "Semester"
    case .offering: "Veranstaltung"
    case .assessment: "Prüfung / Hausaufgabe"
    case .goal: "Ziel"
    case .task: "Aufgabe"
    case .plan: "Lernblock"
    }
  }
}
struct EditorRequest: Identifiable {
  let id = UUID()
  var kind: EditorKind
  var draft: Record
  init(_ kind: EditorKind, _ draft: Record) {
    self.kind = kind
    self.draft = draft
  }
}
enum RecordDefaults {
  static let colors = [
    "#EC9A83", "#929DDC", "#7EBBAA", "#E5C47C", "#B5A0C9", "#7EB9D5", "#E6A7BB", "#D990BF",
  ]
  static func module(_ w: Workspace) -> Record { make(.module, w) }
  static func make(_ kind: EditorKind, _ w: Workspace, moduleID: String? = nil) -> Record {
    let id = Record.uid()
    let moduleID = moduleID ?? w.modules.first?.id ?? ""
    var r = Record([
      "id": .string(id), "degreeId": .string(w.activeDegreeID),
      "semesterId": .string(w.activeSemesterID), "moduleId": .string(moduleID),
    ])
    let fields: [String: JSONValue]
    switch kind {
    case .module:
      fields = [
        "name": .string(""), "shortName": .string(""), "credits": .number(6),
        "color": .string(colors[w.modules.count % colors.count]), "status": .string("current"),
        "grade": .string(""), "counted": .bool(true), "hidden": .bool(false),
        "semesterIds": .strings([w.activeSemesterID]),
      ]
    case .degree:
      fields = [
        "name": .string(""), "university": .string(""), "level": .string("Bachelor"),
        "targetCredits": .number(180),
        "studyStartSemester": .string(Dates.semester(degreeID: "").s("start")),
      ]
    case .semester:
      return Dates.semester(
        Dates.add(w.semester?.s("end") ?? Dates.today, 1), degreeID: w.activeDegreeID)
    case .offering:
      fields = [
        "name": .string(""), "category": .string("Vorlesung"), "contentLabel": .string(""),
        "contentId": .string(id), "alternativeId": .string(id), "date": .string(Dates.today),
        "endDate": .string(max(Dates.today, w.semester?.s("lectureEnd") ?? Dates.today)),
        "from": .string("10:00"), "to": .string("12:00"), "recurrence": .string("weekly"),
        "selected": .bool(true), "room": .string(""), "overrides": .object([:]),
        "importance": .string("normal"),
      ]
    case .assessment:
      fields = [
        "title": .string(""), "type": .string("exam"), "date": .string(Dates.today),
        "from": .string(""), "to": .string(""), "completed": .bool(false), "selected": .bool(true),
        "componentId": .string(id), "weight": .number(100),
      ]
    case .goal:
      fields = ["name": .string(""), "targetCredits": .number(20), "moduleIds": .array([])]
    case .task:
      fields = [
        "title": .string(""), "dueDate": .string(""), "dueTime": .string(""), "note": .string(""),
        "points": .number(20), "createdAt": .string(Dates.now), "updatedAt": .string(Dates.now),
      ]
    case .plan:
      fields = [
        "title": .string(""), "date": .string(Dates.today), "duration": .number(60),
        "kind": .string("review"),
      ]
    }
    for (k, v) in fields { r[k] = v }
    return r
  }
}

struct RecordEditorView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let kind: EditorKind
  @UFState private var draft: Record
  @UFState private var deleting = false
  @UFState private var photo: PhotosPickerItem?
  init(_ request: EditorRequest) {
    kind = request.kind
    _draft = UFState(initialValue: request.draft)
  }
  func text(_ key: String, _ fallback: String = "") -> Binding<String> {
    Binding(get: { draft.s(key, fallback) }, set: { draft[key] = .string($0) })
  }
  func number(_ key: String, _ fallback: Double = 0) -> Binding<Double> {
    Binding(get: { draft.n(key, fallback) }, set: { draft[key] = .number($0) })
  }
  func flag(_ key: String, _ fallback: Bool = false) -> Binding<Bool> {
    Binding(get: { draft.b(key, fallback) }, set: { draft[key] = .bool($0) })
  }
  var existing: Bool { store.workspace.records(kind.collection).contains { $0.id == draft.id } }
  private var actionTitle: String {
    if existing { return "Speichern" }
    switch kind {
    case .goal, .plan, .semester, .degree: return "Erstellen"
    default: return "Hinzufügen"
    }
  }

  private var heading: String {
    let name = kind == .assessment
      ? (draft.s("type") == "homework" ? "Hausaufgabe" : "Prüfung")
      : kind.title
    return name + " " + (existing ? "bearbeiten" : actionTitle.lowercased())
  }

  private var closeButton: some View {
    Button { dismiss() } label: {
      Image(systemName: "xmark").font(.body.weight(.semibold))
        .frame(width: 30, height: 30)
    }
    .buttonBorderShape(.circle)
    .accessibilityLabel("Schließen")
  }

  private var header: some View {
    HStack(spacing: 8) {
      Group {
        if #available(iOS 26.0, *) {
          closeButton.buttonStyle(.glass)
        } else {
          closeButton.buttonStyle(.bordered)
        }
      }.frame(width: 48, height: 48)
      Text(heading).font(UFTheme.font(20)).multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
      Color.clear.frame(width: 48, height: 1)
    }
    .padding(.horizontal, 12)
    .padding(.top, 22)
    .padding(.bottom, 6)
  }

    private var actionBar: some View {
        Button {
            save()
        } label: {
            HStack {
                Text(actionTitle)
                UFIcon("ArrowRight", 17)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(UFButtonStyle(primary: true))
        .padding(.horizontal, 18)
        .padding(.vertical, 12)

    }

  var body: some View {
    VStack(spacing: 0) {
      header
      Form {
        Section {
          TextField(
            kind == .assessment || kind == .task || kind == .plan ? "Titel" : "Name",
            text: text(kind == .assessment || kind == .task || kind == .plan ? "title" : "name"))
          if [.offering, .assessment, .task, .plan].contains(kind) { modulePicker }
          if kind == .module { moduleFields }
          if kind == .degree { degreeFields }
          if kind == .semester { semesterFields }
          if kind == .goal {
            TextField("Ziel-LP", value: number("targetCredits", 20), format: .number).keyboardType(
              .decimalPad)
          }
        }
        if kind == .offering { offeringFields }
        if kind == .assessment { assessmentFields }
        if kind == .goal { goalFields }
        if kind == .task { taskFields }
        if kind == .plan {
          Section("Lernzeit") {
            EditorDateInput(title: "Tag", value: text("date"))
            TextField("Minuten", value: number("duration", 60), format: .number).keyboardType(
              .decimalPad)
            EditorChoice(
              "Art", selection: text("kind", "review"),
              options: [("review", "Nachbereitung"), ("exam", "Prüfungsvorbereitung")])
          }
        }
        if existing {
          Section { Button("\(kind.title) löschen", role: .destructive) { deleting = true } }
        }
      }
      .formStyle(.grouped)
      .contentMargins(.top, 8, for: .scrollContent)
      .scrollDismissesKeyboard(.interactively)
      .scrollContentBackground(.hidden)
      .textFieldStyle(.plain)
      .toggleStyle(.switch)
      .buttonStyle(.automatic)
      .font(UFTheme.font(13))
      .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
      .toolbar(.hidden, for: .navigationBar)
      .ufConfirmation(
        "\(kind.title) endgültig löschen?", isPresented: $deleting, titleVisibility: .visible
      ) {
        Button("Löschen", role: .destructive) {
          deleting = false
          remove()
          dismiss()
        }
      } message: {
        Text(
          kind == .module
            ? "Auch Termine und Lernfortschritte dieses Moduls werden entfernt."
            : "Diese Änderung wird mit deiner Webapp synchronisiert.")
      }
      .onChange(of: photo) { _, value in
        Task {
          if let bytes = try? await value?.loadTransferable(type: Data.self),
            let image = UIImage(data: bytes),
            let data = image.preparingThumbnail(of: CGSize(width: 1200, height: 800))?.jpegData(
              compressionQuality: 0.75)
          {
            draft["coverImage"] = .string("data:image/jpeg;base64," + data.base64EncodedString())
          }
        }
      }
    }
    .foregroundStyle(UFTheme.text)
    .tint(UFTheme.text)
    .background(Color.clear)
  }
  var modulePicker: some View {
    EditorChoice(
      "Modul", selection: text("moduleId"),
      options: (kind == .offering || kind == .task ? [("", "Freies Lernen")] : [])
        + store.workspace.modules.map { ($0.id, $0.name) })
  }
  @ViewBuilder var moduleFields: some View {
    TextField("Kurzname", text: text("shortName"))
    TextField("LP", value: number("credits", 6), format: .number).keyboardType(.decimalPad)
    EditorChoice(
      "Status", selection: text("status", "current"),
      options: ["current", "planned", "passed", "recognized", "failed", "open"].map {
        ($0, statusLabel($0))
      })
    TextField("Note · optional", text: text("grade")).keyboardType(.decimalPad)
    EditorChoice(
      "Farbe", selection: text("color", "#EC9A83"), options: RecordDefaults.colors.map { ($0, $0) })
    Toggle("LP anrechnen", isOn: flag("counted", true))
    Toggle("Modul ausblenden", isOn: flag("hidden"))
    PhotosPicker(selection: $photo, matching: .images) {
      Label {
        Text("Titelbild auswählen")
      } icon: {
        UFIcon("photo", 17)
      }
    }
    if !draft.s("coverImage").isEmpty {
      Button("Titelbild entfernen", role: .destructive) { draft["coverImage"] = .null }
    }
    ForEach(
      store.workspace.records("semesters").filter {
        $0.s("degreeId") == store.workspace.activeDegreeID
      }
    ) { s in Toggle(s.name, isOn: selected("semesterIds", s.id)).toggleStyle(UFSwitch(check: true))
    }
  }
  @ViewBuilder var degreeFields: some View {
    TextField("Hochschule", text: text("university"))
    EditorChoice(
      "Abschluss", selection: text("level", "Bachelor"),
      options: [("Bachelor", "Bachelor"), ("Master", "Master")])
    TextField("Ziel-LP", value: number("targetCredits", 180), format: .number).keyboardType(
      .decimalPad)
    EditorDateInput(title: "Studienbeginn", value: text("studyStartSemester"), optional: true)
  }
  @ViewBuilder var semesterFields: some View {
    EditorDateInput(title: "Beginn", value: text("start"))
    EditorDateInput(title: "Ende", value: text("end"))
    EditorDateInput(title: "Vorlesungsende", value: text("lectureEnd"))
    Toggle("Archiviert", isOn: flag("archived"))
  }
  var offeringFields: some View {
    Group {
      Section("Inhalt und Gruppe") {
        EditorChoice(
          "Art", selection: text("category", "Vorlesung"),
          options: ["Vorlesung", "Übung", "Tutorium", "Seminar", "Praktikum", "Freies Lernen"].map {
            ($0, $0)
          })
        TextField("Thema / Inhalt", text: text("contentLabel"))
        EditorChoice(
          "Inhaltsgruppe", selection: text("contentId", draft.id),
          options: [(draft.id, "Eigener Inhalt")]
            + contentGroups.map { ($0.s("contentId", $0.id), $0.s("contentLabel", $0.name)) })
        Toggle("In meinem Plan anzeigen", isOn: flag("selected", true))
        EditorChoice(
          "Wichtigkeit", selection: text("importance", "normal"),
          options: [("low", "Niedrig"), ("normal", "Normal"), ("high", "Hoch")])
      }
      Section("Termin · gesamte Serie") {
        EditorDateInput(title: "Erster Termin", value: text("date"))
        EditorTimeInput(title: "Beginn", value: text("from"))
        EditorTimeInput(title: "Ende", value: text("to"), optional: true)
        EditorChoice(
          "Wiederholung", selection: text("recurrence", "weekly"),
          options: [("once", "Einmalig"), ("weekly", "Wöchentlich"), ("biweekly", "Alle 2 Wochen")])
        if draft.s("recurrence") != "once" {
          EditorDateInput(title: "Bis", value: text("endDate"), minimum: draft.s("date"))
        }
        TextField("Raum", text: text("room"))
        TextField("Lehrperson", text: text("organizer"))
        TextField("Online-Link", text: text("onlineLink")).keyboardType(.URL)
          .textInputAutocapitalization(.never)
      }
    }
  }
  var contentGroups: [Record] {
    var seen: Set<String> = [draft.id]
    return store.workspace.records("offerings").filter {
      $0.s("moduleId") == draft.s("moduleId") && seen.insert($0.s("contentId", $0.id)).inserted
    }
  }
  var assessmentFields: some View {
    Group {
      Section("Termin") {
        EditorChoice(
          "Art", selection: text("type", "exam"),
          options: [("exam", "Prüfung"), ("homework", "Hausaufgabe")])
        EditorDateInput(title: "Datum", value: text("date"), optional: true)
        EditorTimeInput(title: "Beginn", value: text("from"), optional: true)
        EditorTimeInput(title: "Ende", value: text("to"), optional: true)
        Toggle("Erledigt", isOn: flag("completed"))
        TextField("Notizen", text: text("notes"), axis: .vertical).lineLimit(3...8)
      }
      if draft.s("type") == "exam" {
        Section("Prüfungsbestandteil") {
          EditorChoice(
            "Alternativtermin zu", selection: text("componentId", draft.id),
            options: [(draft.id, "Eigener Bestandteil")]
              + assessmentGroups.map { (CalendarEngine.component($0), $0.s("title")) })
          Toggle("Diesen Termin wählen", isOn: flag("selected", true))
          Slider(value: number("weight", 100), in: 0...100, step: 1) { Text("Gewichtung") }
          Text("Gewichtung: \(Int(draft.n("weight", 100))) %")
        }
      }
    }
  }
  var assessmentGroups: [Record] {
    var seen: Set<String> = [draft.id]
    return store.workspace.records("assessments").filter {
      $0.s("moduleId") == draft.s("moduleId") && $0.s("type") == "exam"
        && seen.insert(CalendarEngine.component($0)).inserted
    }
  }
  var goalFields: some View {
    Section("Zugeordnete Module") {
      ForEach(store.workspace.modules) { m in
        Toggle(m.name, isOn: selected("moduleIds", m.id)).toggleStyle(UFSwitch(check: true))
      }
    }
  }
  var taskFields: some View {
    Section("Details") {
      EditorDateInput(title: "Fällig am", value: text("dueDate"), optional: true)
      EditorTimeInput(title: "Uhrzeit", value: text("dueTime"), optional: true)
      TextField("Notiz", text: text("note"), axis: .vertical).lineLimit(3...8)
      LabeledContent("Punkte") {
        TextField("Punkte", value: number("points", 20), format: .number)
          .keyboardType(.numberPad).multilineTextAlignment(.trailing)
          .frame(maxWidth: 100)
      }
    }
  }
  func selected(_ key: String, _ id: String) -> Binding<Bool> {
    Binding(
      get: { draft[key].array.contains(.string(id)) },
      set: { on in
        var values = draft[key].array.filter { $0 != .string(id) }
        if on { values.append(.string(id)) }
        draft[key] = .array(values)
      })
  }
  func save() {
    var next = draft
    let titleKey = [.assessment, .task, .plan].contains(kind) ? "title" : "name"
    guard !next.s(titleKey).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      store.error = "Bitte einen Namen eingeben."
      return
    }
    if kind == .module {
      guard next.n("credits") >= 0 else {
        store.error = "LP müssen mindestens 0 sein."
        return
      }
      if next.s("shortName").isEmpty {
        next["shortName"] = .string(
          String(next.name.split(separator: " ").compactMap(\.first)).uppercased())
      }
    }
    if kind == .degree || kind == .goal {
      guard next.n("targetCredits") > 0 else {
        store.error = "Das LP-Ziel muss größer als 0 sein."
        return
      }
    }
    if kind == .semester {
      guard next.s("start") <= next.s("lectureEnd"), next.s("lectureEnd") <= next.s("end") else {
        store.error = "Prüfe Beginn, Vorlesungsende und Ende des Semesters."
        return
      }
    }
    if kind == .offering {
      if next.s("recurrence") == "once" { next["endDate"] = next["date"] }
      guard Dates.validTime(next.s("from")),
        next.s("to").isEmpty
          || (Dates.validTime(next.s("to"), allow24: true) && next.s("to") > next.s("from")),
        next.s("endDate") >= next.s("date")
      else {
        store.error = "Prüfe die Uhrzeiten und das Enddatum."
        return
      }
      if next.s("moduleId").isEmpty { next["category"] = .string("Freies Lernen") }
      if let semester = store.workspace.semester,
        next.s("date") < semester.s("start") || next.s("date") > semester.s("end")
          || next.s("endDate") > semester.s("end")
      {
        store.error = "Die Serie muss innerhalb des gewählten Semesters liegen."
        return
      }
      if !next.s("onlineLink").isEmpty,
        !["https", "http"].contains(URL(string: next.s("onlineLink"))?.scheme ?? "")
      {
        store.error = "Bitte einen gültigen Online-Link eingeben."
        return
      }
    }
    if kind == .assessment {
      guard next.s("from").isEmpty || Dates.validTime(next.s("from")),
        next.s("to").isEmpty
          || (Dates.validTime(next.s("to"), allow24: true) && next.s("to") > next.s("from"))
      else {
        store.error = "Prüfe die Prüfungszeiten."
        return
      }
    }
    if kind == .plan && next.n("duration") <= 0 {
      store.error = "Bitte eine positive Lerndauer eingeben."
      return
    }
    if kind == .task { next["updatedAt"] = .string(Dates.now) }
    let wasNew = !existing
    store.edit { w in
      w.upsert(kind.collection, next)
      if kind == .module && wasNew {
        LearningEngine.award(
          &w, id: "module-created:" + next.id, moduleID: next.id, type: "module-created",
          source: next.id, points: 100, label: "Startbonus")
      }
      if kind == .assessment {
        let key = CalendarEngine.component(next)
        var rows = w.records("assessments")
        if next.b("selected") {
          rows = rows.map { r in
            var v = r
            if v.id != next.id && CalendarEngine.component(v) == key {
              v["selected"] = .bool(false)
            }
            return v
          }
        }
        let groupKeys = Set(
          rows.filter { $0.s("moduleId") == next.s("moduleId") }.map(CalendarEngine.component))
        let others = groupKeys.filter { $0 != key }
        let chosen = others.isEmpty ? 100.0 : next.n("weight", 100)
        rows = rows.map { row in
          var v = row
          if v.s("moduleId") == next.s("moduleId") {
            v["weight"] = .number(
              CalendarEngine.component(v) == key
                ? chosen : (100 - chosen) / Double(max(1, others.count)))
          }
          return v
        }
        w.set("assessments", rows)
      }
      if kind == .degree && wasNew {
        let s = Dates.semester(degreeID: next.id)
        w.upsert("semesters", s)
        w["activeDegreeId"] = .string(next.id)
        w["activeSemesterId"] = .string(s.id)
      }
    }
    dismiss()
  }
  func remove() {
    store.edit { w in
      w.remove(kind.collection, draft.id)
      if kind == .module {
        for key in [
          "offerings", "assessments", "learningCheckins", "lessonTopics", "learningSessions",
          "learningPlans", "studyTasks", "scoreEvents",
        ] { w.set(key, w.records(key).filter { $0.s("moduleId") != draft.id }) }
        var goals = w.records("creditGoals")
        for i in goals.indices {
          goals[i]["moduleIds"] = .array(
            goals[i]["moduleIds"].array.filter { $0.string != draft.id })
        }
        w.set("creditGoals", goals)
        if w["studyTimer"].string("moduleId") == draft.id { w["studyTimer"] = .null }
      }
      if kind == .semester {
        for key in ["offerings", "assessments"] {
          w.set(key, w.records(key).filter { $0.s("semesterId") != draft.id })
        }
        if w.activeSemesterID == draft.id {
          w["activeSemesterId"] = .string(
            w.records("semesters").first { $0.s("degreeId") == w.activeDegreeID }?.id ?? "")
        }
      }
      if kind == .degree && w.activeDegreeID == draft.id {
        w["activeDegreeId"] = .string(w.records("degrees").first?.id ?? "")
        w["activeSemesterId"] = .string(
          w.records("semesters").first { $0.s("degreeId") == w.activeDegreeID }?.id ?? "")
      }
    }
  }
}

private struct EditorChoice: View {
  let title: String
  @Binding var selection: String
  let options: [(String, String)]
  @State private var searching = false
  @State private var query = ""
  @State private var custom = ""
  @State private var entering = false

  init(_ title: String, selection: Binding<String>, options: [(String, String)]) {
    self.title = title
    _selection = selection
    self.options = options
  }

  private var label: String {
    options.first { $0.0 == selection }?.1 ?? selection
  }

  @ViewBuilder private func optionLabel(_ name: String) -> some View {
    if name.hasPrefix("#") {
      Label {
        Text(name)
      } icon: {
        Image(systemName: "circle.fill").renderingMode(.original).foregroundStyle(Color(hex: name))
      }
    } else {
      Text(name)
    }
  }

  var body: some View {
    Group {
      if options.count > 9 {
        Button {
          query = ""
          searching = true
        } label: {
          HStack {
            Text(title)
            Spacer()
            optionLabel(label).foregroundStyle(UFTheme.muted)
            Image(systemName: "chevron.up.chevron.down").font(.caption)
          }
        }
        .sheet(isPresented: $searching) {
          NavigationStack {
            List {
              ForEach(options.indices, id: \.self) { index in
                let item = options[index]
                if query.isEmpty || item.1.localizedCaseInsensitiveContains(query) {
                  Button {
                    selection = item.0
                    searching = false
                  } label: {
                    HStack {
                      optionLabel(item.1)
                      Spacer()
                      if selection == item.0 { Image(systemName: "checkmark") }
                    }
                  }

                }
              }
            }
            .font(UFTheme.font(13))
            .scrollContentBackground(.hidden)
            .background(UFTheme.surface)
            .searchable(text: $query, prompt: "Suchen")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                Button("Schließen") { searching = false }
              }
            }
          }
          .tint(UFTheme.text)
          .presentationDetents([.medium, .large])
        }
      } else {
        Picker(title, selection: $selection) {
          if !options.contains(where: { $0.0 == selection }) {
            Text(selection.isEmpty ? "Auswählen" : selection).tag(selection)
          }
          ForEach(options.indices, id: \.self) { index in
            optionLabel(options[index].1).tag(options[index].0)
          }
        }
        .pickerStyle(.menu)
      }
      if options.contains(where: { $0.1 == "Vorlesung" }) {
        Button("Eigene Art …") { custom = ""; entering = true }
          .alert("Eigene Art", isPresented: $entering) {
            TextField("Bezeichnung", text: $custom)
            Button("Abbrechen", role: .cancel) {}
            Button("Übernehmen") {
              selection = String(custom.trimmingCharacters(in: .whitespacesAndNewlines).prefix(45))
            }.disabled(custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }
      }
    }
    .font(UFTheme.font(13))
    .foregroundStyle(UFTheme.text)
    .tint(UFTheme.text)

  }
}

private struct EditorDateInput: View {
  let title: String
  @Binding var value: String
  var optional = false
  var minimum = "", maximum = ""

  var body: some View {
    let lower = Dates.validDate(minimum) ? Dates.date(minimum) : Date.distantPast
    let upper = Dates.validDate(maximum) ? Dates.date(maximum) : Date.distantFuture
    let initial = min(max(Dates.date(Dates.today), lower), upper)
    if lower <= upper {
      EditorPickerRow(title: title, value: $value, optional: optional,
                      initial: initial, bounds: lower...upper)
    } else {
      Text("Datumsbereich prüfen")
    }
  }
}

private struct EditorTimeInput: View {
  let title: String
  @Binding var value: String
  var optional = false

  var body: some View {
    EditorPickerRow(title: title, value: $value, optional: optional,
                    initial: Date(), bounds: nil)
  }
}

private struct EditorPickerRow: View {
  let title: String
  @Binding var value: String
  let optional: Bool
  let initial: Date
  let bounds: ClosedRange<Date>?
  @State private var choosing = false
  @State private var draft = Date()

  private var prompt: String { bounds == nil ? "Uhrzeit wählen" : "Datum wählen" }

  private func openPicker() {
    if let bounds {
      let day = Dates.validDate(value) ? Dates.date(value) : initial
      draft = min(max(day, bounds.lowerBound), bounds.upperBound)
    } else {
      let minutes = Dates.validTime(value) ? Dates.minutes(value)
        : Dates.calendar.component(.hour, from: Date()) * 60 + Dates.calendar.component(.minute, from: Date())
      draft = Dates.calendar.date(from: DateComponents(year: 2001, month: 1, day: 15,
        hour: minutes / 60, minute: minutes % 60)) ?? initial
    }
    choosing = true
  }

  private func apply() {
    if bounds != nil {
      value = Dates.iso(draft)
    } else {
      let parts = Dates.calendar.dateComponents([.hour, .minute], from: draft)
      value = Dates.clock((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
    }
    choosing = false
  }

  var body: some View {
    HStack {
      Text(title)
      Spacer()
      Button(action: openPicker) {
        Text(value.isEmpty ? prompt : (bounds == nil ? value : Dates.label(value, short: true)))
          .foregroundStyle(value.isEmpty ? UFTheme.muted : UFTheme.text)
          .padding(.vertical, 8)
      }
      .buttonStyle(.borderless)
      .accessibilityHint(Text("\(title) ändern"))
      if optional && !value.isEmpty {
        Button { value = "" } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(UFTheme.muted)
            .frame(width: 32, height: 40)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(title) entfernen")
      }
    }
    .font(UFTheme.font(13))
    .foregroundStyle(UFTheme.text)
    .sheet(isPresented: $choosing) {
      NavigationStack {
        ScrollView {
          if let bounds {
            DatePicker(title, selection: $draft, in: bounds, displayedComponents: .date)
              .datePickerStyle(.graphical).labelsHidden().padding(.horizontal)
          } else {
            DatePicker(title, selection: $draft, displayedComponents: .hourAndMinute)
              .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
            if optional && title == "Ende" {
              Button("Tagesende (24:00)") { value = "24:00"; choosing = false }
                .font(UFTheme.font(13))
            }
          }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Abbrechen") { choosing = false }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Fertig") { apply() }
          }
        }
      }
      .tint(UFTheme.text)
      .presentationDetents([.height(bounds == nil ? 340 : 480), .large])
      .presentationDragIndicator(.visible)
    }
  }
}

#Preview("Aufgabe hinzufügen") {
    let store = AppStore()

    UFPanel {
        RecordEditorView(
            EditorRequest(
                .task,
                RecordDefaults.make(.task, store.workspace)
            )
        )
    }
    .environmentObject(store)
}
