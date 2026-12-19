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
  var body: some View {
    NavigationStack {
      UFForm {
        UFGroup(kind.title) {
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
          UFGroup("Lernzeit") {
            DateInput(title: "Tag", value: text("date"))
            TextField("Minuten", value: number("duration", 60), format: .number).keyboardType(
              .decimalPad)
            UFChoice(
              "Art", selection: text("kind", "review"),
              options: [("review", "Nachbereitung"), ("exam", "Prüfungsvorbereitung")])
          }
        }
        if existing {
          UFGroup { Button("\(kind.title) löschen", role: .destructive) { deleting = true } }
        }
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        UFPanelHeading(title: kind.title + (existing ? " bearbeiten" : " hinzufügen")).padding(
          .horizontal, 20
        ).background(UFTheme.surface)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        Button {
          save()
        } label: {
          HStack {
            Text(existing ? "Speichern" : "Hinzufügen")
            UFIcon("ArrowRight", 17)
          }.frame(maxWidth: .infinity)
        }
        .buttonStyle(UFButtonStyle(primary: true)).padding(.horizontal, 18).padding(.vertical, 12)
        .background(UFTheme.surface)
      }.toolbar(.hidden, for: .navigationBar)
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
  }
  var modulePicker: some View {
    UFChoice(
      "Modul", selection: text("moduleId"),
      options: (kind == .offering || kind == .task ? [("", "Freies Lernen")] : [])
        + store.workspace.modules.map { ($0.id, $0.name) })
  }
  @ViewBuilder var moduleFields: some View {
    TextField("Kurzname", text: text("shortName"))
    TextField("LP", value: number("credits", 6), format: .number).keyboardType(.decimalPad)
    UFChoice(
      "Status", selection: text("status", "current"),
      options: ["current", "planned", "passed", "recognized", "failed", "open"].map {
        ($0, statusLabel($0))
      })
    TextField("Note · optional", text: text("grade")).keyboardType(.decimalPad)
    UFChoice(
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
    UFChoice(
      "Abschluss", selection: text("level", "Bachelor"),
      options: [("Bachelor", "Bachelor"), ("Master", "Master")])
    TextField("Ziel-LP", value: number("targetCredits", 180), format: .number).keyboardType(
      .decimalPad)
    DateInput(title: "Studienbeginn", value: text("studyStartSemester"), optional: true)
  }
  @ViewBuilder var semesterFields: some View {
    DateInput(title: "Beginn", value: text("start"))
    DateInput(title: "Ende", value: text("end"))
    DateInput(title: "Vorlesungsende", value: text("lectureEnd"))
    Toggle("Archiviert", isOn: flag("archived"))
  }
  var offeringFields: some View {
    Group {
      UFGroup("Inhalt und Gruppe") {
        UFChoice(
          "Art", selection: text("category", "Vorlesung"),
          options: ["Vorlesung", "Übung", "Tutorium", "Seminar", "Praktikum", "Freies Lernen"].map {
            ($0, $0)
          })
        TextField("Thema / Inhalt", text: text("contentLabel"))
        UFChoice(
          "Inhaltsgruppe", selection: text("contentId", draft.id),
          options: [(draft.id, "Eigener Inhalt")]
            + contentGroups.map { ($0.s("contentId", $0.id), $0.s("contentLabel", $0.name)) })
        Toggle("In meinem Plan anzeigen", isOn: flag("selected", true))
        UFChoice(
          "Wichtigkeit", selection: text("importance", "normal"),
          options: [("low", "Niedrig"), ("normal", "Normal"), ("high", "Hoch")])
      }
      UFGroup("Termin · gesamte Serie") {
        DateInput(title: "Erster Termin", value: text("date"))
        TimeInput(title: "Beginn", value: text("from"))
        TimeInput(title: "Ende", value: text("to"), optional: true)
        UFChoice(
          "Wiederholung", selection: text("recurrence", "weekly"),
          options: [("once", "Einmalig"), ("weekly", "Wöchentlich"), ("biweekly", "Alle 2 Wochen")])
        if draft.s("recurrence") != "once" {
          DateInput(title: "Bis", value: text("endDate"), minimum: draft.s("date"))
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
      UFGroup("Termin") {
        UFChoice(
          "Art", selection: text("type", "exam"),
          options: [("exam", "Prüfung"), ("homework", "Hausaufgabe")])
        DateInput(title: "Datum", value: text("date"), optional: true)
        TimeInput(title: "Beginn", value: text("from"), optional: true)
        TimeInput(title: "Ende", value: text("to"), optional: true)
        Toggle("Erledigt", isOn: flag("completed"))
        TextField("Notizen", text: text("notes"), axis: .vertical).lineLimit(3...8)
      }
      if draft.s("type") == "exam" {
        UFGroup("Prüfungsbestandteil") {
          UFChoice(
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
    UFGroup("Zugeordnete Module") {
      ForEach(store.workspace.modules) { m in
        Toggle(m.name, isOn: selected("moduleIds", m.id)).toggleStyle(UFSwitch(check: true))
      }
    }
  }
  var taskFields: some View {
    UFGroup("Details") {
      DateInput(title: "Fällig am", value: text("dueDate"), optional: true)
      TimeInput(title: "Uhrzeit", value: text("dueTime"), optional: true)
      TextField("Notiz", text: text("note"), axis: .vertical).lineLimit(3...8)
      TextField("Punkte", value: number("points", 20), format: .number).keyboardType(.numberPad)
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
