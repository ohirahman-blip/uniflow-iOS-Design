import SwiftUI

struct LoginView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var email = ""
  @UFState private var code = ""
  @UFState private var sent = false
  @UFState private var busy = false
  @UFState private var config = false
  @UFState private var cooldown = Date.distantPast
  var body: some View {
    NavigationStack {
      UFForm {
        UFGroup {
          VStack(alignment: .leading, spacing: 10) {
            Text("UniFlow.").font(.system(size: 46, weight: .bold, design: .rounded))
            Text("Dein Studium. Dein Rhythmus.").foregroundStyle(UFTheme.muted)
          }.padding(.vertical, 28).listRowBackground(Color.clear)
        }
        UFGroup("Anmelden") {
          TextField("E-Mail", text: $email).textContentType(.emailAddress).keyboardType(
            .emailAddress
          ).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(sent)
          if sent {
            TextField("E-Mail-Code", text: $code).textContentType(.oneTimeCode).keyboardType(
              .numberPad)
            Button("Anmelden") { run { try await store.login(email: email, code: code) } }.disabled(
              code.count < 6 || busy)
            Button("Andere E-Mail verwenden") {
              sent = false
              code = ""
            }
          }
          TimelineView(.periodic(from: .now, by: 1)) { context in
            Button(
              context.date < cooldown
                ? "Code erneut senden in \(max(0, Int(cooldown.timeIntervalSince(context.date)))) s"
                : sent ? "Code erneut senden" : "Code senden"
            ) {
              run {
                try await store.client.sendCode(email)
                sent = true
                cooldown = Date().addingTimeInterval(60)
              }
            }.disabled(
              !email.contains("@") || busy || !store.client.configured || context.date < cooldown)
          }
          if busy { ProgressView() }
        }
        UFGroup {
          Button(
            store.client.configured ? "Supabase-Verbindung bearbeiten" : "Supabase einrichten",
            systemImage: "externaldrive.connected.to.line.below"
          ) { config = true }
          Button("Erst einmal lokal starten", systemImage: "iphone") { store.useLocally() }
        } footer: {
          Text(
            "Die lokale Variante speichert auf diesem Gerät. Deine Webapp-Daten erscheinen nach der Anmeldung mit derselben E-Mail und demselben Supabase-Projekt."
          )
        }
      }.ufSheet(isPresented: $config) { NavigationStack { ConnectionSettingsView() } }
    }
  }
  func run(_ action: @escaping @MainActor () async throws -> Void) {
    busy = true
    Task {
      do { try await action() } catch { store.error = error.localizedDescription }
      busy = false
    }
  }
}
struct ConnectionSettingsView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  @UFState private var url = ""
  @UFState private var key = ""
  var body: some View {
    UFForm {
      UFGroup("Dein vorhandenes Supabase-Projekt") {
        TextField("https://…supabase.co", text: $url).textInputAutocapitalization(.never)
          .autocorrectionDisabled().keyboardType(.URL)
        TextField("Publishable-Key / anon-Key", text: $key, axis: .vertical)
          .textInputAutocapitalization(.never).autocorrectionDisabled()
      }
      UFGroup {
        Text(
          "Verwende die Werte aus VITE_SUPABASE_URL und VITE_SUPABASE_PUBLISHABLE_KEY deiner Webapp. Der öffentliche Client-Key ist dafür vorgesehen. Ein Service-Role-Key gehört niemals in eine App."
        ).font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
      }
      Button("Verbindung speichern") {
        Task {
          do {
            try store.client.configure(url: url, key: key)
            dismiss()
            await store.start()
          } catch { store.error = error.localizedDescription }
        }
      }.disabled(store.signedIn)
    }.ufTitle("Supabase").toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } }
    }.onAppear {
      url = store.client.baseURL
      key = store.client.key
    }
  }
}
