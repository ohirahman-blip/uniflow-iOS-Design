import SwiftUI

struct UFGroup<Content: View, Footer: View>: View {
  let title: String
  let content: Content
  let footer: Footer
  init(
    _ title: String = "", @ViewBuilder content: () -> Content,
    @ViewBuilder footer: () -> Footer = { EmptyView() }
  ) {
    self.title = title
    self.content = content()
    self.footer = footer()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if !title.isEmpty {
        Text(title).font(UFTheme.font(15)).fixedSize(horizontal: false, vertical: true)
      }
      content
      footer.font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
    }.ufCard(radius: 16, padding: 14)
  }
}
struct UFSwitch: ToggleStyle {
  @Environment(\.accessibilityReduceMotion) var reduce
  var check = false
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      HStack(spacing: 10) {
        if check {
          RoundedRectangle(cornerRadius: 5).fill(
            configuration.isOn ? UFTheme.text : UFTheme.control
          )
          .overlay { if configuration.isOn { UFIcon("Check", 14).foregroundStyle(UFTheme.page) } }
          .frame(width: 18, height: 18)
        }
        configuration.label.multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        if !check {
          Capsule().fill(configuration.isOn ? UFTheme.text : UFTheme.hover)
            .overlay(alignment: configuration.isOn ? .trailing : .leading) {
              Circle().fill(configuration.isOn ? UFTheme.page : UFTheme.muted).padding(3)
            }.frame(width: 42, height: 24).animation(
              reduce ? nil : .easeOut(duration: 0.18), value: configuration.isOn)
        }
      }.frame(minHeight: 36).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityRepresentation {
      Toggle(isOn: configuration.$isOn) { configuration.label }
    }
  }
}
struct UFFieldStyle: TextFieldStyle {
  func _body(configuration: TextField<Self._Label>) -> some View {
    configuration.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 42)
      .background(UFTheme.control, in: RoundedRectangle(cornerRadius: 12))
  }
}

