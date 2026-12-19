import SwiftUI

struct AdminView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var accounts: [Record] = []
  @UFState private var search = ""
  @UFState private var busy = false
  var body: some View {
    UFList {
      TextField("Suchen", text: $search).autocorrectionDisabled()
      UFGroup("Konten") {
        ForEach(
          accounts.filter {
            search.isEmpty || $0.s("email").localizedCaseInsensitiveContains(search)
          }
        ) { row in
          Toggle(
            isOn: Binding(
              get: { row.b("premium") },
              set: { value in
                Task {
                  busy = true
                  do {
                    _ = try await store.client.rpc(
                      "admin_set_premium",
                      ["p_target": .string(row.s("user_id")), "p_premium": .bool(value)])
                    await load()
                  } catch { store.error = error.localizedDescription }
                  busy = false
                }
              })
          ) {
            VStack(alignment: .leading) {
              Text(row.s("email"))
              Text(row.s("created_at")).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
            }
          }.disabled(busy)
        }
      }
      UFGroup("Studienkatalog") {
        NavigationLink("Hochschulen") {
          AdminCatalogView(table: "university_catalog", title: "Hochschulen")
        }
        NavigationLink("Studiengänge") {
          AdminCatalogView(table: "degree_catalog", title: "Studiengänge")
        }
        NavigationLink("Module") { AdminCatalogView(table: "module_catalog", title: "Module") }
      }
    }.ufTitle("Administration").task { await load() }.refreshable {
      await load()
    }
  }
  func load() async {
    guard store.admin else { return }
    do {
      accounts = try await store.client.rpc("uniflow_admin_accounts").array.map { Record(raw: $0) }
    } catch { store.error = error.localizedDescription }
  }
}
struct AdminCatalogView: View {
  @EnvironmentObject var store: AppStore
  let table: String
  let title: String
  @UFState private var rows: [Record] = []
  @UFState private var editing: Record?
  var body: some View {
    UFList {
      ForEach(rows) { row in
        Button {
          editing = row
        } label: {
          Text(row.name).ufCard(radius: 14, padding: 12)
        }
      }
    }.ufTitle(title) {
      Button {
        editing = Record(["id": .string(Record.uid()), "name": .string("")])
      } label: {
        UFIcon("plus", 18)
      }
    }.task { await load() }.ufSheet(item: $editing, onDismiss: { Task { await load() } }) { row in
      AdminCatalogEditor(table: table, draft: row, existing: rows.contains { $0.id == row.id })
    }
  }
  func load() async {
    do {
      rows = try await store.client.select(
        table, query: [URLQueryItem(name: "order", value: "name")])
    } catch { store.error = error.localizedDescription }
  }
}
struct AdminCatalogEditor: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  var table: String
  @UFState var draft: Record
  var existing: Bool
  @UFState private var parents: [Record] = []
  @UFState private var deleting = false
  @UFState private var busy = false
  func text(_ key: String, fallback: String = "") -> Binding<String> {
    Binding(get: { draft.s(key, fallback) }, set: { draft[key] = .string($0) })
  }
  func number(_ key: String, fallback: Double) -> Binding<Double> {
    Binding(get: { draft.n(key, fallback) }, set: { draft[key] = .number($0) })
  }
  var parentKey: String { table == "degree_catalog" ? "university_id" : "degree_catalog_id" }
  var body: some View {
    NavigationStack {
      UFForm {
        TextField("Name", text: text("name"))
        if table != "university_catalog" {
          UFChoice(
            "Zugehörigkeit", selection: text(parentKey),
            options: [("", "Bitte auswählen")] + parents.map { ($0.id, $0.name) })
        }
        if table == "degree_catalog" {
          UFChoice(
            "Abschluss", selection: text("level", fallback: "Bachelor"),
            options: [("Bachelor", "Bachelor"), ("Master", "Master")])
          TextField("Ziel-LP", value: number("target_credits", fallback: 180), format: .number)
            .keyboardType(.numberPad)
        }
        if table == "module_catalog" {
          TextField("LP", value: number("credits", fallback: 6), format: .number).keyboardType(
            .decimalPad)
        }
        Button("Speichern") { save() }.disabled(
          busy || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if existing { Button("Löschen", role: .destructive) { deleting = true } }
      }.ufTitle("Katalogeintrag")
        .task {
          guard table != "university_catalog" else { return }
          do {
            parents = try await store.client.select(
              table == "degree_catalog" ? "university_catalog" : "degree_catalog")
          } catch { store.error = error.localizedDescription }
        }
        .ufConfirmation(
          "Katalogeintrag und untergeordnete Katalogdaten löschen?", isPresented: $deleting,
          titleVisibility: .visible
        ) {
          Button("Löschen", role: .destructive) {
            deleting = false
            Task {
              do {
                _ = try await store.client.request(
                  "/rest/v1/" + table, method: "DELETE",
                  query: [URLQueryItem(name: "id", value: "eq." + draft.id)])
                dismiss()
              } catch { store.error = error.localizedDescription }
            }
          }
        }
    }
  }
  func save() {
    guard table == "university_catalog" || !draft.s(parentKey).isEmpty else {
      store.error = "Bitte die Zugehörigkeit auswählen."
      return
    }
    busy = true
    Task {
      do {
        var fields: [String: JSONValue] = ["id": .string(draft.id), "name": .string(draft.name)]
        if table != "university_catalog" { fields[parentKey] = draft[parentKey] }
        if table == "degree_catalog" {
          fields["level"] = .string(draft.s("level", "Bachelor"))
          fields["target_credits"] = .number(draft.n("target_credits", 180))
        }
        if table == "module_catalog" { fields["credits"] = .number(draft.n("credits", 6)) }
        try await store.client.upsert(table, fields: fields, conflict: "id")
        dismiss()
      } catch { store.error = error.localizedDescription }
      busy = false
    }
  }
}
