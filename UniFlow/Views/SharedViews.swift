import SwiftUI
import UniformTypeIdentifiers

extension Color {
  init(hex: String) {
    var text = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    if text.count == 3 || text.count == 4 {
      text = text.map { String(repeating: String($0), count: 2) }.joined()
    }
    let value = UInt64(text, radix: 16) ?? 0xEC9A83
    let hasAlpha = text.count == 8
    let rgb = hasAlpha ? value >> 8 : value
    self.init(
      red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255, opacity: hasAlpha ? Double(value & 255) / 255 : 1)
  }
  static let uniFlow = UFTheme.text
}
struct EmptyState: View {
  let title: String
  var detail: String = ""
  var icon: String = "tray"
  var body: some View {
    ContentUnavailableView(title, systemImage: icon, description: Text(detail)).listRowBackground(
      Color.clear)
  }
}
struct ModuleBadge: View {
  var module: Record
  var body: some View {
    Text(module.s("shortName", String(module.name.prefix(3)))).font(.caption.bold()).lineLimit(1)
      .padding(10).background(Color(hex: module.s("color")), in: RoundedRectangle(cornerRadius: 10))
      .foregroundStyle(.black.opacity(0.8)).accessibilityLabel(module.name)
  }
}
struct ModuleRow: View {
  @EnvironmentObject var store: AppStore
  let module: Record
  var body: some View {
    HStack(spacing: 12) {
      ModuleBadge(module: module)
      VStack(alignment: .leading, spacing: 4) {
        Text(module.name).font(UFTheme.font(15, .semibold))
        Text("\(module.n("credits").formatted()) LP · \(statusLabel(module.s("status")))").font(
          .caption
        ).foregroundStyle(UFTheme.muted)
      }
      Spacer()
      Text(Int(LearningEngine.total(store.workspace, moduleID: module.id)).formatted()).font(
        .caption.monospacedDigit()
      ).foregroundStyle(UFTheme.muted)
    }.padding(.vertical, 5)
  }
}
func statusLabel(_ value: String) -> String {
  [
    "current": "Aktuell", "planned": "Geplant", "passed": "Bestanden", "recognized": "Anerkannt",
    "failed": "Nicht bestanden", "open": "Offen",
  ][value] ?? value
}
struct DateInput: View {
  let title: String
  @Binding var value: String
  var optional = false
  var body: some View {
    if optional {
      Toggle(
        title + " festlegen",
        isOn: Binding(get: { !value.isEmpty }, set: { value = $0 ? Dates.today : "" }))
    }
    if !optional || !value.isEmpty {
      DatePicker(
        title, selection: Binding(get: { Dates.date(value) }, set: { value = Dates.iso($0) }),
        displayedComponents: .date)
    }
  }
}
struct TimeInput: View {
  let title: String
  @Binding var value: String
  var optional = false
  var body: some View {
    HStack {
      Text(title)
      Spacer()
      TextField(optional ? "Optional" : "HH:mm", text: $value).multilineTextAlignment(.trailing)
        .keyboardType(.numbersAndPunctuation).monospacedDigit().frame(maxWidth: 140)
        .accessibilityLabel(title)
    }
  }
}
struct WorkspaceDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }
  var data: Data
  init(workspace: Workspace) {
    let e = JSONEncoder()
    e.outputFormatting = [.prettyPrinted, .sortedKeys]
    data = (try? e.encode(workspace)) ?? Data()
  }
  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}
struct StatCard: View {
  let value: String
  let label: String
  var color: Color = .uniFlow
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(value).font(.system(.title2, design: .rounded).bold()).foregroundStyle(color)
      Text(label).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
    }.frame(maxWidth: .infinity, alignment: .leading).padding(14).background(
      UFTheme.surface, in: RoundedRectangle(cornerRadius: 18))
  }
}
struct LessonProgressView: View {
  @EnvironmentObject var store: AppStore
  var key: String
  var body: some View {
    let p = LearningEngine.progress(store.workspace, key: key)
    HStack(spacing: 4) {
      ForEach(0..<4) { i in
        Capsule().fill(i < p.green ? Color.green : Color.secondary.opacity(0.15)).frame(
          width: 14, height: 5)
      }
      ForEach(0..<3) { i in
        Circle().fill(i < p.yellow ? Color.orange : Color.secondary.opacity(0.15)).frame(
          width: 5, height: 5)
      }
    }.accessibilityLabel("Lernfortschritt \(p.green) von 4, Besuch \(p.yellow) von 3")
  }
}
