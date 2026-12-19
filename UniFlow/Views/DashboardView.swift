import SwiftUI

struct DashboardView: View {
  @Environment(\.accessibilityReduceMotion) var reduce
  @EnvironmentObject var store: AppStore
  @UFState private var editor: EditorRequest?
  @UFState private var feedback: Occurrence?
  @UFState private var plan = StudyPlan()
  @UFState private var showingAttendance = false
  @UFState private var showingUnderstanding = false
  @UFState private var response = ""
  @UFState private var liveSequence = 0
  @UFState private var clock = Date()
  @UFState private var headerHidden = false
  var w: Workspace { store.workspace }
  var currentMinute: Int {
    let c = Calendar.current.dateComponents([.hour, .minute], from: clock)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
  }
  var active: Occurrence? {
    CalendarEngine.on(Dates.today, workspace: w).first {
      $0.teaching && !$0.unknownEnd && Dates.minutes($0.from) <= currentMinute
        && Dates.minutes($0.to) > currentMinute
    }
  }
  var next: Occurrence? {
    for offset in 0...60 {
      if let item = CalendarEngine.on(Dates.add(Dates.today, offset), workspace: w).first(where: {
        $0.teaching && (offset > 0 || (!$0.unknownEnd && Dates.minutes($0.from) > currentMinute))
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
          GeometryReader { geo in
            Color.clear.preference(
              key: UFHeadings.self, value: ["top": geo.frame(in: .named("dashboard")).minY])
          }.frame(height: 0)
          UFPageHeading(
            title: Dates.label(Dates.today).replacingOccurrences(
              of: " \(Calendar.current.component(.year, from: clock))", with: "")
          ).opacity(headerHidden ? 0 : 1).allowsHitTesting(!headerHidden).accessibilityHidden(
            headerHidden
          ).animation(reduce ? nil : .easeOut(duration: 0.18), value: headerHidden)
          if w["studyTimer"] != .null { StudyTimerView().ufCard(radius: 22).padding(.bottom, 20) }
          UFWeekSummaryView().padding(.bottom, 20)
          if let item = active { liveCheckin(item).padding(.bottom, 20) }
          nextEvent
          learningRoute.padding(.top, 26).padding(.bottom, 28)
          tasks

        }.frame(maxWidth: 920, alignment: .leading)
          .padding(.horizontal, max(18, min(56, geometry.size.width * 0.05)))
          .padding(.top, 18).padding(.bottom, 24).frame(maxWidth: .infinity)
      }.coordinateSpace(name: "dashboard").onPreferenceChange(UFHeadings.self) {
        headerHidden = ($0["top"] ?? 0) < -6
      }
      .refreshable { await store.foreground() }
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar)
      .ufSheet(item: $editor) { RecordEditorView($0) }
      .ufSheet(item: $feedback) { item in NavigationStack { LessonFeedbackView(item: item) } }
      .task(id: w["lastUpdate"]) {
        let snapshot = w
        plan = await Task.detached { StudyPlanner.build(snapshot) }.value
      }
      .task {
        while !Task.isCancelled {
          do {
            try await Task.sleep(for: .seconds(30))
            clock = Date()
          } catch { return }
        }
      }
      .onChange(of: active?.id) { _, _ in
        showingAttendance = false
        showingUnderstanding = false
        response = ""
        liveSequence += 1
      }
      .task(id: liveSequence) {
        guard liveSequence > 0 else { return }
        do { try await Task.sleep(for: .seconds(3)) } catch { return }
        withAnimation(reduce ? nil : UFTheme.ease) {
          showingAttendance = false
          showingUnderstanding = false
          response = ""
        }
      }
  }
  @ViewBuilder var nextEvent: some View {
    if let item = next {
      NavigationLink {
        ModuleDetailView(moduleID: item.offering.s("moduleId"))
      } label: {
        nextEventContent(item)
      }.buttonStyle(.plain)
    } else {
      nextEventContent(nil)
    }
  }
  func nextEventContent(_ item: Occurrence?) -> some View {
    HStack(alignment: .center, spacing: 18) {
      UFIcon("calendar", 25).foregroundStyle(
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
          withAnimation(reduce ? nil : UFTheme.ease) {
            response = ""
            liveSequence += 1
            showingAttendance.toggle()
            showingUnderstanding = false
          }
        } label: {
          Label {
            Text("Besuch eintragen")
          } icon: {
            UFIcon("checkmark", 17)
          }.frame(
            maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(UFButtonStyle())
        Button {
          withAnimation(reduce ? nil : UFTheme.ease) {
            response = ""
            liveSequence += 1
            showingUnderstanding.toggle()
            showingAttendance = false
          }
        } label: {
          Label {
            Text("Verständnis eintragen")
          } icon: {
            UFIcon("book.closed", 17)
          }.frame(
            maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(UFButtonStyle())
      }
      if showingAttendance {
        Button {
          liveSave(item, rating: nil)
          response = "Ich bin da"
          liveSequence += 1
          withAnimation(reduce ? nil : UFTheme.ease) { showingAttendance = false }
        } label: {
          Label {
            Text("Ich bin da")
          } icon: {
            UFIcon("checkmark", 17)
          }.frame(maxWidth: .infinity)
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
              response = choice.1
              liveSequence += 1
              withAnimation(reduce ? nil : UFTheme.ease) { showingUnderstanding = false }
            }.frame(maxWidth: .infinity).buttonStyle(UFButtonStyle())
          }
        }.padding(.top, 10).transition(.opacity)
      }
      if !response.isEmpty {
        HStack {
          UFIcon("Check", 13)
          Text(response)
        }.foregroundStyle(Color(hex: w.module(item.offering.s("moduleId")).s("color"))).padding(
          .top, 10
        ).transition(.opacity)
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
    let ids = blocks.map(\.moduleID).reduce(into: [String]()) {
      if !$0.contains($1) { $0.append($1) }
    }
    return VStack(alignment: .leading, spacing: 0) {
      UFSectionHeading("Täglicher Lernplan", icon: "book.closed") {
        if !blocks.isEmpty {
          Text("\(blocks.reduce(0) { $0 + $1.minutes }) Min. offen").font(UFTheme.font(11))
            .foregroundStyle(UFTheme.muted)
        }
      }
      if ids.isEmpty && finished.isEmpty {
        HStack(spacing: 12) {
          UFIcon("checkmark", 17).frame(width: 34, height: 34)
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
            ForEach(pending.filter { $0.s("moduleId") == id && linked($0) }) { task in
              Button {
                store.toggleTask(task)
              } label: {
                HStack {
                  Circle().stroke(UFTheme.muted).frame(width: 16, height: 16)
                  Text(task.s("title"))
                  Spacer()
                  Text("+\(Int(task.n("points",20)))")
                }.ufCard(radius: 14, padding: 12)
              }.buttonStyle(.plain).padding(.leading, 42)
            }
          }
        }
      }
      ForEach(finished) { bundle in
        NavigationLink {
          SessionHistoryView(moduleID: bundle.s("moduleId"))
        } label: {
          HStack {
            UFIcon("Check", 16)
            Text(w.module(bundle.s("moduleId")).name)
            Spacer()
            Text("\(Int(bundle.n("minutes"))) Min. · erledigt")
          }.ufCard(radius: 16, padding: 12)
        }.buttonStyle(.plain).padding(.top, 8)
      }
      NavigationLink {
        StudyPlanView()
      } label: {
        Text("Lernplan öffnen").font(UFTheme.font(11)).foregroundStyle(UFTheme.muted).padding(
          .top, 12)
      }.buttonStyle(.plain)
    }
  }
  var finished: [Record] {
    plan.completed.filter { $0.string("date") == Dates.today }.map { Record(raw: $0) }
  }
  var pending: [Record] {
    w.records("studyTasks").filter { $0.s("completedAt").isEmpty }.sorted { a, b in
      let x = a.s("dueDate")
      let y = b.s("dueDate")
      return (x.isEmpty ? "9999" : x, a.s("createdAt")) < (y.isEmpty ? "9999" : y, b.s("createdAt"))
    }
  }
  func linked(_ task: Record) -> Bool {
    (task.s("dueDate").isEmpty || task.s("dueDate") == Dates.today)
      && plan.blocks.contains { $0.date == Dates.today && $0.moduleID == task.s("moduleId") }
  }
  var tasks: some View {
    let pending = self.pending.filter { !linked($0) }
    let today = pending.filter { $0.s("dueDate") == Dates.today }
    let scope = Array((today.isEmpty ? pending : today).prefix(5))
    return VStack(alignment: .leading, spacing: 0) {
      UFSectionHeading(
        today.isEmpty ? "Offene Aufgaben" : "Heute fällig", icon: "list.bullet.clipboard"
      ) {
        Button {
          editor = EditorRequest(.task, RecordDefaults.make(.task, w))
        } label: {
          Label {
            Text("Aufgabe")
          } icon: {
            UFIcon("plus", 17)
          }.font(UFTheme.font(12))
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
              UFIcon("trash", 14).foregroundStyle(UFTheme.muted)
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
