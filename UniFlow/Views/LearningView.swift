import SwiftUI

struct LearningView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var filter = "current"
  @Environment(\.accessibilityReduceMotion) var reduce
  @UFState private var editor: EditorRequest?
  @UFState private var showingGoals = false
  @UFState private var directory = JSONValue.null
  func records(_ array: JSONValue) -> [Record] {
    let ids = Dictionary(
      store.workspace.modules.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    return array.array.compactMap { ids[$0.string] }
  }
  var modules: [Record] { records(directory[filter]) }
  var body: some View {
    GeometryReader { geo in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 6) {
            HStack(spacing: 4) {
              ForEach(
                Array(
                  [
                    ("current", "Aktuell", "book.closed"),
                    ("past", "Vergangen", "Archive"),
                    ("planned", "Geplant", "CalendarClock"),
                    ("all", "Alle", "square.stack.3d.up"),
                  ].enumerated()), id: \.offset
              ) { _, choice in
                Button {
                  withAnimation(reduce ? nil : UFTheme.ease) {
                    filter = choice.0
                    showingGoals = false
                  }
                } label: {
                  HStack(spacing: 7) {
                    UFIcon(choice.2, 15)
                    if (filter == choice.0 && !showingGoals) || geo.size.width > 720 {
                      Text(choice.1).font(UFTheme.font(12)).lineLimit(1)
                      if geo.size.width > 1100 {
                        Text(String(directory[choice.0].array.count)).font(UFTheme.font(10))
                      }
                    }
                  }.frame(maxWidth: filter == choice.0 && !showingGoals ? .infinity : nil).frame(
                    minWidth: 32, minHeight: 34
                  ).padding(.horizontal, filter == choice.0 && !showingGoals ? 8 : 0).background(
                    filter == choice.0 && !showingGoals ? UFTheme.hover : .clear, in: Capsule()
                  ).foregroundStyle(
                    filter == choice.0 && !showingGoals ? UFTheme.text : UFTheme.muted)
                }.buttonStyle(.plain)
              }
            }.padding(3).frame(maxWidth: .infinity).background(
              UFTheme.page.opacity(0.92), in: Capsule()
            ).overlay(Capsule().strokeBorder(UFTheme.controlLine, lineWidth: 1))
            Button {
              withAnimation(reduce ? nil : UFTheme.ease) { showingGoals.toggle() }
            } label: {
              HStack(spacing: 8) {
                UFIcon("target", 17)
                if showingGoals { Text("Ziele").font(UFTheme.font(12)) }
              }.frame(minWidth: 40, minHeight: 42).padding(.horizontal, showingGoals ? 12 : 0)
                .background(showingGoals ? UFTheme.hover : UFTheme.page, in: Capsule()).overlay(
                  Capsule().strokeBorder(UFTheme.controlLine, lineWidth: 1))
            }.buttonStyle(.plain)
            NavigationLink {
              SettingsView()
            } label: {
              UFIcon("gearshape", 17).frame(width: 36, height: 36)
            }.buttonStyle(.plain).accessibilityLabel("Einstellungen")
          }.padding(.bottom, 18)
          if showingGoals {
            learningGoals
          } else {
            if filter == "all" {
              ForEach(groups, id: \.0) { group in
                Text(group.0).font(UFTheme.font(14, .semibold)).foregroundStyle(UFTheme.muted)
                  .padding(.top, 4).padding(.bottom, 12)
                moduleGrid(group.1, width: geo.size.width)
                Color.clear.frame(height: 24)
              }
            } else {
              moduleGrid(modules, width: geo.size.width)
            }
            if modules.isEmpty {
              Text("Hier sind noch keine Module.").font(UFTheme.font(13)).foregroundStyle(
                UFTheme.muted
              ).frame(maxWidth: .infinity).padding(.vertical, 30)
            }
            Button {
              editor = EditorRequest(.module, RecordDefaults.module(store.workspace))
            } label: {
              Label {
                Text("Modul hinzufügen")
              } icon: {
                UFIcon("plus", 17)
              }.font(UFTheme.font(12)).foregroundStyle(
                UFTheme.muted
              ).frame(maxWidth: .infinity).padding(.vertical, 16)
            }.buttonStyle(.plain)
          }
        }.frame(maxWidth: 1100, alignment: .leading).padding(.horizontal, 14).padding(
          .top, UFTheme.pageTop
        ).padding(.bottom, 24).frame(maxWidth: .infinity)
      }
    }.task(id: store.workspace["lastUpdate"]) {
      directory = WebRules.call("directory", store.workspace)
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).ufSheet(item: $editor) {
      RecordEditorView($0)
    }
  }
  func moduleGrid(_ rows: [Record], width: CGFloat) -> some View {
    LazyVGrid(
      columns: Array(
        repeating: GridItem(.flexible(), spacing: width > 720 ? 12 : 8),
        count: width >= 1200 ? 4 : width > 900 ? 3 : 2), spacing: width > 720 ? 12 : 8
    ) {
      ForEach(rows) { m in
        NavigationLink {
          ModuleDetailView(moduleID: m.id)
        } label: {
          UFModuleCard(
            module: m, wide: width > 720,
            planned: filter == "all" && directory["planned"].array.contains(.string(m.id)))
        }.buttonStyle(.plain)
      }
    }
  }
  var learningGoals: some View {
    VStack(alignment: .leading, spacing: 12) {
      ForEach(
        store.workspace.records("creditGoals").filter {
          $0.s("degreeId") == store.workspace.activeDegreeID
        }
      ) { goal in
        NavigationLink {
          GoalDetailView(id: goal.id)
        } label: {
          VStack(alignment: .leading, spacing: 12) {
            Text(goal.name).font(UFTheme.font(15, .semibold))
            let credits = store.workspace.modules.filter {
              goal["moduleIds"].array.contains(.string($0.id))
                && ["passed", "recognized"].contains($0.s("status"))
            }.reduce(0) { $0 + $1.n("credits") }
            ProgressView(
              value: min(credits, goal.n("targetCredits")), total: max(1, goal.n("targetCredits"))
            ).tint(UFTheme.text)
            Text("\(Int(credits)) / \(Int(goal.n("targetCredits"))) LP").font(UFTheme.font(11))
              .foregroundStyle(UFTheme.muted)
          }.ufCard(radius: 16)
        }.buttonStyle(.plain)
      }
      Button {
        editor = EditorRequest(.goal, RecordDefaults.make(.goal, store.workspace))
      } label: {
        Label {
          Text("Ziel hinzufügen")
        } icon: {
          UFIcon("plus", 17)
        }.frame(maxWidth: .infinity)
      }.buttonStyle(UFButtonStyle())
    }
  }
  var groups: [(String, [Record])] {
    directory["groups"].array.map { ($0.string("label"), records($0["ids"])) }
  }
}
struct UFModuleCard: View {
  let module: Record
  var wide: Bool = false
  var planned: Bool = false
  @Environment(\.colorScheme) private var scheme
  var ink: Color {
    let normal = Color(hex: module.s("color"))
    guard scheme == .light, module.s("coverImage").isEmpty else { return normal }
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    UIColor(normal).getRed(&r, green: &g, blue: &b, alpha: &a)
    return Color(
      red: r * 0.45 + 32.0 / 255 * 0.55, green: g * 0.45 + 33.0 / 255 * 0.55,
      blue: b * 0.45 + 38.0 / 255 * 0.55)
  }
  var body: some View {
    ZStack(alignment: .bottomLeading) {
      UFTheme.surface
      Color(hex: module.s("color")).opacity(0.20)
      if !module.s("coverImage").isEmpty {
        UFCoverImage(value: module.s("coverImage"))
        Color.black.opacity(7.0 / 15.0)
      }
      Text(module.name).font(UFTheme.font(wide ? 16 : 14)).lineSpacing(2).foregroundStyle(
        ink
      ).lineLimit(2).multilineTextAlignment(.leading).shadow(
        color: module.s("coverImage").isEmpty ? .clear : .black.opacity(0.45), radius: 3, y: 1
      ).padding(wide ? 13 : 10)
    }.frame(height: wide ? 104 : 92).clipShape(RoundedRectangle(cornerRadius: wide ? 16 : 14))
      .saturation(
        planned ? 0 : 1
      ).opacity(planned ? 0.6 : 1).accessibilityLabel(module.name)
  }
}
struct UFCoverImage: View {
  let value: String
  var body: some View {
    GeometryReader { geo in
      Group {
        if value.hasPrefix("data:"), let encoded = value.split(separator: ",", maxSplits: 1).last,
          let bytes = Data(base64Encoded: String(encoded)), let image = UIImage(data: bytes)
        {
          Image(uiImage: image).resizable().scaledToFill()
        } else if let url = URL(string: value), url.scheme == "https" {
          AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
          } placeholder: {
            UFTheme.surface
          }
        } else {
          Color.clear
        }
      }.frame(width: geo.size.width, height: geo.size.height).clipped()
    }.accessibilityHidden(true)
  }
}
struct ModuleDetailView: View {
  @Environment(\.accessibilityReduceMotion) var reduce
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let moduleID: String
  @UFState private var editor: EditorRequest?
  var module: Record { store.workspace.module(moduleID) }
  @UFState private var showAdd = false
  @UFState private var showDone = false
  @UFState private var showingSession = false
  @UFState private var showingContent = false
  @UFState private var initialKeys: [String] = []
  @UFState private var plan = StudyPlan()
  @UFState private var section = ""
  var focus: [StudyBlock] {
    let blocks = plan.blocks.filter { $0.moduleID == moduleID && $0.date >= Dates.today }.sorted {
      $0.date < $1.date
    }
    return blocks.filter { $0.date == blocks.first?.date }
  }
  var suggested: Occurrence? {
    let lessons = CalendarEngine.lessons(store.workspace, moduleID: moduleID)
    return lessons.first {
      let p = LearningEngine.progress(store.workspace, key: $0.lessonKey)
      return p.green + p.yellow < 4
    } ?? lessons.first
  }
  var focusTitle: String {
    if !focus.isEmpty { return focus.prefix(2).map(\.title).joined(separator: " · ") }
    if let item = suggested { return LearningEngine.topic(store.workspace, item) }
    return "Freie Lernsession"
  }
  var minutes: Int { focus.isEmpty ? 45 : focus.reduce(0) { $0 + $1.minutes } }
  var header: some View {
    HStack(spacing: 10) {
      Button {
        dismiss()
      } label: {
        UFIcon("ArrowLeft", 20).frame(width: 36, height: 36).background(
          UFTheme.strong, in: Circle())
      }.accessibilityLabel("Zur Modulübersicht")
      VStack(alignment: .leading, spacing: 2) {
        Text(section.isEmpty ? module.name : section).font(UFTheme.font(18)).lineLimit(1)
        NavigationLink {
          UFList {
            UFTrend(moduleID: moduleID)
            UFHistory(moduleID: moduleID)
          }.ufTitle("Punkteverlauf")
        } label: {
          let total = Int(LearningEngine.total(store.workspace, moduleID: moduleID))
          Text("\(total.formatted()) Punkte").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
            .contentTransition(.numericText()).animation(
              reduce ? nil : .easeOut(duration: 0.36), value: total)
        }
      }
      Spacer()
    }.padding(.horizontal, 14).padding(.vertical, 12).background(UFTheme.page)
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Button {
            initialKeys = focus.map(\.key)
            if initialKeys.isEmpty, let item = suggested { initialKeys = [item.lessonKey] }
            if initialKeys.isEmpty { showingSession = true } else { showingContent = true }
          } label: {
            ModuleCoverView(
              module: module, title: focusTitle,
              subtitle: "\(minutes) Min. · "
                + (focus.first.map { Dates.label($0.date, short: true) } ?? "direkt einsteigen")
            )
            .frame(height: module.s("coverImage").isEmpty ? 142 : 170).clipShape(
              RoundedRectangle(cornerRadius: 24))
          }.buttonStyle(.plain)
          HStack(spacing: 8) {
            action("Timer", "Lernsession") { showingSession = true }
            action("BookOpenCheck", "Stoff eintragen") {
              initialKeys = []
              showingContent = true
            }
            action("PenLine", "Bearbeiten") { editor = EditorRequest(.module, module) }
          }.padding(.top, 10).padding(.bottom, 30)
          if store.workspace["studyTimer"] != .null {
            StudyTimerView().ufCard().padding(.bottom, 18)
          }
          VStack(alignment: .leading, spacing: 6) {
            Text("Dein Modul").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
            HStack {
              Text("Als Nächstes").font(UFTheme.font(18))
              Spacer()
              Button {
                withAnimation(UFTheme.ease) { showAdd.toggle() }
              } label: {
                UFIcon("Plus", 19).padding(10)
              }.accessibilityLabel("Neu hinzufügen")
            }
          }.background {
            GeometryReader { geo in
              Color.clear.preference(
                key: UFHeadings.self, value: ["Als Nächstes": geo.frame(in: .named("module")).minY])
            }
          }
          if showAdd {
            HStack {
              ForEach(["Aufgabe", "Hausaufgabe", "Prüfung"], id: \.self) { name in
                Button(name) {
                  let kind: EditorKind = name == "Aufgabe" ? .task : .assessment
                  var row = RecordDefaults.make(kind, store.workspace, moduleID: moduleID)
                  if name == "Hausaufgabe" { row["type"] = .string("homework") }
                  editor = EditorRequest(kind, row)
                  showAdd = false
                }.buttonStyle(UFButtonStyle())
              }
            }.padding(.bottom, 10)
          }
          UFUpcoming(moduleID: moduleID, editor: $editor).padding(.bottom, 24)
          UFTimeline(moduleID: moduleID).background {
            GeometryReader { geo in
              Color.clear.preference(
                key: UFHeadings.self,
                value: ["Dein Semester im Blick": geo.frame(in: .named("module")).minY])
            }
          }.padding(.bottom, 24)

          VStack(spacing: 8) {
            moduleDestination("Dein Semester im Blick", icon: "calendar") {
              AssessmentsView(moduleID: moduleID)
            }
            moduleDestination("Lernplan", icon: "book.closed") { StudyPlanView(moduleID: moduleID) }
            moduleDestination("Besuch und Verständnis", icon: "checkmark.bubble") {
              LessonsView(moduleID: moduleID)
            }
            moduleDestination("Aufgaben", icon: "checklist") { TasksView(moduleID: moduleID) }
            moduleDestination("Lernaktivitäten", icon: "clock.arrow.circlepath") {
              SessionHistoryView(moduleID: moduleID)
            }
            moduleDestination("Veranstaltungen und Gruppen", icon: "calendar.badge.clock") {
              ModuleScheduleView(moduleID: moduleID)
            }
          }
        }.frame(maxWidth: 760, alignment: .leading).padding(.horizontal, 14).padding(
          .top, UFTheme.pageTop
        ).padding(.bottom, 24).frame(maxWidth: .infinity)
      }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).ufSheet(item: $editor) {
        RecordEditorView($0)
      }.coordinateSpace(name: "module")
        .onPreferenceChange(UFHeadings.self) { values in
          section = values.filter { $0.value <= 36 }.max(by: { $0.value < $1.value })?.key ?? ""
        }
    }.ufSheet(isPresented: $showingSession) {
      NavigationStack {
        UFList {
          NavigationLink("Fokus starten") { TimerStartView(moduleID: moduleID) }
          NavigationLink("Lernsession eintragen") {
            SessionFormView(moduleID: moduleID, closePanel: { showingSession = false })
          }
        }.ufTitle("Lernsession")
      }
    }
    .ufSheet(isPresented: $showingContent) {
      NavigationStack {
        SessionFormView(
          moduleID: moduleID, initialKeys: initialKeys, contentOnly: true,
          initialDuration: initialKeys.isEmpty ? 30 : min(360, max(5, minutes)))
      }
    }
    .task(id: store.workspace["lastUpdate"]) {
      let snapshot = store.workspace
      plan = await Task.detached { StudyPlanner.build(snapshot) }.value
    }
  }
  func action(_ icon: String, _ label: String, perform: @escaping () -> Void) -> some View {
    Button(action: perform) {
      VStack(spacing: 6) {
        UFIcon(icon, 17)
        Text(label).font(UFTheme.font(11)).lineLimit(1).minimumScaleFactor(0.75)
      }.frame(maxWidth: .infinity, minHeight: 62).background(
        UFTheme.surface, in: RoundedRectangle(cornerRadius: 14))
    }.buttonStyle(.plain)
  }
  func moduleDestination<Destination: View>(
    _ title: String, icon: String, @ViewBuilder destination: () -> Destination
  ) -> some View {
    NavigationLink(destination: destination) {
      HStack(spacing: 12) {
        UFIcon(icon, 18).frame(width: 24)
        Text(title).font(UFTheme.font(13))
        Spacer()
        UFIcon("chevron.right", 11).foregroundStyle(UFTheme.muted)
      }.ufCard(radius: 16, padding: 14)
    }.buttonStyle(.plain)
  }
}
struct ModuleCoverView: View {
  let module: Record
  var title: String, subtitle: String
  var body: some View {
    ZStack(alignment: .leading) {
      UFTheme.surface
      if !module.s("coverImage").isEmpty {
        UFCoverImage(value: module.s("coverImage"))
        Color.black.opacity(0.6)
      }
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 8) {
          Text("Weiterlernen").font(UFTheme.font(9, .semibold)).tracking(1)
          Text(title).font(UFTheme.font(24, .semibold)).tracking(-0.7).fixedSize(
            horizontal: false, vertical: true)
          Text(subtitle).font(
            UFTheme.font(12))
        }.foregroundStyle(Color(hex: module.s("color")))
        Spacer()
        VStack(spacing: 5) {
          UFIcon("Play", 17)
          Text("Starten").font(UFTheme.font(10))
        }.foregroundStyle(
          Color(hex: module.s("color"))
        ).frame(width: 42, height: 42).background(UFTheme.strong.opacity(0.8), in: Circle())
      }.padding(.horizontal, 20).padding(.vertical, 22)
    }.clipped()
  }
}

