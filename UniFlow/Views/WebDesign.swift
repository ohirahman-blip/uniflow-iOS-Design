import SwiftUI
import UIKit

/// Values traced to calm-interface.css, ui-controls.css, module-directory.css,
/// december-ui.css and the later interaction-refinements.css overrides.
enum UFTheme {
  static func adaptive(_ dark: String, _ light: String) -> Color {
    Color(
      uiColor: UIColor { traits in
        UIColor(hexRGBA: traits.userInterfaceStyle == .dark ? dark : light)
      })
  }
  static let page = adaptive("#0c0c0c", "#ffffff")
  static let surface = adaptive("#161616", "#f2f2f2")
  static let strong = adaptive("#1b1b1b", "#eaeaea")
  static let control = adaptive("#222222", "#e7e7e7")
  static let hover = adaptive("#2c2c2c", "#dfdfdf")
  static let text = adaptive("#f2f2f2", "#353535")
  static let muted = adaptive("#a5a5a5", "#595959")
  static let line = adaptive("#ffffff0d", "#2021260d")
  static let controlLine = adaptive("#ffffff16", "#2021261a")
  static let selected = adaptive("#595959", "#cccccc")
  static let primary = adaptive("#353535", "#cccccc")
  static let primaryText = adaptive("#f2f2f2", "#353535")
  static let radiusXL: CGFloat = 28
  static let radiusLG: CGFloat = 22
  static let radiusMD: CGFloat = 16
  static let radiusSM: CGFloat = 14
  static let fieldRadius: CGFloat = 12
  static let fieldHeight: CGFloat = 42
  static let cardHeight: CGFloat = 92
  static let pageTop: CGFloat = 26
  static let ease = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.36)
  static func font(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
    .custom("AeonikPro-Medium", size: size, relativeTo: .body)
  }
  static func configureUIKit() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithOpaqueBackground()
    appearance.backgroundColor = UIColor { traits in
      UIColor(hexRGBA: traits.userInterfaceStyle == .dark ? "#0c0c0c" : "#ffffff")
    }
    appearance.shadowColor = .clear
    appearance.titleTextAttributes = [
      .font: UIFont(name: "AeonikPro-Medium", size: 18) ?? UIFont.systemFont(ofSize: 18),
      .foregroundColor: UIColor.label,
    ]
    UINavigationBar.appearance().standardAppearance = appearance
    UINavigationBar.appearance().scrollEdgeAppearance = appearance
  }
}
extension UIColor {
  fileprivate convenience init(hexRGBA: String) {
    var s = hexRGBA.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    if s.count == 3 || s.count == 4 {
      s = s.map { String(repeating: String($0), count: 2) }.joined()
    }
    let n = UInt64(s, radix: 16) ?? 0
    let hasAlpha = s.count == 8
    let rgb = hasAlpha ? n >> 8 : n
    self.init(
      red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: hasAlpha ? CGFloat(n & 255) / 255 : 1)
  }
}
struct UFButtonStyle: ButtonStyle {
  var primary = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(UFTheme.font(primary ? 13 : 12, primary ? .semibold : .medium))
      .foregroundStyle(primary ? UFTheme.primaryText : UFTheme.text)
      .padding(.horizontal, primary ? 16 : 13)
      .frame(minHeight: primary ? 48 : 36)
      .background(
        primary ? UFTheme.primary : UFTheme.strong, in: RoundedRectangle(cornerRadius: 14)
      )
      .opacity(configuration.isPressed ? 0.8 : 1)
  }
}
struct UFList<Content: View>: View {
  let content: Content
  init(@ViewBuilder content: () -> Content) { self.content = content() }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) { content }
        .frame(maxWidth: 720, alignment: .leading).padding(16).frame(maxWidth: .infinity)
    }.scrollDismissesKeyboard(.interactively).background(UFTheme.page)
      .font(UFTheme.font(13)).foregroundStyle(UFTheme.text).buttonStyle(.plain)
      .toggleStyle(UFSwitch()).textFieldStyle(UFFieldStyle())
  }
}
typealias UFForm<Content: View> = UFList<Content>
extension View {
  func ufTitle<Trailing: View>(
    _ title: String, back: Bool = true, @ViewBuilder trailing: () -> Trailing = { EmptyView() }
  ) -> some View {
    modifier(UFTitle(title: title, back: back, trailing: trailing()))
  }
  func ufCard(radius: CGFloat = 20, padding: CGFloat = 18) -> some View {
    self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
      .background(UFTheme.surface, in: RoundedRectangle(cornerRadius: radius))
  }
}
struct UFSectionHeading<Trailing: View>: View {
  let title: String
  let icon: String
  var trailing: Trailing
  init(_ title: String, icon: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
    self.title = title
    self.icon = icon
    self.trailing = trailing()
  }
  var body: some View {
    HStack(spacing: 8) {
      UFIcon(icon, 17)
      Text(title).font(UFTheme.font(16, .semibold))
      Spacer()
      trailing
    }
    .foregroundStyle(UFTheme.text).padding(.bottom, 14)
  }
}
struct UFPageHeading: View {
  let title: String
  var body: some View {
    HStack(spacing: 14) {
      Text(title).font(UFTheme.font(20)).tracking(-0.6).frame(
        maxWidth: .infinity, alignment: .leading)
      NavigationLink {
        SettingsView()
      } label: {
        UFIcon("gearshape", 18).frame(width: 36, height: 36)
          .background(UFTheme.surface, in: Circle())
      }.buttonStyle(.plain).accessibilityLabel("Einstellungen")
    }.foregroundStyle(UFTheme.text).frame(minHeight: 44).padding(.bottom, 20)
  }
}
struct UFBottomNavigation: View {
  @Binding var selection: Int
  @Environment(\.accessibilityReduceMotion) var reduce
  @Namespace private var highlight
  private let titles = ["Dashboard", "Lernen", "Plan", "Freunde"]
  var body: some View {
    HStack(spacing: 0) {
      ForEach(0..<4) { i in
        Button {
          selection = i
        } label: {
          VStack(spacing: 4) {
            ZStack {
              if selection == i {
                Circle().fill(UFTheme.adaptive("#ffffff16", "#20212610")).overlay(
                  Circle().strokeBorder(UFTheme.adaptive("#ffffff12", "#20212609"), lineWidth: 1)
                ).frame(width: 42, height: 42).matchedGeometryEffect(id: "indicator", in: highlight)
              }
              UFIcon(["House", "Layers2", "CalendarDays", "Users"][i], 21)
            }.frame(height: 34)
            Text(titles[i]).font(UFTheme.font(9))
          }.frame(maxWidth: .infinity).frame(height: 58).contentShape(Rectangle()).foregroundStyle(
            selection == i ? UFTheme.text : UFTheme.muted)
        }.buttonStyle(.plain).accessibilityLabel(titles[i]).accessibilityAddTraits(
          selection == i ? .isSelected : [])
      }
    }.padding(.horizontal, 8).background(UFTheme.page)
      .animation(reduce ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.42), value: selection)
  }
}

