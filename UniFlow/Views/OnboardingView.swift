import SwiftUI

struct OnboardingView: View {
  @EnvironmentObject var store: AppStore
  @State private var name = ""
  @State private var degree = ""
  @State private var university = ""
  @State private var level = "Bachelor"
  @State private var credits = "180"
  @State private var catalog = false
  @State private var start = Dates.semester(degreeID: "").s("start")
  var body: some View {
    NavigationStack {
      UFForm {
        Section {
          Text("Willkommen bei UniFlow").font(UFTheme.font(22, .semibold))
          Text("Richte dein Studium ein. Module und Termine kannst du danach ergänzen.")
            .foregroundStyle(UFTheme.muted)
        }
        Section("Über dich") { TextField("Dein Name", text: $name) }
        Section("Dein Studium") {
          TextField("Hochschule", text: $university)
          TextField("Studiengang", text: $degree)
          Picker("Abschluss", selection: $level) {
            Text("Bachelor").tag("Bachelor")
            Text("Master").tag("Master")
          }
          TextField("Ziel-LP", text: $credits).keyboardType(.decimalPad)
          DateInput(title: "Studienbeginn", value: $start)
          if store.signedIn { Button("Aus Katalog auswählen") { catalog = true } }
        }
        Button("UniFlow starten") { finish() }.disabled(
          name.trimmingCharacters(in: .whitespaces).isEmpty
            || degree.trimmingCharacters(in: .whitespaces).isEmpty
            || university.trimmingCharacters(in: .whitespaces).isEmpty
            || (Double(credits) ?? 0) <= 0)
        Button("Abmelden", role: .destructive) { Task { await store.logout() } }
      }.ufTitle("Dein Start").sheet(isPresented: $catalog) {
        NavigationStack {
          CatalogView { row, uni in
            degree = row.name
            university = uni
            level = row.s("level", "Bachelor")
            credits = String(Int(row.n("target_credits", 180)))
            catalog = false
          }
        }
      }
    }
  }
  func finish() {
    let id = Record.uid()
    let d = Record([
      "id": .string(id), "name": .string(degree), "university": .string(university),
      "level": .string(level), "targetCredits": .number(Double(credits) ?? 180),
      "studyStartSemester": .string(Dates.semester(start, degreeID: id).s("start")),
    ])
    var semesters: [Record] = []
    var cursor = Dates.semester(start, degreeID: id)
    for _ in 0..<80 {
      if cursor.s("start") > Dates.today { break }
      semesters.append(cursor)
      cursor = Dates.semester(Dates.add(cursor.s("end"), 1), degreeID: id)
    }
    if semesters.isEmpty { semesters = [Dates.semester(degreeID: id)] }
    let active = semesters.last!
    store.edit { w in
      w["profile"] = .string(name)
      w.upsert("degrees", d)
      w["activeDegreeId"] = .string(id)
      w.set("semesters", semesters)
      w["activeSemesterId"] = .string(active.id)
    }
  }
}
struct CatalogView: View {
  @EnvironmentObject var store: AppStore
  var onSelect: ((Record, String) -> Void)?
  @State private var universities: [Record] = []
  @State private var degrees: [Record] = []
  @State private var modules: [Record] = []
  @State private var search = ""
  var body: some View {
    UFList {
      ForEach(degrees.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) })
      { row in
        let uni = universities.first { $0.id == row.s("university_id") }?.name ?? ""
        if let onSelect {
          Button {
            onSelect(row, uni)
          } label: {
            VStack(alignment: .leading) {
              Text(row.name)
              Text(uni + " · " + row.s("level")).font(UFTheme.font(11)).foregroundStyle(
                UFTheme.muted)
            }
          }
        } else {
          DisclosureGroup(row.name + " · " + uni) {
            ForEach(modules.filter { $0.s("degree_catalog_id") == row.id }) { module in
              Button("\(module.name) · \(Int(module.n("credits"))) LP") {
                var m = RecordDefaults.module(store.workspace)
                m["name"] = module["name"]
                m["credits"] = module["credits"]
                m["shortName"] = .string(String(module.name.prefix(5)))
                store.save("modules", m)
              }
            }
          }
        }
      }
      if degrees.isEmpty {
        EmptyState(
          title: "Kein Katalog geladen",
          detail: "Prüfe deine Verbindung oder trage dein Studium manuell ein.")
      }
    }.ufTitle("Studienkatalog").searchable(text: $search).task {
      do {
        universities = try await store.client.select("university_catalog")
        degrees = try await store.client.select("degree_catalog")
        modules = try await store.client.select("module_catalog")
      } catch { store.error = error.localizedDescription }
    }
  }
}