struct UFPanel<Content: View>: View {
  @Environment(\.dismiss) var dismiss
  @Environment(\.accessibilityReduceMotion) var reduce
  @UFState private var offset: CGFloat = 0
  @UFState private var visible = false
  let compact: Bool
  let content: Content
  init(compact: Bool = false, @ViewBuilder content: () -> Content) {
    self.compact = compact
    self.content = content()
  }
  var body: some View {
    GeometryReader { geo in
      let wide = geo.size.width >= 800
      let height = min(geo.size.height * (compact ? 0.82 : 0.86), compact ? 700 : 820)
      ZStack(alignment: wide ? .center : .bottom) {
        Color.black.opacity(visible ? 0.55 : 0).ignoresSafeArea().onTapGesture { close() }
        VStack(spacing: 0) {
          HStack {
            Spacer()
            if !wide { Capsule().fill(UFTheme.muted.opacity(0.45)).frame(width: 36, height: 4) }
            Spacer()
          }.frame(height: wide ? 10 : 24).contentShape(Rectangle())
            .gesture(
              DragGesture(minimumDistance: 10).onChanged { v in
                if abs(v.translation.width) <= v.translation.height * 0.8 {
                  offset = min(height * 0.75, v.translation.height)
                }
              }.onEnded { v in
                if offset >= 80 || (offset >= 36 && v.velocity.height > 700) {
                  close()
                } else {
                  withAnimation(reduce ? nil : .easeOut(duration: 0.2)) { offset = 0 }
                }
              })
          content.frame(maxHeight: height - (wide ? 10 : 24))
        }.frame(maxWidth: compact ? 460 : 620, alignment: .top)
          .background(UFTheme.surface).clipShape(
            UnevenRoundedRectangle(
              topLeadingRadius: 28, bottomLeadingRadius: wide ? 28 : 0,
              bottomTrailingRadius: wide ? 28 : 0, topTrailingRadius: 28)
          )
          .background(alignment: .bottom) {
            if !wide { UFTheme.surface.frame(height: 1).ignoresSafeArea(edges: .bottom) }
          }
          .shadow(color: .black.opacity(0.31), radius: 36, y: -24)
          .offset(y: visible || reduce ? offset : height + 80).opacity(visible ? 1 : 0)
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: wide ? .center : .bottom)
    }.modifier(UFNotice()).presentationBackground(.clear).font(UFTheme.font(13)).foregroundStyle(
      UFTheme.text
    )
    .textFieldStyle(UFFieldStyle()).toggleStyle(UFSwitch()).onAppear {
      withAnimation(reduce ? nil : .easeOut(duration: compact ? 0.16 : 0.26)) { visible = true }
    }.accessibilityAction(.escape) { close() }
  }
  func close() {
    withAnimation(reduce ? nil : .easeIn(duration: 0.16), completionCriteria: .logicallyComplete) {
      visible = false
    } completion: {
      dismiss()
    }
  }
}
extension View {
  func ufSheet<Item: Identifiable, Body: View>(
    item: Binding<Item?>, onDismiss: (() -> Void)? = nil,
    @ViewBuilder content: @escaping (Item) -> Body
  ) -> some View {
    fullScreenCover(item: item, onDismiss: onDismiss) { value in UFPanel { content(value) } }
      .transaction(value: item.wrappedValue?.id) { $0.disablesAnimations = true }
  }
  func ufSheet<Body: View>(
    isPresented: Binding<Bool>, compact: Bool = false, onDismiss: (() -> Void)? = nil,
    @ViewBuilder content: @escaping () -> Body
  ) -> some View {
    fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
      UFPanel(compact: compact) { content() }
    }
    .transaction(value: isPresented.wrappedValue) { $0.disablesAnimations = true }
  }
}
struct UFPanelHeading: View {
  let title: String
  @Environment(\.dismiss) var dismiss
  var body: some View {
    HStack {
      Text(title).font(UFTheme.font(20)).lineLimit(2)
      Spacer()
      Button {
        dismiss()
      } label: {
        UFIcon("X", 19).frame(width: 36, height: 36).background(UFTheme.control, in: Circle())
      }
      .accessibilityLabel("Schließen")
    }.padding(.bottom, 14)
  }
}
struct UFTrigger: View {
  let title: String, label: String, icon: String
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).foregroundStyle(UFTheme.muted).font(UFTheme.font(11))
      HStack {
        if label.first == "#" { Circle().fill(Color(hex: label)).frame(width: 18, height: 18) }
        Text(label.isEmpty ? "Auswählen" : label).lineLimit(2)
        Spacer(minLength: 5)
        UFIcon(icon, 17)
      }.padding(.horizontal, 12).frame(minHeight: 42).background(
        UFTheme.control, in: RoundedRectangle(cornerRadius: 12))
    }.contentShape(Rectangle())
  }
}
struct UFChoice<T: Hashable>: View {
  let title: String
  @Binding var selection: T
  let options: [(T, String)]
  @UFState private var open = false
  @UFState private var query = ""
  @UFState private var custom = ""
  init(_ title: String, selection: Binding<T>, options: [(T, String)]) {
    self.title = title
    _selection = selection
    self.options = options
  }
  var body: some View {
    Button {
      query = ""
      custom = ""
      open = true
    } label: {
      UFTrigger(
        title: title,
        label: options.first { $0.0 == selection }?.1 ?? String(describing: selection),
        icon: "ChevronDown")
    }.buttonStyle(.plain).ufSheet(isPresented: $open, compact: true) {
      VStack(spacing: 8) {
        UFPanelHeading(title: title)
        if options.count > 9 { TextField("Suchen", text: $query) }
        ScrollView {
          LazyVStack(spacing: 8) {
            let shown = options.filter {
              query.isEmpty || $0.1.localizedCaseInsensitiveContains(query)
            }
            if shown.isEmpty { Text("Keine Ergebnisse").foregroundStyle(UFTheme.muted) }
            ForEach(shown, id: \.0) { option in
              Button {
                selection = option.0
                open = false
              } label: {
                HStack {
                  if option.1.first == "#" {
                    Circle().fill(Color(hex: option.1)).frame(width: 20, height: 20)
                  }
                  Text(option.1).multilineTextAlignment(.leading)
                  Spacer()
                  if option.0 == selection { UFIcon("Check", 17) }
                }.padding(.horizontal, 14).frame(minHeight: 48).background(
                  option.0 == selection ? UFTheme.hover : UFTheme.control,
                  in: RoundedRectangle(cornerRadius: 14))
              }.buttonStyle(.plain)
            }
            if options.contains(where: { $0.1 == "Vorlesung" }) {
              HStack {
                TextField("Eigene Art", text: $custom)
                Button("Übernehmen") {
                  if let value = String(
                    custom.trimmingCharacters(in: .whitespacesAndNewlines).prefix(45)) as? T
                  {
                    selection = value
                    open = false
                  }
                }.disabled(custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
              }
            }
          }
        }.scrollDismissesKeyboard(.interactively)
      }.padding(.horizontal, 20).padding(.bottom, 18)
    }
  }
}

extension View {
  func ufConfirmation<A: View, M: View>(
    _ title: String, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
    @ViewBuilder actions: @escaping () -> A,
    @ViewBuilder message: @escaping () -> M = { EmptyView() }
  ) -> some View {
    ufSheet(isPresented: isPresented, compact: true) {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          UFPanelHeading(title: title)
          message().foregroundStyle(UFTheme.muted)
          HStack {
            Button("Abbrechen") { isPresented.wrappedValue = false }.buttonStyle(UFButtonStyle())
            actions().buttonStyle(UFButtonStyle(primary: true))
          }
        }.padding(20)
      }
    }
  }
}