// Keep the SwiftUI property wrapper available with both old and macro-based SDKs.
typealias UFState<Value> = SwiftUI.State<Value>

struct UFBrand: View {
  let premium: Bool
  var size: CGFloat = 26
  @Environment(\.accessibilityReduceMotion) var reduce
  @UFState private var stage = 0
  var body: some View {
    HStack(spacing: 0) {
      Text("uniflow").tracking(-size * 0.055)
      if premium {
        ZStack {
          RoundedRectangle(cornerRadius: 1).frame(width: size * 0.68, height: size * 0.187)
          RoundedRectangle(cornerRadius: 1).frame(width: size * 0.187, height: size * 0.68)
        }.foregroundStyle(
          LinearGradient(
            colors: [Color(hex: "#f94f72"), Color(hex: "#ff871a")], startPoint: .leading,
            endPoint: .trailing)
        )
        .frame(width: size * 0.85, height: size * 0.85).padding(.leading, size * 0.11)
        .rotationEffect(.degrees(stage == 0 ? -240 : stage == 1 ? 18 : 0))
        .scaleEffect(stage == 0 ? 0.78 : stage == 1 ? 1.12 : 1).opacity(stage == 0 ? 0.72 : 1)
        .task {
          if reduce {
            stage = 2
            return
          }
          withAnimation(.timingCurve(0.2, 0.85, 0.25, 1, duration: 0.4284)) { stage = 1 }
          try? await Task.sleep(for: .milliseconds(428))
          withAnimation(.timingCurve(0.2, 0.85, 0.25, 1, duration: 0.2016)) { stage = 2 }
        }
      } else {
        Text(".")
      }
    }.font(UFTheme.font(size)).accessibilityElement(children: .ignore).accessibilityLabel(
      premium ? "uniflow Plus" : "uniflow")
  }
}

struct UFTitle<Trailing: View>: ViewModifier {
  @Environment(\.dismiss) var dismiss
  let title: String, back: Bool, trailing: Trailing
  func body(content: Content) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        if back {
          Button {
            dismiss()
          } label: {
            UFIcon("ArrowLeft", 20).frame(width: 36, height: 36).background(
              UFTheme.strong, in: Circle())
          }
          .buttonStyle(.plain).accessibilityLabel("Zurück")
        }
        Text(title).font(UFTheme.font(18)).lineLimit(2)
        Spacer(minLength: 0)
        trailing
      }.padding(.horizontal, 16).padding(.vertical, 10).background(UFTheme.page)
      content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).foregroundStyle(UFTheme.text)
  }
}
struct UFNotice: ViewModifier {
  @EnvironmentObject var store: AppStore
  func body(content: Content) -> some View {
    content.overlay(alignment: .top) {
      if let error = store.error {
        HStack(spacing: 10) {
          ScrollView {
            Text(error).font(UFTheme.font(13)).frame(maxWidth: .infinity, alignment: .leading)
          }.frame(maxHeight: 95).fixedSize(horizontal: false, vertical: true)
          Button {
            store.error = nil
          } label: {
            UFIcon("X", 16).padding(10)
          }.accessibilityLabel("Schließen")
        }.padding(12).background(UFTheme.strong, in: RoundedRectangle(cornerRadius: 16)).shadow(
          color: .black.opacity(0.2), radius: 12, y: 4
        ).padding(.horizontal, 14).padding(.top, 6).transition(
          .move(edge: .top).combined(with: .opacity))
      }
    }.animation(.easeOut(duration: 0.22), value: store.error)
  }
}

