import PhotosUI
import SwiftUI

struct AISettingsView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    UFForm {
      UFGroup {
        LabeledContent("UniFlow+", value: store.premium ? "Aktiv" : "Nicht aktiv")
        Toggle(
          "KI-Empfehlungen erlauben",
          isOn: Binding(get: { store.aiConsent }, set: { store.aiConsent = $0 }))
        Text(
          "Für eine Empfehlung werden ausgewählte Studienfakten an deine vorhandene Supabase-Funktion geschickt. Noten, E-Mail und der vollständige Workspace bleiben außen vor. Die Empfehlung wird über deinen bestehenden KI-Anbieter erzeugt."
        ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
      }
      UFGroup {
        Text(
          "Die lokale Empfehlung und der automatische Lernplan funktionieren ohne KI. KI-Funktionen erfordern die eingerichteten Edge Functions und den serverseitigen Premium-Status."
        ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
      }
      Button("Kontostatus aktualisieren") { Task { await store.refreshPrivileges() } }
    }.ufTitle("KI-Modus")
  }
}
struct AdviceCardView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var advice: JSONValue = .null
  @UFState private var busy = false
  @UFState private var lastAttempt: Date = .distantPast
  var body: some View {
    let local = AIService.localAdvice(store.workspace)
    VStack(alignment: .leading, spacing: 10) {
      Label(
        advice == .null || !store.aiConsent ? local.0 : advice.string("title"),
        systemImage: advice == .null ? "lightbulb" : "sparkles"
      ).font(UFTheme.font(15, .semibold))
      Text(advice == .null || !store.aiConsent ? local.1 : advice.string("message")).font(
        .subheadline
      ).foregroundStyle(UFTheme.muted)
      if store.premium && store.aiConsent {
        Button(busy ? "Wird geladen …" : "KI-Empfehlung aktualisieren") { Task { await refresh() } }
          .disabled(busy).font(UFTheme.font(11))
      }
    }.padding(.vertical, 8).task { if store.premium && store.aiConsent { await readCache() } }
  }
  func readCache() async {
    do {
      let rows = try await store.client.select(
        "uniflow_ai_advice_cache",
        query: [
          URLQueryItem(name: "user_id", value: "eq." + store.client.userID),
          URLQueryItem(name: "select", value: "recommendation,generated_at,next_attempt_at"),
        ])
      if let row = rows.first {
        advice = row["recommendation"]
        if let date = ISO8601DateFormatter().date(from: row.s("generated_at")) {
          lastAttempt = date
        }
      }
    } catch { /* Local advice remains visible. */  }
  }
  func refresh() async {
    guard Date().timeIntervalSince(lastAttempt) >= 1800 else {
      await readCache()
      return
    }
    busy = true
    lastAttempt = Date()
    do {
      let result = try await store.client.function(
        "uniflow-ai-advice", ["context": AIService.context(store.workspace)])
      if !result["recommendation"].string("title").isEmpty {
        advice = result["recommendation"]
      } else if !result["value"].string("title").isEmpty {
        advice = result["value"]
      } else {
        await readCache()
      }
    } catch { store.error = "KI-Empfehlung: " + error.localizedDescription }
    busy = false
  }
}
struct QuickScheduleView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let moduleID: String
  @UFState private var text = ""
  @UFState private var image = ""
  @UFState private var photo: PhotosPickerItem?
  @UFState private var preview: JSONValue = .null
  @UFState private var busy = false
  @UFState private var consent = false
  var body: some View {
    UFForm {
      UFGroup("Termine beschreiben") {
        TextEditor(text: $text).frame(minHeight: 130).accessibilityLabel("Termine und Ausnahmen")
        Text(
          "Zum Beispiel: Vorlesung montags 10–12 Uhr in MA 041, Übung mittwochs 14–16 Uhr. Am 23. Dezember fällt die Vorlesung aus."
        ).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        PhotosPicker(selection: $photo, matching: .images) {
          HStack {
            UFIcon("Image", 17)
            Text(image.isEmpty ? "Stundenplan-Bild auswählen" : "Bild ausgewählt · ändern")
          }
        }
        if !image.isEmpty {
          Button("Bild entfernen", role: .destructive) {
            image = ""
            preview = .null
          }
        }
        Toggle("Text und Bild zur Erkennung an meine KI senden", isOn: $consent)
      }
      UFGroup {
        Button(busy ? "Termine werden erkannt …" : "Vorschau erstellen") {
          Task { await recognize() }
        }.disabled(
          busy || !consent || !store.premium
            || text.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 && image.isEmpty)
        if !store.premium {
          Text("Für diese Funktion ist der vorhandene UniFlow+-Status erforderlich.").font(
            .footnote
          ).foregroundStyle(UFTheme.muted)
        }
      }
      if preview != .null { previewSection }
    }.ufTitle("Schnelleingabe").navigationBarTitleDisplayMode(.inline)
      .onChange(of: text) { _, _ in preview = .null }
      .onChange(of: photo) { _, item in
        Task {
          if let bytes = try? await item?.loadTransferable(type: Data.self),
            let ui = UIImage(data: bytes),
            let data = ui.preparingThumbnail(of: CGSize(width: 2000, height: 2000))?.jpegData(
              compressionQuality: 0.8), data.count < 4_500_000
          {
            image = "data:image/jpeg;base64," + data.base64EncodedString()
            preview = .null
          } else {
            store.error = "Das Bild konnte nicht geladen werden oder ist zu groß."
          }
        }
      }
  }
  var previewSection: some View {
    UFGroup("Vorschau · noch nicht gespeichert") {
      ForEach(Array(preview["topics"].array.enumerated()), id: \.offset) { _, topic in
        VStack(alignment: .leading, spacing: 6) {
          Text(topic.string("label") + " · " + topic.string("category")).font(
            UFTheme.font(15, .semibold))
          ForEach(Array(topic["slots"].array.enumerated()), id: \.offset) { _, slot in
            Text(slotLabel(slot)).font(UFTheme.font(11))
          }
        }
      }
      ForEach(Array(preview["assessments"].array.enumerated()), id: \.offset) { _, a in
        Text(a.string("title") + " · " + a.string("date"))
      }
      ForEach(Array(preview["exceptions"].array.enumerated()), id: \.offset) { _, e in
        Text(
          e.string("topicLabel") + " · " + e.string("date") + " · "
            + (e.string("action") == "cancel" ? "Entfällt" : "Verschoben"))
      }
      ForEach(Array(preview["errors"].array.enumerated()), id: \.offset) { _, e in
        Text(e.string).foregroundStyle(.orange)
      }
      Button("Geprüfte Termine übernehmen") {
        do {
          let updated = try ScheduleImporter.apply(
            preview, moduleID: moduleID, workspace: store.workspace)
          store.edit { $0 = updated }
          dismiss()
        } catch { store.error = error.localizedDescription }
      }
    }
  }
  func slotLabel(_ slot: JSONValue) -> String {
    let days = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    let day = days[max(0, min(6, Int(slot.number("day"))))]
    return day + " · " + slot.string("from") + " · " + String(Int(slot.number("duration")))
      + " Min. · " + slot.string("room") + " · Gruppe " + slot.string("alternative", "A")
  }
  func recognize() async {
    busy = true
    preview = .null
    do {
      guard text.count <= 3500 else {
        throw AppError.message("Bitte den Text auf 3500 Zeichen kürzen.")
      }
      let result = try await store.client.function(
        "uniflow-ai-schedule",
        [
          "moduleName": .string(store.workspace.module(moduleID).name), "text": .string(text),
          "imageDataUrl": .string(image),
        ])
      _ = try ScheduleImporter.apply(
        result["preview"], moduleID: moduleID, workspace: store.workspace)
      preview = result["preview"]
    } catch { store.error = error.localizedDescription }
    busy = false
  }
}
