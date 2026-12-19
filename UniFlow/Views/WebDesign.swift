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
    .custom("AeonikPro-Medium", size: size, relativeTo: .body).weight(weight)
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
    List { content.listRowBackground(UFTheme.surface).listRowSeparator(.hidden) }
      .listStyle(.plain).listSectionSpacing(.custom(18))
      .scrollContentBackground(.hidden).background(UFTheme.page)
      .font(UFTheme.font(13)).foregroundStyle(UFTheme.text)
      .environment(\.defaultMinListRowHeight, UFTheme.fieldHeight).textCase(nil)
  }
}
struct UFForm<Content: View>: View {
  let content: Content
  init(@ViewBuilder content: () -> Content) { self.content = content() }
  var body: some View {
    Form { content.listRowBackground(UFTheme.surface).listRowSeparator(.hidden) }
      .scrollContentBackground(.hidden).background(UFTheme.page)
      .font(UFTheme.font(13)).foregroundStyle(UFTheme.text)
      .environment(\.defaultMinListRowHeight, UFTheme.fieldHeight).textCase(nil)
  }
}
extension View {
  func ufTitle(_ title: String) -> some View {
    self.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
      .toolbar(.visible, for: .navigationBar).toolbarBackground(UFTheme.page, for: .navigationBar)
      .foregroundStyle(UFTheme.text)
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
      Image(systemName: icon).font(.system(size: 17))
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
        Image(systemName: "gearshape").font(.system(size: 18)).frame(width: 36, height: 36)
          .background(UFTheme.surface, in: Circle())
      }.buttonStyle(.plain).accessibilityLabel("Einstellungen")
    }.foregroundStyle(UFTheme.text).frame(minHeight: 44).padding(.bottom, 20)
  }
}
/// Lucide-style 24×24 outlines, rather than filled platform tab symbols.
struct UFNavIcon: Shape {
  let index: Int
  func path(in rect: CGRect) -> Path {
    var p = Path()
    func line(_ points: [(CGFloat, CGFloat)], close: Bool = false) {
      guard let first = points.first else { return }
      p.move(to: CGPoint(x: first.0, y: first.1))
      for v in points.dropFirst() { p.addLine(to: CGPoint(x: v.0, y: v.1)) }
      if close { p.closeSubpath() }
    }
    switch index {
    case 0:
      line(
        [(3, 10), (12, 3), (21, 10), (21, 21), (15, 21), (15, 13), (9, 13), (9, 21), (3, 21)],
        close: true)
    case 1:
      line([(12, 3), (3, 8), (12, 13), (21, 8)], close: true)
      line([(3, 12), (12, 17), (21, 12)])
      line([(3, 16), (12, 21), (21, 16)])
    case 2:
      p.addRoundedRect(
        in: CGRect(x: 3, y: 5, width: 18, height: 16), cornerSize: CGSize(width: 2, height: 2))
      line([(16, 3), (16, 7)])
      line([(8, 3), (8, 7)])
      line([(3, 11), (21, 11)])
    default:
      p.addEllipse(in: CGRect(x: 5, y: 3, width: 8, height: 8))
      p.addArc(
        center: CGPoint(x: 9, y: 19), radius: 6, startAngle: .degrees(180), endAngle: .degrees(0),
        clockwise: false)
      line([(3, 19), (3, 21)])
      line([(15, 19), (15, 21)])
      p.addArc(
        center: CGPoint(x: 16, y: 7), radius: 4, startAngle: .degrees(-80), endAngle: .degrees(80),
        clockwise: false)
      p.addArc(
        center: CGPoint(x: 16, y: 19), radius: 6, startAngle: .degrees(-65), endAngle: .degrees(0),
        clockwise: false)
      line([(22, 19), (22, 21)])
    }
    return p.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
  }
}
struct UFBottomNavigation: View {
  @Binding var selection: Int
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
                Circle().fill(UFTheme.hover.opacity(0.7)).overlay(
                  Circle().strokeBorder(UFTheme.controlLine, lineWidth: 1)
                ).frame(width: 42, height: 42).matchedGeometryEffect(id: "indicator", in: highlight)
              }
              UFNavIcon(index: i).stroke(
                style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
              ).frame(width: 21, height: 21)
            }.frame(height: 34)
            Text(titles[i]).font(UFTheme.font(9))
          }.frame(maxWidth: .infinity).frame(height: 58).contentShape(Rectangle()).foregroundStyle(
            selection == i ? UFTheme.text : UFTheme.muted)
        }.buttonStyle(.plain).accessibilityLabel(titles[i]).accessibilityAddTraits(
          selection == i ? .isSelected : [])
      }
    }.padding(.horizontal, 8).background(UFTheme.page)
      .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.42), value: selection)
  }
}
