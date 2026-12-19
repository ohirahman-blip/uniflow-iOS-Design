import SwiftUI

@main struct UniFlowApp: App {
  @StateObject private var store = AppStore()
  @Environment(\.scenePhase) private var scenePhase
  init() { UFTheme.configureUIKit() }
  var body: some Scene {
    WindowGroup {
      RootView().font(UFTheme.font(13)).foregroundStyle(UFTheme.text).background(
        UFTheme.page.ignoresSafeArea()
      ).disabled(store.busy).tint(.uniFlow).environment(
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
      .modifier(UFNotice()).environmentObject(store)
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
          UFSkeleton().padding(20)
          Text("Deine Daten werden geladen.")
          Button("Erneut versuchen") { Task { await store.loadAccount() } }
          Button("Abmelden") { Task { await store.logout() } }
        }.padding()
      } else if store.workspace.activeDegreeID.isEmpty {
        OnboardingView()
      } else {
        MainTabView().modifier(UFRewards())
      }
    }
  }
}
struct MainTabView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.accessibilityReduceMotion) var reduce
  @UFState private var selection = 1
  @UFState private var directoryRequest = 0
  @UFState private var drag: CGFloat = 0
  @UFState private var entrance: CGFloat = 0
  @UFState private var showAdmin = false
  @UFState private var showProfile = false
  var key: String { "uniflow-last-page:" + (store.localMode ? "local" : store.client.userID) }
  var tab: Binding<Int> { Binding(get: { selection }, set: { go($0) }) }
  func go(_ next: Int, swipe: CGFloat = 0) {
    if next == 1 { directoryRequest += 1 }
    guard next != selection else { return }
    selection = next
    UserDefaults.standard.set(next, forKey: key)
    if swipe != 0 && !reduce {
      entrance = swipe
      Task { @MainActor in
        await Task.yield()
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)) { entrance = 0 }
      }
    } else {
      entrance = 0
    }
  }
  func swipe(_ width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 14).onChanged { v in
      let x = v.translation.width
      guard v.startLocation.x > 28, abs(x) > abs(v.translation.height) * 1.3, !reduce else {
        return
      }
      drag = x * ((x < 0 ? selection < 3 : selection > 0) ? 0.65 : 0.18)
    }.onEnded { v in
      let x = v.translation.width
      guard v.startLocation.x > 28, abs(x) > abs(v.translation.height) * 1.3,
        abs(x) >= min(80, width * 0.18), (0...3).contains(selection + (x < 0 ? 1 : -1))
      else {
        withAnimation(reduce ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.22)) { drag = 0 }
        return
      }
      drag = 0
      go(selection + (x < 0 ? 1 : -1), swipe: x < 0 ? 0.2 : -0.2)
    }
  }
  @ViewBuilder var screen: some View {
    switch selection {
    case 0: DashboardView()
    case 1: LearningView().id(directoryRequest)
    case 2: CalendarView()
    default: FriendsView()
    }
  }
  var body: some View {
    GeometryReader { geo in
      let mobile = geo.size.width <= 720
      HStack(spacing: 0) {
        if !mobile {
          VStack(alignment: .leading, spacing: 10) {
            UFBrand(premium: store.premium).id(selection).padding(.bottom, 20)
            ForEach(0..<4) { n in
              Button {
                go(n)
              } label: {
                HStack(spacing: 12) {
                  UFIcon(["House", "Layers2", "CalendarDays", "Users"][n], 20)
                  Text(["Dashboard", "Lernen", "Stundenplan", "Freunde"][n])
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                  .background(
                    n == selection ? UFTheme.control : .clear,
                    in: RoundedRectangle(cornerRadius: 14))
              }
            }
            if store.admin { UFAction("Admin", "Settings2") { showAdmin = true }.padding(12) }
            Spacer()
            Button {
              showProfile = true
            } label: {
              HStack(spacing: 10) {
                UFIcon("Settings", 21)
                VStack(alignment: .leading, spacing: 4) {
                  Text(store.workspace["profile"].string).lineLimit(1)
                  Text(store.workspace.degree?.name ?? "Dein Studium").font(UFTheme.font(11))
                    .lineLimit(1).foregroundStyle(UFTheme.muted)
                }
              }.padding(12)
            }.accessibilityLabel("Einstellungen").padding(.bottom, 12)
          }.buttonStyle(.plain).padding(.horizontal, 12).padding(.top, 22).frame(
            width: geo.size.width > 900 ? 225 : 185)
        }
        VStack(spacing: 0) {
          NavigationStack {
            screen.simultaneousGesture(
              swipe(geo.size.width), including: selection == 2 ? .subviews : .all
            )
            .navigationDestination(isPresented: $showProfile) { SettingsView() }
            .navigationDestination(isPresented: $showAdmin) { AdminView() }
          }.id(selection == 1 ? "learn-\(directoryRequest)" : "\(selection)")
            .offset(x: drag + geo.size.width * entrance).opacity(1 - Double(abs(entrance)) * 1.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
          if mobile {
            UFBottomNavigation(selection: tab).simultaneousGesture(swipe(geo.size.width))
          }
        }
      }
    }
    .onAppear {
      if let n = UserDefaults.standard.object(forKey: key) as? Int, (0...3).contains(n) {
        selection = n
      }
    }
    .background(UFTheme.page.ignoresSafeArea())

    .safeAreaInset(edge: .top, spacing: 0) {
      if store.conflict {
        HStack {
          UFIcon("CloudAlert")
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
