import SwiftUI

struct SettingsView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Einstellungen").font(UFTheme.font(25, .semibold)).tracking(-0.75)
          Spacer()
        }.padding(.bottom, 18)
        destination("Profil", icon: "person", detail: store.workspace["profile"].string) {
          ProfileSettingsView()
        }
        destination("Studium", icon: "graduationcap", detail: store.workspace.degree?.name ?? "") {
          DegreeSettingsView()
        }
        if store.admin {
          destination(
            "Administration", icon: "checkmark.shield", detail: "Konten und Studienkatalog"
          ) { AdminView() }
        }
        if store.premium {
          destination("KI-Modus", icon: "sparkles", detail: "Empfehlungen und UniFlow+") {
            AISettingsView()
          }
        }
        destination("Deine Daten", icon: "externaldrive", detail: store.status) {
          DataSettingsView()
        }
        destination(
          "Deine KI verbinden", icon: "point.3.connected.trianglepath.dotted",
          detail: "Einrichtung vorbereiten"
        ) { AIConnectionView() }
        destination(
          "Semester", icon: "calendar.badge.clock", detail: store.workspace.semester?.name ?? ""
        ) { SemesterSettingsView() }
        destination(
          "LP-Ziel", icon: "target",
          detail:
            "\(Int(store.workspace.passedCredits)) von \(Int(store.workspace.degree?.n("targetCredits",180) ?? 180)) LP"
        ) { CreditsSettingsView() }
        destination("Lernplan", icon: "book.closed", detail: "Lerntage und Zeitfenster") {
          StudyPlanSettingsView()
        }
        destination("Stundenplan", icon: "calendar", detail: "Ansicht und Alternativen") {
          CalendarSettingsView()
        }
        destination(
          "Darstellung", icon: "paintpalette",
          detail: store.workspace["theme"].string == "light" ? "Hell" : "Dunkel"
        ) { AppearanceSettingsView() }
        destination("Sound", icon: "speaker.wave.2", detail: "Soundeffekte und Feedback") {
          SoundSettingsView()
        }
        destination("Mitteilungen", icon: "bell", detail: "Erinnerungen und E-Mail") {
          NotificationSettingsView()
        }
        Button("Abmelden", role: .destructive) { Task { await store.logout() } }.font(
          UFTheme.font(12)
        ).padding(.top, 20).padding(.bottom, 12)
      }.frame(maxWidth: 760, alignment: .leading).padding(.horizontal, 18).padding(.top, 12)
        .padding(.bottom, 24).frame(maxWidth: .infinity)
    }.background(UFTheme.page).ufTitle("")
  }
  func destination<Destination: View>(
    _ title: String, icon: String, detail: String, @ViewBuilder target: () -> Destination
  ) -> some View {
    NavigationLink(destination: target) {
      HStack(spacing: 12) {
        UFIcon(icon, 20).frame(width: 24)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(UFTheme.font(14, .semibold))
          if !detail.isEmpty { Text(detail).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted) }
        }.frame(maxWidth: .infinity, alignment: .leading)
        UFIcon("chevron.right", 12).foregroundStyle(UFTheme.muted)
          .frame(width: 18)
      }.padding(.vertical, 16).padding(.horizontal, 14).background(
        UFTheme.surface, in: RoundedRectangle(cornerRadius: 16)
      ).foregroundStyle(UFTheme.text)
    }.buttonStyle(.plain)
  }
}
struct ProfileSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var name = ""
  var body: some View {
    UFForm {
      UFGroup("Dein Profil") {
        TextField("Name", text: $name)
        LabeledContent("E-Mail", value: store.localMode ? "Lokal" : store.client.email)
        Button("Speichern") {
          store.setValue("profile", .string(name.trimmingCharacters(in: .whitespacesAndNewlines)))
        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.ufTitle("Profil").onAppear { name = store.workspace["profile"].string }
  }
}
struct DegreeSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var editor: EditorRequest?
  var body: some View {
    UFList {
      ForEach(store.workspace.records("degrees")) { d in
        UFGroup(d.name) {
          Text(d.s("university") + " · " + d.s("level"))
          if d.id != store.workspace.activeDegreeID {
            Button("Dieses Studium öffnen") {
              store.edit { w in
                w["activeDegreeId"] = .string(d.id)
                w["activeSemesterId"] = .string(
                  w.records("semesters").filter { $0.s("degreeId") == d.id }.sorted {
                    $0.s("start") > $1.s("start")
                  }.first?.id ?? "")
              }
            }
          }
          Button("Bearbeiten") { editor = EditorRequest(.degree, d) }
        }
      }
      UFAction("Studium hinzufügen", "plus") {
        editor = EditorRequest(.degree, RecordDefaults.make(.degree, store.workspace))
      }
      NavigationLink {
        ModuleDirectorySettingsView()
      } label: {
        Label {
          Text("Module verwalten")
        } icon: {
          UFIcon("books.vertical", 17)
        }
      }
      if store.signedIn { NavigationLink("Module aus Katalog hinzufügen") { CatalogView() } }
    }.ufTitle("Studium").ufSheet(item: $editor) { RecordEditorView($0) }
  }
}
struct ModuleDirectorySettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var editor: EditorRequest?
  var body: some View {
    UFList {
      ForEach(
        store.workspace.records("modules").filter {
          $0.s("degreeId") == store.workspace.activeDegreeID
        }
      ) { m in
        Button {
          editor = EditorRequest(.module, m)
        } label: {
          ModuleRow(module: m).opacity(m.b("hidden") ? 0.4 : 1)
        }
      }
      Button("Modul hinzufügen") {
        editor = EditorRequest(.module, RecordDefaults.module(store.workspace))
      }
    }.ufTitle("Module verwalten").ufSheet(item: $editor) { RecordEditorView($0) }
  }
}
struct SemesterSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var editor: EditorRequest?
  var body: some View {
    UFList {
      ForEach(
        store.workspace.records("semesters").filter {
          $0.s("degreeId") == store.workspace.activeDegreeID
        }.sorted { $0.s("start") > $1.s("start") }
      ) { s in
        UFGroup {
          HStack {
            Text(s.name).font(UFTheme.font(15, .semibold))
            Spacer()
            if s.id == store.workspace.activeSemesterID {
              UFIcon("checkmark", 18).foregroundStyle(Color.uniFlow)
            }
          }
          Text(s.s("start") + " – " + s.s("end")).font(UFTheme.font(11))
          Button("Öffnen") { store.setValue("activeSemesterId", .string(s.id)) }
          Button("Bearbeiten") { editor = EditorRequest(.semester, s) }
        }
      }
      UFAction("Nächstes Semester hinzufügen", "plus") {
        editor = EditorRequest(.semester, RecordDefaults.make(.semester, store.workspace))
      }
    }.ufTitle("Semester").ufSheet(item: $editor) { RecordEditorView($0) }
  }
}
struct CreditsSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var target = 180.0
  var body: some View {
    UFForm {
      TextField("Ziel-LP", value: $target, format: .number).keyboardType(.decimalPad)
      Button("Speichern") {
        if var d = store.workspace.degree {
          d["targetCredits"] = .number(target)
          store.save("degrees", d)
        }
      }.disabled(target <= 0)
      Text("Erreicht: \(Int(store.workspace.passedCredits)) LP").foregroundStyle(UFTheme.muted)
      NavigationLink("Weitere Ziele") { GoalsView() }
    }.ufTitle("LP-Ziel").onAppear {
      target = store.workspace.degree?.n("targetCredits", 180) ?? 180
    }
  }
}
struct CalendarSettingsView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    UFForm {
      Toggle(
        "Alternativtermine zeigen",
        isOn: Binding(
          get: { store.workspace["calendarPreferences"].bool("showAlternatives", true) },
          set: { v in store.edit { $0["calendarPreferences"]["showAlternatives"] = .bool(v) } }))
      UFChoice(
        "Woche endet am",
        selection: Binding(
          get: { Int(store.workspace["weekEndDay"].number) },
          set: { store.setValue("weekEndDay", .number(Double($0))) }),
        options: [(4, "Freitag"), (5, "Samstag"), (6, "Sonntag")])
      Text(
        "Einzelne Termine lassen sich im Plan verschieben, aussetzen oder als Ausfall markieren."
      ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
    }.ufTitle("Stundenplan")
  }
}
struct AppearanceSettingsView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    UFForm {
      UFChoice(
        "Darstellung",
        selection: Binding(
          get: { store.workspace["theme"].string }, set: { store.setValue("theme", .string($0)) }),
        options: [("dark", "Dunkel"), ("light", "Hell")])
    }.ufTitle("Darstellung")
  }
}
struct SoundSettingsView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    UFForm {
      Toggle(
        "Soundeffekte",
        isOn: Binding(
          get: { store.workspace["soundEffects"].bool },
          set: { store.setValue("soundEffects", .bool($0)) }))
      Text(
        "Diese Einstellung wird mit der Webapp synchronisiert. Die iOS-App nutzt dezentes Feedback beim Speichern."
      ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
    }.ufTitle("Sound")
  }
}
struct AIConnectionView: View {
  @UFState private var url = ""
  var body: some View {
    UFForm {
      UFGroup {
        Text(
          "Die Chatbot-Schnittstelle ist im Repository vorbereitet. Sie ist noch keine vollständig eingerichtete ChatGPT- oder dot-Verbindung."
        )
        TextField("Adresse deiner UniFlow-Webapp", text: $url).keyboardType(.URL)
          .textInputAutocapitalization(.never)
        if let endpoint = URL(
          string: url.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/mcp"),
          endpoint.scheme == "https"
        {
          ShareLink(item: endpoint) {
            Label {
              Text("Schnittstellenadresse teilen")
            } icon: {
              UFIcon("square.and.arrow.up", 17)
            }
          }
        }
      } footer: {
        Text(
          "Die Freischaltung benötigt die vorhandene MCP-Migration, Server-Konfiguration und ein vom Chatbot unterstütztes Anmeldeverfahren. Hierdurch wird nichts auf dem Server aktiviert."
        )
      }
    }.ufTitle("Deine KI verbinden")
  }
}
