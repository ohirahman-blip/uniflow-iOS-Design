import SwiftUI

struct CalendarView: View {
  @EnvironmentObject var store: AppStore
  @State private var anchor = Dates.today
  @State private var mode = 7
  @State private var month = false
  @State private var focus = ""
  @State private var showAlternatives = false
  @State private var editor: EditorRequest?
  @State private var selected: Occurrence?
  var days: [String] {
    let base = mode == 7 ? Dates.monday(anchor) : anchor
    let count =
      mode == 7
      ? max(
        5, min(7, max(Int(store.workspace["weekEndDay"].number), Dates.weekday(Dates.today)) + 1))
      : mode
    return (0..<count).map { Dates.add(base, $0) }
  }
  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 10) {
        HStack(spacing: 8) {
          HStack(spacing: 0) {
            ForEach([(1, "Tag"), (2, "2 Tage"), (7, "Woche")], id: \.0) { value, title in
              Button {
                withAnimation(UFTheme.ease) { mode = value }
              } label: {
                Text(title).font(UFTheme.font(11)).frame(minWidth: 42, minHeight: 34).padding(
                  .horizontal, 4
                ).background(mode == value ? UFTheme.hover : .clear, in: Capsule()).foregroundStyle(
                  mode == value ? UFTheme.text : UFTheme.muted)
              }.buttonStyle(.plain)
            }
          }.padding(3).background(UFTheme.strong, in: Capsule())
          Spacer(minLength: 0)
          Button("Heute") { withAnimation(UFTheme.ease) { anchor = Dates.today } }.font(
            UFTheme.font(12)
          ).buttonStyle(.plain)
          Menu {
            Button("Veranstaltung") { add(.offering) }
            Button("Prüfung / Hausaufgabe") { add(.assessment) }
            Button("Aufgabe") { add(.task) }
          } label: {
            Image(systemName: "plus").font(.system(size: 18)).frame(width: 36, height: 36)
          }
          Menu {
            Picker("Modul", selection: $focus) {
              Text("Alle Module").tag("")
              ForEach(store.workspace.modules) { Text($0.name).tag($0.id) }
            }
            Toggle("Alternativen anzeigen", isOn: $showAlternatives)
            Picker(
              "Semester",
              selection: Binding(
                get: { store.workspace.activeSemesterID },
                set: { store.setValue("activeSemesterId", .string($0)) })
            ) {
              ForEach(
                store.workspace.records("semesters").filter {
                  $0.s("degreeId") == store.workspace.activeDegreeID
                }
              ) { Text($0.name).tag($0.id) }
            }
          } label: {
            Image(systemName: "line.3.horizontal.decrease").font(.system(size: 16)).frame(
              width: 30, height: 36)
          }
        }
        UFCalendarStrip(anchor: $anchor, expanded: $month)
        Button {
          withAnimation(UFTheme.ease) { month.toggle() }
        } label: {
          Capsule().fill(UFTheme.muted.opacity(0.45)).frame(width: 34, height: 3).frame(
            maxWidth: .infinity
          ).frame(height: 18)
        }.buttonStyle(.plain).accessibilityLabel(month ? "Monat einklappen" : "Monat aufklappen")
      }.padding(.horizontal, 14).padding(.top, UFTheme.pageTop).background(UFTheme.page)
      CalendarTimeline(days: days, focus: focus, showAlternatives: showAlternatives) {
        selected = $0
      }
    }.background(UFTheme.page).toolbar(.hidden, for: .navigationBar)
      .sheet(item: $editor) { RecordEditorView($0) }
      .sheet(item: $selected) { item in NavigationStack { EventDetailView(item: item) } }
      .onAppear {
        showAlternatives = store.workspace["calendarPreferences"].bool("showAlternatives")
      }
      .onChange(of: showAlternatives) { _, value in
        store.edit { $0["calendarPreferences"]["showAlternatives"] = .bool(value) }
      }
  }
  func add(_ kind: EditorKind) {
    var draft = RecordDefaults.make(kind, store.workspace)
    draft["date"] = .string(anchor)
    if draft.s("endDate") < anchor { draft["endDate"] = .string(anchor) }
    editor = EditorRequest(kind, draft)
  }
}
struct UFCalendarStrip: View {
  @Binding var anchor: String
  @Binding var expanded: Bool
  var dates: [String] {
    if !expanded { return (0..<7).map { Dates.add(Dates.monday(anchor), $0) } }
    let first = String(anchor.prefix(7)) + "-01"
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
    return f.string(from: Dates.date(anchor))
  }
  var body: some View {
    HStack(alignment: .top, spacing: 5) {
      VStack(alignment: .leading, spacing: 4) {
        Text(monthLabel).font(UFTheme.font(13, .semibold))
        Text(String(anchor.prefix(4))).font(UFTheme.font(10)).foregroundStyle(UFTheme.muted)
      }.frame(width: 42, alignment: .leading).padding(.top, 4).onTapGesture {
        withAnimation(UFTheme.ease) { expanded.toggle() }
      }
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
          ForEach(dates, id: \.self) { day in
            Button {
              withAnimation(UFTheme.ease) { anchor = day }
            } label: {
              Text(String(Int(day.suffix(2)) ?? 1)).font(
                UFTheme.font(13, day == anchor ? .bold : .medium)
              ).frame(width: 34, height: 34).background(
                day == anchor ? Color(hex: "#cccccc") : day == Dates.today ? UFTheme.hover : .clear,
                in: Circle()
              ).foregroundStyle(
                day == anchor
                  ? Color(hex: "#353535")
                  : UFTheme.text.opacity(day.prefix(7) == anchor.prefix(7) ? 1 : 0.45)
              ).frame(maxWidth: .infinity).frame(height: 52, alignment: .top)
            }.buttonStyle(.plain)
          }
        }
      }
    }.gesture(
      DragGesture(minimumDistance: 40).onEnded { value in
        guard abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
        withAnimation(UFTheme.ease) {
          if expanded {
            let d = Dates.calendar.date(
              byAdding: .month, value: value.translation.width < 0 ? 1 : -1, to: Dates.date(anchor))!
            anchor = Dates.iso(d)
          } else {
            anchor = Dates.add(anchor, value.translation.width < 0 ? 7 : -7)
          }
        }
      })
  }
}
struct CalendarTimeline: View {
  @EnvironmentObject var store: AppStore
  var days: [String]
  var focus: String
  var showAlternatives: Bool
  var onSelect: (Occurrence) -> Void
  var hourHeight: CGFloat { days.count > 2 ? 41 : 57 }
  var body: some View {
    GeometryReader { geo in
      let width = max(18, (geo.size.width - 47) / CGFloat(days.count))
      ScrollView([.horizontal, .vertical]) {
        HStack(alignment: .top, spacing: 0) {
          VStack(spacing: 0) {
            Color.clear.frame(height: 58)
            ForEach(0..<24) { hour in
              Text(String(format: "%02d", hour)).font(.caption2.monospacedDigit()).foregroundStyle(
                .secondary
              ).frame(width: 42, height: hourHeight, alignment: .topTrailing).padding(.trailing, 5)
            }
          }
          ForEach(days, id: \.self) { day in
            VStack(spacing: 0) {
              VStack(spacing: 4) {
                Text(Dates.label(day, short: true)).font(
                  UFTheme.font(days.count > 2 ? 10 : 12, .semibold)
                ).foregroundStyle(
                  day == Dates.today ? Color.uniFlow : Color.primary)
                ForEach(assessments(day)) { a in
                  Text(a.s("title")).font(UFTheme.font(10)).lineLimit(1).foregroundStyle(.orange)
                }
              }.frame(width: width, height: 58)
              ZStack(alignment: .topLeading) {
                ForEach(0..<24) { hour in
                  Rectangle().fill(.secondary.opacity(0.13)).frame(height: 0.5).offset(
                    y: CGFloat(hour) * hourHeight)
                }
                let items = CalendarEngine.on(
                  day, workspace: store.workspace, all: showAlternatives, cancelled: true
                ).filter { focus.isEmpty || $0.offering.s("moduleId") == focus }
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                  let peers = items.filter {
                    Dates.minutes($0.from) < Dates.minutes(item.to)
                      && Dates.minutes($0.to) > Dates.minutes(item.from)
                  }
                  let lane = peers.firstIndex { $0.id == item.id } ?? 0
                  let laneWidth = (width - 6) / CGFloat(max(1, peers.count))
                  Button {
                    onSelect(item)
                  } label: {
                    VStack(alignment: .leading, spacing: 3) {
                      Text(item.offering.name).font(
                        UFTheme.font(days.count > 2 ? 10 : 12, .semibold)
                      ).lineLimit(2)
                      Text(item.range).font(.system(size: 10))
                      if !item.offering.s("room").isEmpty {
                        Text(item.offering.s("room")).font(.system(size: 10))
                      }
                      if item.cancelled { Text("Entfällt").font(UFTheme.font(10)) }
                      Spacer(minLength: 0)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                      .padding(6).background(
                        UFTheme.adaptive("#171719", "#f0f0f2").opacity(
                          item.cancelled ? 0.3 : item.offering.b("selected", true) ? 1 : 0.4),
                        in: RoundedRectangle(cornerRadius: 12)
                      )
                      .foregroundStyle(
                        Color(hex: store.workspace.module(item.offering.s("moduleId")).s("color")))
                  }
                  .buttonStyle(.plain).frame(
                    width: max(2, laneWidth - 3),
                    height: max(
                      2,
                      CGFloat(Dates.minutes(item.to) - Dates.minutes(item.from)) / 60 * hourHeight
                        - 3)
                  ).offset(
                    x: CGFloat(lane) * laneWidth + 3,
                    y: CGFloat(Dates.minutes(item.from)) / 60 * hourHeight)
                }
              }.frame(width: width, height: hourHeight * 24).overlay(alignment: .leading) {
                Rectangle().fill(.secondary.opacity(0.12)).frame(width: 0.5)
              }
            }
          }
        }
      }.defaultScrollAnchor(.top)
    }
  }
  func assessments(_ day: String) -> [Record] {
    let all = store.workspace.records("assessments")
    return all.filter {
      $0.s("date") == day && (focus.isEmpty || $0.s("moduleId") == focus)
        && CalendarEngine.selected($0, all: all)
    }
  }
}
