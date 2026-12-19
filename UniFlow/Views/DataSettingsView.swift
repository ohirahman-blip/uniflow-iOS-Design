import SwiftUI
import UniformTypeIdentifiers

struct DataSettingsView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var exporting = false
  @UFState private var importing = false
  @UFState private var pending: Data?
  @UFState private var document = WorkspaceDocument(workspace: .empty)
  @UFState private var discard = false
  var body: some View {
    UFForm {
      UFGroup("Synchronisation") {
        LabeledContent("Status", value: store.status)
        if store.localMode {
          Text(
            "Diese Daten liegen nur auf diesem Gerät. Exportiere sie vor dem Abmelden. Nach der Cloud-Anmeldung kannst du die JSON-Datei wieder importieren."
          ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
        } else {
          Button("Jetzt synchronisieren") { Task { await store.sync() } }.disabled(store.conflict)
          Button("Cloud-Version neu laden") {
            if store.hasUnsavedChanges {
              discard = true
            } else {
              discard = false
              Task { await store.reloadDiscardingLocal() }
            }
          }
        }
      }
      UFGroup("Sicherung") {
        UFAction("JSON exportieren", "square.and.arrow.up") {
          document = WorkspaceDocument(workspace: store.workspace)
          exporting = true
        }
        UFAction("JSON importieren", "square.and.arrow.down") { importing = true }
      }
      if store.conflict {
        UFGroup("Konflikt lösen") {
          Text(
            "Exportiere zuerst deine lokale Kopie. Lade anschließend die Cloud-Version. Der Import ersetzt den Workspace und wird nach deiner Bestätigung synchronisiert."
          ).foregroundStyle(.orange)
        }
      }
    }.ufTitle("Deine Daten")
      .fileExporter(
        isPresented: $exporting, document: document, contentType: .json,
        defaultFilename: "UniFlow-Backup-" + Dates.today
      ) { result in if case .failure(let e) = result { store.error = e.localizedDescription } }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
        do {
          let url = try result.get()
          let access = url.startAccessingSecurityScopedResource()
          defer { if access { url.stopAccessingSecurityScopedResource() } }
          let data = try Data(contentsOf: url)
          _ = try JSONDecoder().decode(Workspace.self, from: data)
          pending = data
        } catch { store.error = error.localizedDescription }
      }
      .ufConfirmation(
        "Workspace durch die importierte Datei ersetzen?",
        isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
        titleVisibility: .visible
      ) {
        Button("Importieren", role: .destructive) {
          if let pending {
            do { try store.importData(pending) } catch { store.error = error.localizedDescription }
          }
          pending = nil
        }
      } message: {
        if let pending, let w = try? JSONDecoder().decode(Workspace.self, from: pending) {
          Text(
            "\(w.records("modules").count) Module, \(w.records("offerings").count) Veranstaltungsserien. Vorhandene lokale Daten werden ersetzt."
          )
        }
      }
      .ufConfirmation(
        "Lokale Änderungen verwerfen und Cloud-Version laden?", isPresented: $discard,
        titleVisibility: .visible
      ) {
        Button("Cloud-Version laden", role: .destructive) {
          discard = false
          Task { await store.reloadDiscardingLocal() }
        }
      } message: {
        Text("Exportiere zuvor eine Sicherung, wenn du deine lokalen Änderungen behalten möchtest.")
      }
  }
}