struct UFHeadings: PreferenceKey {
  static let defaultValue: [String: CGFloat] = [:]
  static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
    value.merge(nextValue(), uniquingKeysWith: { _, n in n })
  }
}
struct UFHistory: View {
  @EnvironmentObject var store: AppStore
  let moduleID: String
  var body: some View {
    let events = store.workspace.records("scoreEvents").filter {
      $0.s("moduleId") == moduleID && $0.s("reversedAt").isEmpty
    }.sorted { $0.s("occurredAt") > $1.s("occurredAt") }
    ForEach(events) { row in
      HStack {
        VStack(alignment: .leading) {
          Text(row.s("label"))
          Text(String(row.s("occurredAt").prefix(10))).foregroundStyle(UFTheme.muted)
        }
        Spacer()
        Text("+\(Int(row.n("points")))")
      }.ufCard(radius: 14, padding: 12)
    }
  }
}
struct UFUpcoming: View {
  @EnvironmentObject var store: AppStore
  let moduleID: String
  @Binding var editor: EditorRequest?
  @UFState private var completed = false
  struct Entry: Identifiable {
    let record: Record, task: Bool
    var id: String { (task ? "t" : "a") + record.id }
    var date: String { record.s(task ? "dueDate" : "date") }
    var done: Bool { task ? !record.s("completedAt").isEmpty : record.b("completed") }
  }
  var entries: [Entry] {
    let w = store.workspace
    let all = w.records("assessments")
    let tasks = w.records("studyTasks").filter { $0.s("moduleId") == moduleID }.map {
      Entry(record: $0, task: true)
    }
    let exams = all.filter {
      $0.s("moduleId") == moduleID && $0.s("semesterId") == w.activeSemesterID
        && ($0.s("type") == "homework" || CalendarEngine.selected($0, all: all))
    }.map { Entry(record: $0, task: false) }
    return (tasks + exams).sorted {
      ($0.date.isEmpty ? "9999" : $0.date) < ($1.date.isEmpty ? "9999" : $1.date)
    }
  }
  var body: some View {
    let rows = entries
    return VStack(alignment: .leading, spacing: 8) {
      if rows.allSatisfy({ $0.done }) { Text("Alles im Blick").foregroundStyle(UFTheme.muted) }
      ForEach(rows.filter { !$0.done }) { row in cell(row) }
      let done = rows.filter { $0.done }
      if !done.isEmpty {
        Button("\(done.count) abgeschlossen") { withAnimation(UFTheme.ease) { completed.toggle() } }
          .buttonStyle(UFButtonStyle())
        if completed { ForEach(done) { row in cell(row) } }
      }
    }
  }
  func cell(_ row: Entry) -> some View {
    let item = row.record
    return HStack(spacing: 10) {
      if !row.task && item.s("type") == "exam" {
        UFIcon("GraduationCap", 17)
      } else {
        Button {
          if row.task {
            store.toggleTask(item)
          } else {
            var a = item
            a["completed"] = .bool(!row.done)
            store.edit { $0.upsert("assessments", a) }
          }
        } label: {
          Circle().stroke(UFTheme.muted).frame(width: 18, height: 18).overlay {
            if row.done { UFIcon("Check", 14) }
          }
        }.accessibilityLabel("Erledigt")
      }
      VStack(alignment: .leading, spacing: 3) {
        if row.task {
          Button(item.s("title")) { editor = EditorRequest(.task, item) }
        } else {
          NavigationLink(item.s("title")) { AssessmentDetailView(id: item.id) }
        }
        if !row.date.isEmpty {
          Text(Dates.label(row.date, short: true)).font(UFTheme.font(11)).foregroundStyle(
            UFTheme.muted)
        }
      }.strikethrough(row.done)
      Spacer()
      if row.task {
        Text("+\(Int(item.n("points",20)))")
        Button {
          store.delete("studyTasks", item.id)
        } label: {
          UFIcon("Trash2", 15)
        }.accessibilityLabel("Löschen")
      }
    }.buttonStyle(.plain).ufCard(radius: 16, padding: 12)
  }
}
