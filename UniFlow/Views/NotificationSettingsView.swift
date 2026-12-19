import SwiftUI

struct NotificationSettingsView: View {
  @EnvironmentObject var store: AppStore
  @AppStorage("nativeNotifications") private var enabled = false
  @UFState private var busy = false
  var body: some View {
    UFForm {
      Toggle(
        "Nach Veranstaltungen erinnern",
        isOn: Binding(
          get: { enabled && store.workspace["notificationPreferences"].bool("lessonFeedback") },
          set: { value in
            busy = true
            Task {
              do {
                try await NotificationService.enable(value, workspace: store.workspace)
                store.edit { $0["notificationPreferences"]["lessonFeedback"] = .bool(value) }
                await NotificationService.schedule(store.workspace)
              } catch { store.error = error.localizedDescription }
              busy = false
            }
          })
      ).disabled(busy)
      Text(
        "Lokale iOS-Erinnerungen werden für die nächsten 14 Tage geplant und beim Öffnen sowie bei Änderungen aktualisiert. Eine bekannte Endzeit ist erforderlich."
      ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
      Toggle(
        "E-Mail-Mitteilungen",
        isOn: Binding(
          get: { store.workspace["notificationPreferences"].bool("mail") },
          set: { value in store.edit { $0["notificationPreferences"]["mail"] = .bool(value) } }))
      Text("E-Mail-Zustellung verwendet die vorhandene Server-Konfiguration deiner Webapp.").font(
        .footnote
      ).foregroundStyle(UFTheme.muted)
    }.ufTitle("Mitteilungen")
  }
}
