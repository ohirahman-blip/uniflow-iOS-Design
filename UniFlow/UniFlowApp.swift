import SwiftUI

@main struct UniFlowApp: App {
  @StateObject private var store = AppStore()
  @Environment(\.scenePhase) private var scenePhase
  init() { UFTheme.configureUIKit() }
  var body: some Scene {
    WindowGroup {
      RootView().font(UFTheme.font(13)).foregroundStyle(UFTheme.text).background(
        UFTheme.page.ignoresSafeArea()
      ).disabled(store.busy).environmentObject(store).tint(.uniFlow).environment(
        \.locale, Locale(identifier: "de_DE")
      )
      .preferredColorScheme(
        store.ready ? (store.workspace["theme"].string == "light" ? .light : .dark) : nil
      )
      .task { await store.start() }
      .onChange(of: scenePhase) { _, value in
        if value == .active { Task { await store.foreground() } }
        if value == .background { Task { await store.sync() } }
      }
      .alert(
        "UniFlow",
        isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
      ) {
        Button("OK") { store.error = nil }
      } message: {
        Text(store.error ?? "")
      }
    }
  }
}
struct RootView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    Group {
      if !store.signedIn && !store.localMode {
        LoginView()
      } else if !store.ready {
        VStack(spacing: 20) {
          ProgressView()
          Text("Deine Daten werden geladen.")
          Button("Erneut versuchen") { Task { await store.loadAccount() } }
          Button("Abmelden") { Task { await store.logout() } }
        }.padding()
      } else if store.workspace.activeDegreeID.isEmpty {
        OnboardingView()
      } else {
        MainTabView()
      }
    }
  }
}
struct MainTabView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var selection = 0
  var body: some View {
    TabView(selection: $selection) {
      NavigationStack { DashboardView() }.tag(0)
      NavigationStack { LearningView() }.tag(1)
      NavigationStack { CalendarView() }.tag(2)
      NavigationStack { FriendsView() }.tag(3)
    }
    .toolbar(.hidden, for: .tabBar)
    .safeAreaInset(edge: .bottom, spacing: 0) { UFBottomNavigation(selection: $selection) }
    .background(UFTheme.page.ignoresSafeArea())
    .safeAreaInset(edge: .top, spacing: 0) {
      if store.conflict {
        HStack {
          Image(systemName: "exclamationmark.icloud")
          Text("Änderungen auf einem anderen Gerät").font(UFTheme.font(11))
          Spacer()
          Button("Prüfen") {
            store.error =
              "Bitte die lokale Kopie unter Einstellungen → Deine Daten sichern und den Konflikt prüfen."
          }
        }.padding(10).background(.orange.opacity(0.15))
      }
    }
  }
}
