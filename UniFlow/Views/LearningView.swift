import SwiftUI

struct LearningView: View {
  @EnvironmentObject var store: AppStore
  @State private var filter = "current"
  @State private var search = ""
  @State private var editor: EditorRequest?
  @State private var showingGoals = false
  var modules: [Record] {
    store.workspace.modules.filter { m in
      let match: Bool
      switch filter {
      case "current":
        match =
          m.s("status") == "current"
          || m["semesterIds"].array.contains(.string(store.workspace.activeSemesterID))
            && !["passed", "recognized", "planned"].contains(m.s("status"))
      case "past": match = ["passed", "recognized", "failed"].contains(m.s("status"))
      case "planned": match = ["planned", "open"].contains(m.s("status"))
      default: match = true
      }
      return match && (search.isEmpty || m.name.localizedCaseInsensitiveContains(search))
    }
  }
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
                    ("past", "Vergangen", "clock.arrow.circlepath"),
                    ("planned", "Geplant", "calendar.badge.plus"),
                    ("all", "Alle", "square.stack.3d.up"),
                  ].enumerated()), id: \.offset
              ) { _, choice in
                Button {
                  withAnimation(UFTheme.ease) {
                    filter = choice.0
                    showingGoals = false
                  }
                } label: {
                  HStack(spacing: 7) {
                    Image(systemName: choice.2).font(.system(size: 15))
                    if filter == choice.0 && !showingGoals {
                      Text(choice.1).font(UFTheme.font(12)).lineLimit(1)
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
              withAnimation(UFTheme.ease) { showingGoals.toggle() }
            } label: {
              HStack(spacing: 8) {
                Image(systemName: "target").font(.system(size: 17))
                if showingGoals { Text("Ziele").font(UFTheme.font(12)) }
              }.frame(minWidth: 40, minHeight: 42).padding(.horizontal, showingGoals ? 12 : 0)
                .background(showingGoals ? UFTheme.hover : UFTheme.page, in: Capsule()).overlay(
                  Capsule().strokeBorder(UFTheme.controlLine, lineWidth: 1))
            }.buttonStyle(.plain)
            NavigationLink {
              SettingsView()
            } label: {
              Image(systemName: "gearshape").font(.system(size: 17)).frame(width: 36, height: 36)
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
              Label("Modul hinzufügen", systemImage: "plus").font(UFTheme.font(12)).foregroundStyle(
                UFTheme.muted
              ).frame(maxWidth: .infinity).padding(.vertical, 16)
            }.buttonStyle(.plain)
          }
        }.frame(maxWidth: 1100, alignment: .leading).padding(.horizontal, 14).padding(
          .top, UFTheme.pageTop
        ).padding(.bottom, 24).frame(maxWidth: .infinity)
      }
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).sheet(item: $editor) {
      RecordEditorView($0)
    }
  }
  func moduleGrid(_ rows: [Record], width: CGFloat) -> some View {
    LazyVGrid(
      columns: Array(
        repeating: GridItem(.flexible(), spacing: width > 720 ? 12 : 8),
        count: width > 1200 ? 4 : width > 900 ? 3 : 2), spacing: width > 720 ? 12 : 8
    ) {
      ForEach(rows) { m in
        NavigationLink {
          ModuleDetailView(moduleID: m.id)
        } label: {
          UFModuleCard(module: m)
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
        Label("Ziel hinzufügen", systemImage: "plus").frame(maxWidth: .infinity)
      }.buttonStyle(UFButtonStyle())
    }
  }
  var groups: [(String, [Record])] {
    let semesters = store.workspace.records("semesters").filter {
      $0.s("degreeId") == store.workspace.activeDegreeID
    }.sorted { $0.s("start") < $1.s("start") }
    var seen = Set<String>()
    var rows: [(String, [Record])] = []
    for (i, s) in semesters.enumerated() {
      let items = modules.filter {
        $0["semesterIds"].array.contains(.string(s.id)) && seen.insert($0.id).inserted
      }
      if !items.isEmpty { rows.append(("\(i+1). Fachsemester · \(s.name)", items)) }
    }
    let other = modules.filter { !seen.contains($0.id) }
    if !other.isEmpty { rows.append(("Sonstige", other)) }
    return rows
  }
}
struct UFModuleCard: View {
  let module: Record
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    ZStack(alignment: .bottomLeading) {
      UFTheme.surface
      Color(hex: module.s("color")).opacity(0.20)
      if !module.s("coverImage").isEmpty {
        UFCoverImage(value: module.s("coverImage"))
        Color.black.opacity(7.0 / 15.0)
      }
      Text(module.name).font(UFTheme.font(14, .semibold)).lineSpacing(2).foregroundStyle(
        Color(hex: module.s("color"))
      ).lineLimit(2).multilineTextAlignment(.leading).shadow(
        color: module.s("coverImage").isEmpty ? .clear : .black.opacity(0.45), radius: 3, y: 1
      ).padding(10)
    }.frame(height: UFTheme.cardHeight).clipShape(RoundedRectangle(cornerRadius: 14)).saturation(
      module.s("status") == "planned" ? 0 : 1
    ).opacity(module.s("status") == "planned" ? 0.6 : 1).accessibilityLabel(module.name)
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
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let moduleID: String
  @State private var editor: EditorRequest?
  var module: Record { store.workspace.module(moduleID) }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 10) {
          Button {
            dismiss()
          } label: {
            Image(systemName: "arrow.left").font(.system(size: 18)).frame(width: 36, height: 36)
              .background(UFTheme.strong, in: RoundedRectangle(cornerRadius: 14))
          }.buttonStyle(.plain)
          VStack(alignment: .leading, spacing: 2) {
            Text(module.name).font(UFTheme.font(18, .semibold)).lineLimit(1)
            Text("\(Int(LearningEngine.total(store.workspace,moduleID:moduleID))) Punkte").font(
              UFTheme.font(11)
            ).foregroundStyle(UFTheme.muted)
          }
          Spacer()
          Button {
            editor = EditorRequest(.module, module)
          } label: {
            Image(systemName: "slider.horizontal.3").frame(width: 36, height: 36)
          }.buttonStyle(.plain)
        }.padding(.bottom, 26)
        ModuleCoverView(module: module).frame(height: module.s("coverImage").isEmpty ? 142 : 170)
          .clipShape(RoundedRectangle(cornerRadius: 24))
        HStack(spacing: 8) {
          NavigationLink {
            SessionFormView(moduleID: moduleID)
          } label: {
            Label("Lernen", systemImage: "pencil.and.list.clipboard")
          }.buttonStyle(UFButtonStyle())
          NavigationLink {
            LessonsView(moduleID: moduleID)
          } label: {
            Label("Besuch", systemImage: "checkmark")
          }.buttonStyle(UFButtonStyle())
          NavigationLink {
            TimerStartView(moduleID: moduleID)
          } label: {
            Label("Fokus", systemImage: "timer")
          }.buttonStyle(UFButtonStyle())
        }.padding(.top, 10).padding(.bottom, 30)
        UFSectionHeading("Als Nächstes", icon: "checklist") {}
        VStack(spacing: 7) {
          ForEach(
            store.workspace.records("studyTasks").filter {
              $0.s("moduleId") == moduleID && $0.s("completedAt").isEmpty
            }.prefix(4)
          ) { task in
            HStack(spacing: 10) {
              Button {
                store.toggleTask(task)
              } label: {
                Circle().strokeBorder(UFTheme.muted, lineWidth: 1.5).frame(width: 18, height: 18)
              }.buttonStyle(.plain)
              VStack(alignment: .leading, spacing: 4) {
                Text(task.s("title")).font(UFTheme.font(13))
                Text(
                  task.s("dueDate").isEmpty
                    ? "Ohne Termin" : Dates.label(task.s("dueDate"), short: true)
                ).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
              }
              Spacer()
            }.ufCard(radius: 18, padding: 12)
          }
          if !store.workspace.records("studyTasks").contains(where: {
            $0.s("moduleId") == moduleID && $0.s("completedAt").isEmpty
          }) {
            Text("Keine offenen Aufgaben").font(UFTheme.font(12)).foregroundStyle(UFTheme.muted)
              .padding(.vertical, 12)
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
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar).sheet(item: $editor) {
      RecordEditorView($0)
    }
  }
  func moduleDestination<Destination: View>(
    _ title: String, icon: String, @ViewBuilder destination: () -> Destination
  ) -> some View {
    NavigationLink(destination: destination) {
      HStack(spacing: 12) {
        Image(systemName: icon).frame(width: 24)
        Text(title).font(UFTheme.font(13))
        Spacer()
        Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(UFTheme.muted)
      }.ufCard(radius: 16, padding: 14)
    }.buttonStyle(.plain)
  }
}
struct ModuleCoverView: View {
  let module: Record
  var body: some View {
    ZStack(alignment: .leading) {
      UFTheme.surface
      if !module.s("coverImage").isEmpty {
        UFCoverImage(value: module.s("coverImage"))
        Color.black.opacity(0.6)
      }
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 8) {
          Text("DEIN NÄCHSTER SCHRITT").font(UFTheme.font(9, .semibold)).tracking(1)
          Text("\(module.name) lernen").font(UFTheme.font(24, .semibold)).tracking(-0.7).fixedSize(
            horizontal: false, vertical: true)
          Text("\(Int(module.n("credits"))) LP · \(statusLabel(module.s("status")))").font(
            UFTheme.font(12))
        }.foregroundStyle(Color(hex: module.s("color")))
        Spacer()
        Image(systemName: "play.fill").font(.system(size: 17)).foregroundStyle(
          Color(hex: module.s("color"))
        ).frame(width: 42, height: 42).background(UFTheme.strong.opacity(0.8), in: Circle())
      }.padding(.horizontal, 20).padding(.vertical, 22)
    }.clipped()
  }
}
