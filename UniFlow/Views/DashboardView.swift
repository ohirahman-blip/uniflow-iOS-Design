import SwiftUI

struct DashboardView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var editor: EditorRequest?
  @UFState private var feedback: Occurrence?
  @UFState private var plan = StudyPlan()
  @UFState private var showingAttendance = false
  @UFState private var showingUnderstanding = false
  var w: Workspace { store.workspace }
  var currentMinute: Int {
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
  }
  var active: Occurrence? {
    CalendarEngine.on(Dates.today, workspace: w).first {
      $0.offering.s("category") != "Freies Lernen" && Dates.minutes($0.from) <= currentMinute
        && Dates.minutes($0.to) > currentMinute
    }
  }
  var next: Occurrence? {
    for offset in 0..<15 {
      if let item = CalendarEngine.on(Dates.add(Dates.today, offset), workspace: w).first(where: {
        offset > 0 || Dates.minutes($0.from) > currentMinute
      }) {
        return item
      }
    }
    return nil
  }
  var body: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          UFPageHeading(
            title: Dates.label(Dates.today).replacingOccurrences(
              of: " \(Calendar.current.component(.year, from: Date()))", with: ""))
          if w["studyTimer"] != .null { StudyTimerView().ufCard(radius: 22).padding(.bottom, 20) }
          UFWeekSummaryView().padding(.bottom, 20)
          if let item = active { liveCheckin(item).padding(.bottom, 20) }
          nextEvent
          learningRoute.padding(.top, 26).padding(.bottom, 28)
          tasks
          AdviceCardView().ufCard(radius: 24).padding(.top, 24)
        }.frame(maxWidth: 920, alignment: .leading)
          .padding(.horizontal, max(18, min(56, geometry.size.width * 0.05)))
          .padding(.top, 18).padding(.bottom, 24).frame(maxWidth: .infinity)
      }.refreshable { await store.foreground() }
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar)
      .ufSheet(item: $editor) { RecordEditorView($0) }
      .ufSheet(item: $feedback) { item in NavigationStack { LessonFeedbackView(item: item) } }
      .task(id: w["lastUpdate"]) { plan = StudyPlanner.build(w) }
  }
  @ViewBuilder var nextEvent: some View {
    if let item = next {
      NavigationLink {
        EventDetailView(item: item)
      } label: {
        nextEventContent(item)
      }.buttonStyle(.plain)
    } else {
      nextEventContent(nil)
    }
  }
  func nextEventContent(_ item: Occurrence?) -> some View {
    HStack(alignment: .center, spacing: 18) {
      UFIcon("calendar",25).foregroundStyle(
        item.map { Color(hex: w.module($0.offering.s("moduleId")).s("color")) } ?? UFTheme.muted)
      VStack(alignment: .leading, spacing: 5) {
        Text("Nächste Veranstaltung").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        Text(item.map { w.module($0.offering.s("moduleId")).name } ?? "Keine weitere Veranstaltung")
          .font(UFTheme.font(18, .semibold)).foregroundStyle(
            item.map { Color(hex: w.module($0.offering.s("moduleId")).s("color")) } ?? UFTheme.text
          ).fixedSize(horizontal: false, vertical: true)
        if let item {
          Text(item.offering.s("room", "Raum noch offen")).font(UFTheme.font(12)).foregroundStyle(
            UFTheme.text)
          Text(
            (item.date == Dates.today ? "" : Dates.label(item.date, short: true) + " · ")
              + item.range
          ).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.padding(18).frame(maxWidth: .infinity, minHeight: 120, alignment: .leading).background(
      UFTheme.surface, in: RoundedRectangle(cornerRadius: 22))
  }
  func liveCheckin(_ item: Occurrence) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Aktuelle Veranstaltung").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        Text(w.module(item.offering.s("moduleId")).name).font(UFTheme.font(15, .semibold))
        Text(item.range + (item.offering.s("room").isEmpty ? "" : " · " + item.offering.s("room")))
          .font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
      }.padding(.bottom, 14)
      HStack(spacing: 8) {
        Button {
          withAnimation(UFTheme.ease) {
            showingAttendance.toggle()
            showingUnderstanding = false
          }
        } label: {
          Label { Text("Besuch eintragen") } icon: { UFIcon("checkmark",17) }.frame(
            maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(UFButtonStyle())
        Button {
          withAnimation(UFTheme.ease) {
            showingUnderstanding.toggle()
            showingAttendance = false
          }
        } label: {
          Label { Text("Verständnis eintragen") } icon: { UFIcon("book.closed",17) }.frame(
            maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(UFButtonStyle())
      }
      if showingAttendance {
        Button {
          liveSave(item, rating: nil)
          withAnimation(UFTheme.ease) { showingAttendance = false }
        } label: {
          Label { Text("Ich bin da") } icon: { UFIcon("checkmark",17) }.frame(maxWidth: .infinity)
        }.buttonStyle(UFButtonStyle()).padding(.top, 10).transition(.opacity)
      }
      if showingUnderstanding {
        HStack(spacing: 6) {
          ForEach(
            Array(
              [("understood", "Gut"), ("partial", "Teilweise"), ("struggling", "Gar nicht")]
                .enumerated()), id: \.offset
          ) { _, choice in
            Button(choice.1) {
              liveSave(item, rating: choice.0)
              withAnimation(UFTheme.ease) { showingUnderstanding = false }
            }.frame(maxWidth: .infinity).buttonStyle(UFButtonStyle())
          }
        }.padding(.top, 10).transition(.opacity)
      }
    }.ufCard(radius: 20, padding: 18)
  }
  func liveSave(_ item: Occurrence, rating: String?) {
    let previous = w.records("learningCheckins").first { $0.id == item.lessonKey }
    store.edit {
      LearningEngine.feedback(
        &$0, item: item, attended: true,
        rating: rating
          ?? (previous?.b("understandingSelected") == true ? previous?.s("rating") : nil),
        topic: LearningEngine.topic(w, item))
    }
  }
  var learningRoute: some View {
    let blocks = plan.blocks.filter { $0.date == Dates.today }
    let ids = Array(Set(blocks.map(\.moduleID))).sorted()
    return VStack(alignment: .leading, spacing: 0) {
      UFSectionHeading("Täglicher Lernplan", icon: "book.closed") {
        if !blocks.isEmpty {
          Text("\(blocks.reduce(0) { $0 + $1.minutes }) Min. offen").font(UFTheme.font(11))
            .foregroundStyle(UFTheme.muted)
        }
      }
      if ids.isEmpty {
        HStack(spacing: 12) {
          UFIcon("checkmark",17).frame(width: 34, height: 34)
            .background(UFTheme.strong, in: Circle())
          VStack(alignment: .leading, spacing: 5) {
            Text(
              StudyPlanner.preferences(w).bool("enabled", true)
                ? "Heute ist deine Lernroute frei." : "Der Lernplan ist pausiert."
            ).font(UFTheme.font(13))
            Text("Kein Tagespaket offen – Zeit zum Durchatmen.").font(UFTheme.font(11))
              .foregroundStyle(UFTheme.muted)
          }
        }.ufCard(radius: 22)
      } else {
        VStack(spacing: 12) {
          ForEach(Array(ids.enumerated()), id: \.element) { index, id in
            let scope = blocks.filter { $0.moduleID == id }
            let m = w.module(id)
            HStack(alignment: .top, spacing: 12) {
              Text("\(index + 1)").font(UFTheme.font(12, .semibold)).foregroundStyle(
                Color(hex: m.s("color"))
              ).frame(width: 30, height: 30).background(
                Color(hex: m.s("color")).opacity(0.14), in: Circle()
              ).padding(.top, 16)
              NavigationLink {
                SessionFormView(moduleID: id, initialKeys: scope.map(\.key))
              } label: {
                VStack(alignment: .leading, spacing: 8) {
                  Text(m.name).font(UFTheme.font(15, .semibold)).foregroundStyle(
                    Color(hex: m.s("color")))
                  Text("\(scope.count) Einheiten · \(scope.reduce(0) { $0 + $1.minutes }) Min.")
                    .font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
                  Text(scope.map(\.title).prefix(2).joined(separator: " · ")).font(UFTheme.font(12))
                    .foregroundStyle(UFTheme.text).lineLimit(2)
                }.ufCard(radius: 18, padding: 16)
              }.buttonStyle(.plain)
            }
          }
        }
      }
      NavigationLink {
        StudyPlanView()
      } label: {
        Text("Lernplan öffnen").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted).padding(
          .top, 12)
      }.buttonStyle(.plain)
    }
  }
  var tasks: some View {
    let pending = w.records("studyTasks").filter { $0.s("completedAt").isEmpty }
    let today = pending.filter { $0.s("dueDate") == Dates.today }
    let scope = Array((today.isEmpty ? pending : today).prefix(5))
    return VStack(alignment: .leading, spacing: 0) {
      UFSectionHeading(
        today.isEmpty ? "Offene Aufgaben" : "Heute fällig", icon: "list.bullet.clipboard"
      ) {
        Button {
          editor = EditorRequest(.task, RecordDefaults.make(.task, w))
        } label: {
          Label { Text("Aufgabe") } icon: { UFIcon("plus",17) }.font(UFTheme.font(12))
        }.buttonStyle(.plain).foregroundStyle(UFTheme.muted)
      }
      VStack(spacing: 7) {
        ForEach(scope) { task in
          HStack(spacing: 10) {
            Button {
              store.toggleTask(task)
            } label: {
              Circle().strokeBorder(UFTheme.muted, lineWidth: 1.5).frame(width: 18, height: 18)
            }.buttonStyle(.plain)
            Button {
              editor = EditorRequest(.task, task)
            } label: {
              VStack(alignment: .leading, spacing: 4) {
                Text(task.s("title")).font(UFTheme.font(13))
                Text(
                  w.module(task.s("moduleId")).name
                    + (task.s("dueDate").isEmpty
                      ? "" : " · " + Dates.label(task.s("dueDate"), short: true))
                ).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
              }.frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
            Text("+\(Int(task.n("points",20)))").font(UFTheme.font(10)).foregroundStyle(
              Color(hex: w.module(task.s("moduleId")).s("color")))
            Button {
              store.delete("studyTasks", task.id)
            } label: {
              UFIcon("trash",14).foregroundStyle(UFTheme.muted)
            }.buttonStyle(.plain)
          }.ufCard(radius: 16, padding: 12)
        }
      }
      if scope.isEmpty {
        Text("Keine offenen To-dos.").font(UFTheme.font(12)).foregroundStyle(UFTheme.muted).padding(
          .vertical, 12)
      }
    }
  }
}
struct UFWeekSummaryView: View {
  @EnvironmentObject var store: AppStore
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Deine Woche").font(UFTheme.font(12))
        Spacer()
        Text("\(LearningEngine.streak(store.workspace)) Tage in Folge").font(UFTheme.font(10))
          .foregroundStyle(UFTheme.muted)
      }
      HStack(spacing: 4) {
        ForEach(0..<7) { index in
          let day = Dates.add(Dates.monday(Dates.today), index)
          let items = CalendarEngine.on(day, workspace: store.workspace)
          let attended = items.filter { item in
            store.workspace.records("learningCheckins").contains {
              $0.id == item.lessonKey && $0.b("attended", $0.s("rating") != "absent")
            }
          }.count
          VStack(spacing: 6) {
            Text(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][index]).font(UFTheme.font(10))
              .foregroundStyle(UFTheme.muted)
            Text(String(day.suffix(2))).font(UFTheme.font(13)).frame(width: 34, height: 34)
              .background(day == Dates.today ? UFTheme.hover : .clear, in: Circle())
            Image(systemName: items.isEmpty || attended == items.count ? "checkmark" : "circle")
              .font(.system(size: 11)).foregroundStyle(UFTheme.muted)
            Text(items.isEmpty ? "frei" : "\(attended)/\(items.count)").font(UFTheme.font(9))
              .foregroundStyle(UFTheme.muted)
          }.frame(maxWidth: .infinity)
        }
      }
    }.padding(14).background(UFTheme.surface, in: RoundedRectangle(cornerRadius: 20))
  }
}
struct EventRow: View {
  @EnvironmentObject var store: AppStore
  var item: Occurrence
  var body: some View {
    HStack(spacing: 12) {
      RoundedRectangle(cornerRadius: 3).fill(
        Color(hex: store.workspace.module(item.offering.s("moduleId")).s("color"))
      ).frame(width: 4)
      VStack(alignment: .leading, spacing: 4) {
        Text(item.offering.name).font(UFTheme.font(14, .semibold)).strikethrough(item.cancelled)
        Text(store.workspace.module(item.offering.s("moduleId")).name).font(UFTheme.font(12))
          .foregroundStyle(UFTheme.muted)
        Text(item.range + (item.offering.s("room").isEmpty ? "" : " · " + item.offering.s("room")))
          .font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
      }
      Spacer()
      if item.cancelled { Text("Entfällt").font(UFTheme.font(10)) }
    }.padding(.vertical, 4)
  }
}


#if UNIFLOW_PREVIEWS
#Preview {
    NavigationStack {
        DashboardView()
    }
    .environmentObject(AppStore())
}

#endif
