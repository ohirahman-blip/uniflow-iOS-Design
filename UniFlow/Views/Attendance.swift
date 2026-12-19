import SwiftUI

extension Occurrence {
  var teaching: Bool {
    let category = offering.s("category").lowercased()
    return category != "freies lernen"
      && !["klausur", "prüfung", "exam", "hausaufgabe", "abgabe", "deadline"].contains(where: {
        category.contains($0)
      })
  }
}
struct AttendanceDay: Identifiable {
  let id: String
  var events: Int = 0, attended: Int = 0
  var free: Bool { events == 0 }
  var complete: Bool { attended > 0 && id <= Dates.today }
  var label: String { free ? "frei" : complete ? "besucht" : "nicht besucht" }
  static func range(_ w: Workspace, start: String, count: Int) -> [Self] {
    let keys = Set(
      w.records("learningCheckins").filter { $0.b("attended", $0.s("rating") != "absent") }.map(
        \.id))
    return (0..<count).map { i in
      let date = Dates.add(start, i)
      let events = CalendarEngine.on(date, workspace: w).filter(\.teaching)
      return Self(
        id: date, events: events.count,
        attended: events.filter { keys.contains($0.lessonKey) }.count)
    }
  }
}
struct UFWeekSummaryView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var show = false
  var body: some View {
    let days = AttendanceDay.range(store.workspace, start: Dates.monday(Dates.today), count: 7)
    let college = days.filter { !$0.free && $0.id <= Dates.today }
    Button {
      show = true
    } label: {
      VStack(spacing: 14) {
        HStack {
          Text("Deine Woche").font(UFTheme.font(12))
          Spacer()
          Text(
            college.isEmpty
              ? "Bisher keine Uni-Termine"
              : "\(college.filter(\.complete).count) von \(college.count) Uni-Tagen"
          )
          .font(UFTheme.font(11)).foregroundStyle(UFTheme.muted)
        }
        HStack(alignment: .top, spacing: 2) {
          ForEach(days) { day in
            VStack(spacing: 6) {
              Text(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][Dates.weekday(day.id)]).font(
                UFTheme.font(10))
              Circle().fill(day.complete ? UFTheme.text : UFTheme.control)
                .overlay {
                  if day.free || day.complete {
                    UFIcon("Check", 14).foregroundStyle(day.complete ? UFTheme.page : UFTheme.muted)
                  }
                }
                .overlay {
                  if day.id == Dates.today { Circle().stroke(UFTheme.muted, lineWidth: 1) }
                }
                .frame(width: 30, height: 30)
              Text(day.label).font(UFTheme.font(9)).foregroundStyle(UFTheme.muted)
                .multilineTextAlignment(.center).lineLimit(2)
            }.frame(maxWidth: .infinity)
          }
        }
      }.ufCard(radius: 20, padding: 14)
    }.buttonStyle(.plain).accessibilityLabel("Gesamte Anwesenheit öffnen")
      .fullScreenCover(isPresented: $show) { UFAttendance() }
  }
}
struct UFAttendance: View {
  @EnvironmentObject var store: AppStore
  @UFState var selected: Occurrence?
  var starts: [String] {
    let first = store.workspace.semester?.s("start") ?? Dates.add(Dates.today, -90)
    let end = store.workspace.semester?.s("end") ?? Dates.add(Dates.today, 90)
    let base = Dates.date(String(first.prefix(7)) + "-01")
    return (0..<18).compactMap {
      Dates.calendar.date(byAdding: .month, value: $0, to: base).map(Dates.iso)
    }.filter { $0 <= end }
  }
  var body: some View {
    VStack {
      UFPanelHeading(title: "Anwesenheit im Semester")
      ScrollView {
        LazyVStack(spacing: 18) {
          ForEach(starts, id: \.self) { start in
            UFAttendanceMonth(start: start, selected: $selected)
          }
        }
      }
    }.padding(16).background(UFTheme.page).foregroundStyle(UFTheme.text)
      .ufSheet(item: $selected) { item in NavigationStack { LessonFeedbackView(item: item) } }
  }
}
struct UFAttendanceMonth: View {
  @EnvironmentObject var store: AppStore
  let start: String
  @Binding var selected: Occurrence?
  @UFState var days: [AttendanceDay] = []
  @UFState var open = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(Dates.date(start), format: .dateTime.month(.wide).year()).font(UFTheme.font(16))
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
        ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
          Text($0).font(UFTheme.font(10))
        }
        ForEach(0..<Dates.weekday(start), id: \.self) { _ in Color.clear.frame(height: 32) }
        ForEach(days) { day in
          Button {
            open = open == day.id ? "" : day.id
          } label: {
            Text(String(Int(day.id.suffix(2)) ?? 1)).font(UFTheme.font(12)).frame(
              width: 32, height: 32
            )
            .foregroundStyle(day.complete ? UFTheme.page : UFTheme.text)
            .background(
              day.complete ? UFTheme.text : day.free ? .clear : UFTheme.hover, in: Circle()
            )
            .opacity(day.id > Dates.today ? 0.45 : 1)
          }.disabled(day.free || day.id > Dates.today)
        }
      }
      if !open.isEmpty {
        ForEach(CalendarEngine.on(open, workspace: store.workspace).filter(\.teaching)) { item in
          Button {
            selected = item
          } label: {
            EventRow(item: item)
          }.buttonStyle(.plain)
        }
      }
    }.ufCard(radius: 16, padding: 14).task(id: store.workspace["lastUpdate"]) {
      let snapshot = store.workspace
      let count = Dates.calendar.range(of: .day, in: .month, for: Dates.date(start))?.count ?? 0
      days = await Task.detached { AttendanceDay.range(snapshot, start: start, count: count) }.value
    }
  }
}
