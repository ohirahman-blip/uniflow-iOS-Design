import SwiftUI

struct CalendarView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var anchor = Dates.today
  @UFState private var mode = 7
  @UFState private var month = false
  @UFState private var focus = ""
  @Environment(\.accessibilityReduceMotion) var reduce
  var showAlternatives: Binding<Bool> {
    Binding(
      get: { store.workspace["calendarPreferences"].bool("showAlternatives", true) },
      set: { v in store.edit { $0["calendarPreferences"]["showAlternatives"] = .bool(v) } })
  }
  @UFState private var editor: EditorRequest?
  @UFState private var selected: Occurrence?
  @UFState private var adding = false
  @UFState private var filtering = false
  var modeKey: String { "uniflow-calendar-view-" + store.client.userID }
  func page(_ shift: Int) -> [String] {
    let end = max(Int(store.workspace["weekEndDay"].number), Dates.weekday(Dates.today), 4)
    let extra: [String: JSONValue] = [
      "mode": .string(mode == 7 ? "week" : mode == 2 ? "two" : "day"),
      "shift": .number(Double(shift)), "end": .number(Double(end)),
    ]
    let result = WebRules.call("days", date: anchor, extra: extra).array.map(\.string)
    return result.isEmpty ? [anchor] : result
  }
  var days: [String] { page(0) }
  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 0) {
        UFCalendarStrip(
          anchor: $anchor, expanded: $month, mode: $mode, selected: days[0], focus: focus)
      }.padding(.horizontal, 10).padding(.top, 0)
      CalendarTimeline(
        days: days, focus: focus, onSelect: { selected = $0 },
        shift: { n in
          let date = page(n)[0]
          withAnimation(reduce ? nil : UFTheme.ease) { anchor = date }
        }, create: { day, minute in add(.offering, day: day, minute: minute) })
    }
    .background(UFTheme.page)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .principal) {
        Menu {
          ForEach([1, 2, 7], id: \.self) { value in
            Button {
              withAnimation(reduce ? nil : UFTheme.ease) {
                month = false
                mode = value
              }
            } label: {
              let title = value == 7 ? "Woche" : value == 2 ? "2 Tage" : "Tag"
              if mode == value { Label(title, systemImage: "checkmark") }
              else { Text(title) }
            }
          }
        } label: {
          HStack(spacing: 5) {
            Text(mode == 7 ? "Woche" : mode == 2 ? "2 Tage" : "Tag")
              .font(.headline)
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
          }
          .foregroundStyle(.primary)
        }
        .accessibilityLabel("Kalenderansicht wechseln")
      }
      ToolbarItem(placement: .topBarLeading) {
        Button("Heute") { withAnimation(reduce ? nil : UFTheme.ease) { anchor = Dates.today } }
      }
      // Filter right-aligned but not at the far right
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          Button {
            focus = ""
          } label: {
            Label("Alle", systemImage: "line.3.horizontal.decrease.circle")
          }
          Button {
            // Beispiel: Nur Termine
          } label: {
            Label("Nur Termine", systemImage: "calendar")
          }
          Button {
            // Beispiel: Nur Aufgaben
          } label: {
            Label("Nur Aufgaben", systemImage: "checkmark.circle")
          }
        } label: {
          Image(systemName: "line.3.horizontal.decrease.circle")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.primary)
        }
      }
      // Plus at the far right
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          Button {
            add(.offering)
          } label: {
            Label("Veranstaltung", systemImage: "calendar.badge.plus")
          }
          Button {
            add(.task)
          } label: {
            Label("Aufgabe", systemImage: "checkmark.circle.badge.plus")
          }
          Button {
            add(.assessment)
          } label: {
            Label("Prüfung", systemImage: "graduationcap")
          }
        } label: {
          Image(systemName: "plus")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.black)
        }
      }
    }
    .sheet(item: $editor) { request in
      NavigationStack { RecordEditorView(request) }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    .sheet(item: $selected) { item in
      NavigationStack { EventDetailView(item: item) }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    .onChange(of: mode) { _, n in UserDefaults.standard.set(n, forKey: modeKey) }
    .onAppear {
      let saved = UserDefaults.standard.integer(forKey: modeKey)
      if [1, 2, 7].contains(saved) { mode = saved }
    }
    .onChange(of: store.workspace.activeSemesterID) { _, _ in
      focus = ""
      anchor = Dates.today
      month = false
    }
  }
  @UFState private var queued: String?
  func add(_ kind: EditorKind, day: String? = nil, minute: Int? = nil, homework: Bool = false) {
    var draft = RecordDefaults.make(kind, store.workspace)
    let anchor = day ?? self.anchor
    draft[kind == .task ? "dueDate" : "date"] = .string(anchor)
    if homework { draft["type"] = .string("homework") }
    if let minute {
      draft["from"] = .string(Dates.clock(minute))
      draft["to"] = .string(Dates.clock(min(1440, minute + 120)))
    }
    if !focus.isEmpty { draft["moduleId"] = .string(focus) }
    if draft.s("endDate") < anchor { draft["endDate"] = .string(anchor) }
    editor = EditorRequest(kind, draft)
  }
}
struct UFCalendarStrip: View {
  @EnvironmentObject var store: AppStore
  @Binding var anchor: String
  @Binding var expanded: Bool
  @Environment(\.accessibilityReduceMotion) var reduce
  @Binding var mode: Int
  let selected: String
  let focus: String
  @UFState private var browsing: String?
  @UFState private var forward = true
  @UFState private var entries: [Record] = []
  @UFState private var preview: Record?
  @UFState private var list = false
  var monthDate: String {
    browsing ?? (mode == 7 ? Dates.add(Dates.monday(selected), 3) : selected)
  }
  var byDay: [String: [Record]] {
    let all = store.workspace.records("assessments")
    return Dictionary(
      grouping: all.filter {
        $0.s("semesterId") == store.workspace.activeSemesterID
          && (focus.isEmpty || $0.s("moduleId") == focus) && CalendarEngine.selected($0, all: all)
      }, by: { $0.s("date") })
  }
  var dates: [String] {
    if !expanded { return (0..<7).map { Dates.add(Dates.monday(selected), $0) } }
    let first = String(monthDate.prefix(7)) + "-01"
    let start = Dates.monday(first)
    let cal = Dates.calendar
    let count = cal.range(of: .day, in: .month, for: Dates.date(first))!.count
    let rows = Int(ceil(Double(Dates.weekday(first) + count) / 7))
    return (0..<(rows * 7)).map { Dates.add(start, $0) }
  }
  var monthLabel: String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "de_DE")
    f.dateFormat = "MMM"
    return f.string(from: Dates.date(monthDate))
  }
  var body: some View {
    HStack(alignment: .top, spacing: 5) {
      Button {
        withAnimation(reduce ? nil : UFTheme.ease) { expanded.toggle() }
      } label: {
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 2) {
            Text(monthLabel).font(UFTheme.font(13, .semibold))
            Image(systemName: expanded ? "chevron.up" : "chevron.down")
              .font(.system(size: 8, weight: .semibold))
          }
          Text(String(monthDate.prefix(4))).font(UFTheme.font(10)).foregroundStyle(UFTheme.muted)
        }
        .frame(width: 49, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(expanded ? "Monatsübersicht schließen" : "Monatsübersicht öffnen")
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
            Text($0).font(UFTheme.font(11)).foregroundStyle(UFTheme.muted).frame(
              maxWidth: .infinity)
          }
        }.frame(height: 22)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0
        ) {
          let groups = byDay
          ForEach(dates, id: \.self) { day in
            let pressed =
              mode != 7 && (day == selected || (mode == 2 && day == Dates.add(selected, 1)))
            VStack(spacing: 0) {
              Button {
                withAnimation(reduce ? nil : UFTheme.ease) {
                  if mode == 7 { mode = 1 }
                  anchor = day
                  expanded = false
                }
              } label: {
                Text(String(Int(day.suffix(2)) ?? 1)).font(UFTheme.font(13))
                  .frame(width: 34, height: 34)
                  .modifier(CalendarDaySurface(selected: pressed, today: day == Dates.today))
                  .foregroundStyle(
                    pressed
                      ? UFTheme.text
                      : UFTheme.text.opacity(day.prefix(7) == monthDate.prefix(7) ? 1 : 0.45))
              }.accessibilityLabel(Dates.label(day)).accessibilityAddTraits(
                pressed ? .isSelected : [])
              if let items = groups[day] {
                Button {
                  if items.count == 1 {
                    preview = items[0]
                  } else {
                    entries = items
                    list = true
                  }
                } label: {
                  UFIcon("CalendarDays", 11).frame(width: 34, height: 18).contentShape(Rectangle())
                }
                .accessibilityLabel("\(items.count) Prüfungen oder Abgaben am " + Dates.label(day))
              }
            }.frame(maxWidth: .infinity).frame(height: 52, alignment: .top).buttonStyle(.plain)
          }
        }.id(expanded ? String(monthDate.prefix(7)) : Dates.monday(selected))
          .transition(reduce ? .identity : .opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
          .clipped()
      }
    }.onChange(of: expanded) { _, _ in browsing = nil }
      .sheet(item: $preview) { row in
        NavigationStack { AssessmentDetailView(id: row.id) }
          .presentationDetents([.medium, .large])
          .presentationDragIndicator(.visible)
      }
      .sheet(isPresented: $list) {
        NavigationStack {
          UFList {
            ForEach(entries) { row in
              NavigationLink {
                AssessmentDetailView(id: row.id)
              } label: {
                Text(row.s("title"))
              }
            }
          }.ufTitle("Prüfungen und Abgaben")
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
      }
      .gesture(
        DragGesture(minimumDistance: 40).onEnded { value in
          if abs(value.translation.height) > abs(value.translation.width) * 1.5 {
            withAnimation(reduce ? nil : UFTheme.ease) { expanded = value.translation.height > 0 }
            return
          }
          guard abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
          forward = value.translation.width < 0
          withAnimation(reduce ? nil : UFTheme.ease) {
            if expanded {
              let d = Dates.calendar.date(
                byAdding: .month, value: value.translation.width < 0 ? 1 : -1,
                to: Dates.date(monthDate))!
              browsing = Dates.iso(d)
            } else {
              anchor = Dates.add(anchor, value.translation.width < 0 ? 7 : -7)
            }
          }
        })
  }
}
struct CalendarTimeline: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.accessibilityReduceMotion) var reduce
  var days: [String], focus: String
  var onSelect: (Occurrence) -> Void
  var shift: (Int) -> Void
  var create: (String, Int) -> Void
  @UFState private var expanded: Occurrence?
  @UFState private var candidate: Occurrence?
  @UFState private var feedback: Occurrence?
  @UFState private var action: Occurrence?
  @UFState private var pendingMove: Occurrence?
  @UFState private var future = false
  @UFState private var both = false
  @UFState private var undo: [Record]?
  @UFState private var revision: JSONValue = .null
  @UFState private var translation: CGSize = .zero
  @UFState private var dragging: String?
  @UFState private var height: CGFloat = 180
  var scale: CGFloat { days.count > 2 ? 41 : 57 }
  var cut: CGFloat {
    guard let item = expanded else { return 24 * scale }
    return CGFloat(Dates.minutes(item.to)) * scale / 60
  }
  var gap: CGFloat { expanded == nil ? 0 : height + 24 }
  func y(_ minutes: Int) -> CGFloat {
    let v = CGFloat(minutes) / 60 * scale
    return v + (v >= cut - 0.01 ? gap : 0)
  }
  var body: some View {
    GeometryReader { geo in
      let width = (geo.size.width - 46) / CGFloat(max(1, days.count))
      ScrollViewReader { reader in
        ScrollView(.vertical) {
          ZStack(alignment: .topLeading) {
            ForEach(0..<12, id: \.self) { slot in
              HStack(spacing: 4) {
                Text(Dates.clock(slot * 120)).monospacedDigit().font(UFTheme.font(10))
                  .foregroundStyle(UFTheme.muted).frame(width: 42)
                Rectangle().fill(UFTheme.controlLine).frame(height: 0.5)
              }.offset(y: y(slot * 120)).id(slot)
            }
            HStack(spacing: 0) {
              Color.clear.frame(width: 46)
              ForEach(days, id: \.self) { day in
                column(day, width: width)
              }
            }
            UFScrollMemory(
              key: "plan-offset-" + store.client.userID + "-" + store.workspace.activeSemesterID,
              initial: scale * 7
            ).frame(width: 0, height: 0)
            if days.contains(Dates.today) {
              TimelineView(.periodic(from: .now, by: 30)) { tick in
                let minutes =
                  Calendar.current.component(.hour, from: tick.date) * 60
                  + Calendar.current.component(.minute, from: tick.date)
                Rectangle().fill(Color(hex: "#ff6259")).frame(height: 1).overlay(
                  alignment: .leading
                ) { Circle().fill(Color(hex: "#ff6259")).frame(width: 6, height: 6) }.offset(
                  y: y(minutes))
              }.allowsHitTesting(false)
            }
            if let item = expanded {
              VStack(spacing: 0) {
                Color.clear.frame(height: cut + 12).allowsHitTesting(false)
                expansion(item).background {
                  GeometryReader { m in
                    Color.clear.onChange(of: m.size.height, initial: true) { _, v in height = v }
                  }
                }.padding(.horizontal, 10).frame(width: geo.size.width).id(
                  "wallet"
                ).transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
              }
            }
          }.frame(width: geo.size.width, height: scale * 24 + gap + 14, alignment: .topLeading)
          // removed .padding(.top, 6)
            .animation(reduce ? nil : UFTheme.ease, value: gap)
        }
        .background(UFTheme.page)
        .onChange(of: expanded?.id) { _, id in
          if id != nil {
            Task { @MainActor in
              try? await Task.sleep(for: .milliseconds(160))
              if expanded?.id == id {
                withAnimation(reduce ? nil : UFTheme.ease) {
                  reader.scrollTo("wallet", anchor: .center)
                }
              }
            }
          }
        }
        .onChange(of: days) { _, _ in expanded = nil }
        .onChange(of: focus) { _, _ in expanded = nil }
        .onChange(of: store.workspace["lastUpdate"]) { _, _ in expanded = nil }

        .simultaneousGesture(
          DragGesture(minimumDistance: 25).onEnded { v in
            guard dragging == nil, pendingMove == nil,
              abs(v.translation.width) > max(45, abs(v.translation.height) * 1.5)
            else { return }
            shift(v.translation.width < 0 ? 1 : -1)
          })
      }
    }
    .overlay(alignment: .bottom) {
      if let undo, revision == store.workspace["lastUpdate"] {
        HStack {
          Text("Termin geändert")
          Spacer()
          Button("Rückgängig") {
            store.edit { $0.set("offerings", undo) }
            self.undo = nil
          }
        }.ufCard(radius: 16, padding: 14).padding(10).task(id: revision) {
          do {
            try await Task.sleep(for: .seconds(5))
            self.undo = nil
          } catch {}
        }
      }
    }
    .sheet(item: $feedback) { item in
      NavigationStack { LessonFeedbackView(item: item) }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    .sheet(item: $candidate) { _ in
      NavigationStack {
        Form {
          Section("Auswahl") {
            Picker("Auswahl", selection: $both) {
              Text("Ersetzen").tag(false)
              Text("Beide behalten").tag(true)
            }
            .pickerStyle(.segmented)
          }
          Section("Umfang") { scope }
          Section {
            if let item = expanded {
              Button("Übernehmen") {
                change {
                  CalendarEngine.choose(&$0, main: item, alternative: candidate!, future: future, keepBoth: both)
                }
                candidate = nil
              }
              .buttonStyle(.borderedProminent)
            }
          }
        }
        .navigationTitle("Gruppe auswählen")
        .navigationBarTitleDisplayMode(.inline)
      }
      .presentationDetents([.medium, .large])
      .presentationDragIndicator(.visible)
    }
    .sheet(item: $pendingMove) { _ in
      NavigationStack {
        Form {
          if let item = pendingMove {
            Section("Termin") {
              Text(Dates.label(item.date) + " · " + item.range)
            }
          }
          Section("Umfang") { scope }
          Section {
            Button("Verschieben") {
              if let source = expanded, let item = pendingMove {
                change {
                  CalendarEngine.change(&$0, item: source, date: item.date, from: item.from, to: item.unknownEnd ? "" : item.to, future: future)
                }
              }
              pendingMove = nil
            }
            .buttonStyle(.borderedProminent)
          }
        }
        .navigationTitle("Termin verschieben")
        .navigationBarTitleDisplayMode(.inline)
      }
      .presentationDetents([.medium, .large])
      .presentationDragIndicator(.visible)
    }
    .confirmationDialog(
      "Terminaktionen",
      isPresented: Binding(get: { action != nil }, set: { if !$0 { action = nil } }),
      titleVisibility: .visible
    ) {
      if let item = action {
        if item.offering["overrides"][item.origin].string("scope") == "single" {
          Button("Einmalige Auswahl zurücknehmen") {
            change { CalendarEngine.apply(&$0, item, "undo") }
            action = nil
          }
        }
        Button(item.cancelled ? "Termin wiederherstellen" : "Termin ausfallen lassen") {
          change { CalendarEngine.change(&$0, item: item, cancel: !item.cancelled, future: future) }
          action = nil
        }
        Button(item.inPlan ? "Besuch aussetzen" : "Wieder in den Plan aufnehmen") {
          change { CalendarEngine.change(&$0, item: item, selected: !item.inPlan, future: future) }
          action = nil
        }
        Button("Abbrechen", role: .cancel) { action = nil }
      }
    }
  }
  var scope: some View {
    UFChoice(
      "Umfang", selection: $future,
      options: [(false, "Nur diesen Termin"), (true, "Ab diesem Termin")])
  }
  func change(_ edit: (inout Workspace) -> Void) {
    undo = store.workspace.records("offerings")
    store.edit(edit)
    revision = store.workspace["lastUpdate"]
    expanded = nil
  }
  func column(_ day: String, width: CGFloat) -> some View {
    let items = CalendarEngine.visible(day, workspace: store.workspace, focus: focus)
    let lanes = CalendarLanes.arrange(items)
    return ZStack(alignment: .topLeading) {
      Rectangle().fill(UFTheme.line).frame(width: 0.5)
      ForEach(0..<12, id: \.self) { i in
        Color.clear.frame(width: width, height: scale * 2).contentShape(Rectangle()).offset(
          y: y(i * 120)
        )
        .onTapGesture { if expanded != nil { expanded = nil } else { create(day, i * 120) } }
      }
      ForEach(lanes) { lane in
        let item = lane.item
        let laneWidth = (width - 4) / CGFloat(lane.count)
        let h = max(15, CGFloat(Dates.minutes(item.to) - Dates.minutes(item.from)) * scale / 60 - 3)
        let top = CGFloat(Dates.minutes(item.from)) * scale / 60
        let crosses = top < cut && CGFloat(Dates.minutes(item.to)) * scale / 60 > cut
        let active = dragging == item.id
        course(item, compact: days.count > 2 || lane.count > 1)
          .frame(
            width: max(1, laneWidth - 3), height: h + (crosses ? gap : 0), alignment: .topLeading
          )
          .background {
            RoundedRectangle(cornerRadius: 12)
              .fill(UFTheme.surface)
              .overlay {
                RoundedRectangle(cornerRadius: 12)
                  .fill(Color(hex: store.workspace.module(item.offering.s("moduleId")).s("color")).opacity(0.13))
              }
              .overlay(alignment: .leading) {
                let color = store.workspace.module(item.offering.s("moduleId")).s("color")
                if !color.isEmpty {
                  Capsule().fill(Color(hex: color)).frame(width: 2)
                    .padding(.vertical, 5)
                }
              }
          }
          .clipShape(RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
          .opacity(item.cancelled ? 0.4 : item.inPlan ? 1 : 0.45)
          .overlay {
            if expanded?.id == item.id { RoundedRectangle(cornerRadius: 12).stroke(UFTheme.muted) }
          }
          .mask {
            if crosses {
              VStack(spacing: 0) {
                Rectangle().frame(height: max(0, cut - top))
                Color.clear.frame(height: gap)
                Rectangle()
              }
            } else {
              Rectangle()
            }
          }
          .offset(x: CGFloat(lane.lane) * laneWidth + 3, y: y(Dates.minutes(item.from)))
          .offset(active ? translation : .zero).zIndex(active ? 3 : 1)
          .onTapGesture {
            withAnimation(reduce ? nil : UFTheme.ease) {
              expanded = expanded?.id == item.id ? nil : item
            }
          }
          .simultaneousGesture(move(item, width: width))
      }
    }.frame(width: width, height: scale * 24 + gap, alignment: .topLeading)
  }
  func move(_ item: Occurrence, width: CGFloat) -> some Gesture {
    LongPressGesture(minimumDuration: 0.38).sequenced(before: DragGesture(minimumDistance: 0))
      .onChanged { phase in
        if case .second(true, let drag) = phase {
          dragging = item.id
          translation = drag?.translation ?? .zero
        }
      }.onEnded { phase in
        defer {
          dragging = nil
          translation = .zero
        }
        guard case .second(true, let v) = phase else { return }
        future = false
        guard let v, hypot(v.translation.width, v.translation.height) > 10 else {
          action = item
          return
        }
        let i = days.firstIndex(of: item.date) ?? 0
        let index = max(0, min(days.count - 1, i + Int((v.translation.width / width).rounded())))
        let length = Dates.minutes(item.to) - Dates.minutes(item.from)
        let start = max(
          0,
          min(
            1440 - max(1, length),
            Dates.minutes(item.from) + Int((v.translation.height * 4 / scale).rounded()) * 15))
        var next = item
        next.date = days[index]
        next.from = Dates.clock(start)
        next.to = Dates.clock(start + length)
        expanded = item
        pendingMove = next
      }
  }
  func course(_ item: Occurrence, compact: Bool) -> some View {
    let module = store.workspace.module(item.offering.s("moduleId"))
    return VStack(alignment: .leading, spacing: 3) {
      Text(compact && !module.s("shortName").isEmpty ? module.s("shortName") : item.offering.name)
        .lineLimit(compact ? 1 : 2).strikethrough(item.cancelled)
      Text(days.count > 2 ? item.from : item.range).font(UFTheme.font(10)).lineLimit(1)
      if !compact && !item.offering.s("room").isEmpty { Text(item.offering.s("room")).lineLimit(1) }
      if item.cancelled { Text("Entfällt") }
    }.font(UFTheme.font(compact ? 10 : 12)).foregroundStyle(UFTheme.text)
      .padding(compact ? 5 : 8).frame(
        maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
  func expansion(_ item: Occurrence) -> some View {
    let alternatives = CalendarEngine.alternatives(item, workspace: store.workspace)
    return VStack(alignment: .leading, spacing: 10) {
      HStack {
        EventRow(item: item)
        Spacer()
        Button {
          onSelect(item)
        } label: {
          UFIcon("Settings2", 17).padding(8)
        }.accessibilityLabel("Bearbeiten")
        Button {
          expanded = nil
        } label: {
          UFIcon("X", 17).padding(8)
        }.accessibilityLabel("Schließen")
      }
      HStack {
        Button("Terminaktionen") {
          future = false
          action = item
        }.buttonStyle(UFButtonStyle())
        if !item.offering.s("moduleId").isEmpty && item.date <= Dates.today
          && item.offering.s("category") != "Freies Lernen"
        {
          Button("Check-in") { feedback = item }.buttonStyle(UFButtonStyle())
        }
      }
      if !alternatives.isEmpty {
        Text("Alternativen").font(UFTheme.font(14))
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
          ForEach(alternatives) { alt in
            Button {
              candidate = alt
              future = false
              both = false
            } label: {
              VStack(alignment: .leading, spacing: 6) {
                Text(alt.offering.name).lineLimit(2)
                Text(Dates.label(alt.date, short: true)).font(UFTheme.font(11))
                Text(alt.range).font(UFTheme.font(11))
                Text(alt.offering.s("room")).lineLimit(1)
              }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(
                UFTheme.control, in: RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain)
          }
        }
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .modifier(CalendarGlassPanel())
  }
}

// Use native glass where available and keep older iOS versions readable.
private struct CalendarDaySurface: ViewModifier {
  let selected: Bool
  let today: Bool
  @ViewBuilder func body(content: Content) -> some View {
    if selected {
      if #available(iOS 26.0, *) {
        content.glassEffect(.regular.tint(UFTheme.selected.opacity(0.5)), in: .circle)
      } else {
        content.background(UFTheme.selected, in: Circle())
      }
    } else {
      content.background(today ? UFTheme.hover : .clear, in: Circle())
    }
  }
}

private struct CalendarGlassPanel: ViewModifier {
  @ViewBuilder func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content.glassEffect(.regular, in: .rect(cornerRadius: 22))
    } else {
      content.background(UFTheme.surface, in: RoundedRectangle(cornerRadius: 22))
    }
  }
}

struct UFScrollMemory: UIViewRepresentable {
  let key: String, initial: CGFloat
  final class Marker: UIView {
    weak var scroll: UIScrollView?
    var key = ""
    func save() {
      if let scroll, !key.isEmpty {
        UserDefaults.standard.set(max(0, scroll.contentOffset.y), forKey: key)
      }
    }
  }
  func makeUIView(context: Context) -> Marker { Marker() }
  func updateUIView(_ ui: Marker, context: Context) {
    guard key != ui.key else { return }
    ui.save()
    ui.key = key
    DispatchQueue.main.async {
      var parent = ui.superview
      while let view = parent, !(view is UIScrollView) { parent = view.superview }
      guard let scroll = parent as? UIScrollView, ui.key == key else { return }
      ui.scroll = scroll
      let y = UserDefaults.standard.object(forKey: key) as? Double ?? initial
      scroll.setContentOffset(
        CGPoint(x: 0, y: min(y, max(0, scroll.contentSize.height - scroll.bounds.height))),
        animated: false)
    }
  }
  static func dismantleUIView(_ ui: Marker, coordinator: ()) { ui.save() }
}
#Preview {
    NavigationStack {
        CalendarView()
    }
    .environmentObject(AppStore())
}

