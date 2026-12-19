import SwiftUI

struct UFTimeline: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.accessibilityReduceMotion) var reduce
  let moduleID: String
  @UFState private var plan = false
  @UFState private var requested = false
  @UFState private var alpha = 1.0
  @UFState private var rows: [JSONValue] = []
  var w: Workspace { store.workspace }
  var exams: [Record] {
    let all = w.records("assessments")
    return all.filter {
      $0.s("semesterId") == w.activeSemesterID && $0.s("type") == "exam"
        && CalendarEngine.selected($0, all: all)
    }.sorted { $0.s("date") < $1.s("date") }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Dein Semester im Blick").font(UFTheme.font(18))
      HStack(spacing: 4) {
        ForEach([false, true], id: \.self) { option in
          Button {
            requested = option
          } label: {
            Text(option ? "Lernplan" : "Prüfungen").frame(maxWidth: .infinity, minHeight: 34)
              .background(requested == option ? UFTheme.hover : .clear, in: Capsule())
          }.buttonStyle(.plain)
        }
      }.padding(3).background(UFTheme.strong, in: Capsule())
      Group {
        if plan {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in day(row) }
            NavigationLink {
              StudyPlanView(moduleID: moduleID)
            } label: {
              Text("Lernplan bearbeiten").padding(.vertical, 14)
            }
          }
        } else {
          Text("Prüfungen im Vergleich zu deinen anderen Modulen").font(UFTheme.font(11))
            .foregroundStyle(UFTheme.muted)
          if let semester = w.semester, exams.contains(where: { $0.s("moduleId") == moduleID }) {
            UFExamRail(semester: semester, moduleID: moduleID, exams: exams)
          } else {
            Text("Noch keine Prüfung für dieses Modul.").foregroundStyle(UFTheme.muted)
          }
        }
      }.opacity(alpha)
    }.task(id: requested) {
      if requested != plan && !reduce {
        withAnimation(.easeIn(duration: 0.14)) { alpha = 0 }
        do { try await Task.sleep(for: .milliseconds(140)) } catch { return }
      }
      plan = requested
      withAnimation(reduce ? nil : .easeOut(duration: 0.22)) { alpha = 1 }
    }.task(id: w["lastUpdate"]) {
      let snapshot = w
      rows = await Task.detached(priority: .userInitiated) {
        WebRules.call("timeline", snapshot, id: moduleID).array
      }.value
    }
  }
  func day(_ row: JSONValue) -> some View {
    let color = [UFTheme.muted, Color.orange, Color.red][
      min(2, max(0, Int(row.number("intensity"))))]
    return HStack(alignment: .top, spacing: 10) {
      Text(row.bool("today") ? "Heute" : Dates.label(row.string("date"), short: true)).font(
        UFTheme.font(10)
      ).frame(width: 68, alignment: .leading)
      Rectangle().fill(color).frame(width: 2).overlay(alignment: .top) {
        Circle().fill(color).frame(width: 10, height: 10)
      }
      VStack(alignment: .leading, spacing: 6) {
        if row.bool("gap") {
          Text("bis " + Dates.label(row.string("to"), short: true)).font(UFTheme.font(11))
            .foregroundStyle(UFTheme.muted)
        }
        if row.bool("start") { Text("Semesterbeginn") }
        ForEach(row["bundles"].recordsArray) { bundle in
          let keys = bundle["items"].array.map { $0.string("key") }
          NavigationLink {
            if bundle.b("completed") {
              SessionHistoryView(moduleID: moduleID)
            } else {
              SessionFormView(moduleID: moduleID, initialKeys: keys)
            }
          } label: {
            VStack(alignment: .leading, spacing: 6) {
              Text(
                bundle.b("completed") ? "Abgeschlossen" : "\(Int(bundle.n("minutes"))) Min. lernen")
              Text(bundle["items"].array.map { $0.string("label") }.joined(separator: " · ")).font(
                UFTheme.font(11)
              ).lineLimit(3)
            }.ufCard(radius: 14, padding: 12)
          }.buttonStyle(.plain)
        }
        ForEach(row["exams"].recordsArray) { exam in
          NavigationLink(exam.s("title")) { AssessmentDetailView(id: exam.id) }
        }
      }.padding(.bottom, row.bool("gap") ? 12 : 20)
      Spacer(minLength: 0)
    }.frame(minHeight: 32)
  }
}
extension JSONValue {
  fileprivate var recordsArray: [Record] { array.map { Record(raw: $0) } }
}
struct UFExamRail: View {
  @EnvironmentObject var store: AppStore
  let semester: Record, moduleID: String, exams: [Record]
  struct Month: Identifiable {
    let id: String
    var end: String
    let gap: Bool
    let items: [Record]
    var height: CGFloat { gap ? 32 : max(74, CGFloat(items.count) * 44 + 24) }
  }
  var months: [Month] {
    let start = semester.s("start")
    let end = max(semester.s("end"), exams.last?.s("date") ?? "")
    var cursor = String(start.prefix(7)) + "-01"
    var rows = [Month]()
    for index in 0..<24 {
      guard cursor <= end,
        let next = Dates.calendar.date(byAdding: .month, value: 1, to: Dates.date(cursor))
      else { break }
      let limit = Dates.iso(next)
      let items = exams.filter { $0.s("date").prefix(7) == cursor.prefix(7) }
      let gap =
        items.isEmpty && cursor.prefix(7) != Dates.today.prefix(7) && index > 0 && limit <= end
      if gap, rows.last?.gap == true {
        rows[rows.count - 1].end = limit
      } else {
        rows.append(Month(id: cursor, end: limit, gap: gap, items: items))
      }
      cursor = limit
    }
    return rows
  }
  func position(_ date: String, rows: [Month]) -> CGFloat {
    var y: CGFloat = 0
    for m in rows {
      if date < m.end {
        return y + m.height * CGFloat(max(0, Dates.distance(m.id, date)))
          / CGFloat(max(1, Dates.distance(m.id, m.end)))
      }
      y += m.height
    }
    return y
  }
  var body: some View {
    let rows = months
    let own = exams.filter { $0.s("moduleId") == moduleID }
    let target = own.first { !$0.b("completed") && $0.s("date") >= Dates.today } ?? own.last
    let start = semester.s("start")
    let end = target?.s("date") ?? semester.s("end")
    let distance = Dates.distance(start, end)
    let first = position(Dates.add(start, distance / 3), rows: rows)
    let second = position(Dates.add(start, distance * 2 / 3), rows: rows)
    let finish = position(end, rows: rows)
    return ZStack(alignment: .topLeading) {
      VStack(spacing: 0) {
        Rectangle().fill(Color.green).frame(height: first)
        Rectangle().fill(Color.orange).frame(height: max(0, second - first))
        Rectangle().fill(Color.red).frame(height: max(0, finish - second))
        Rectangle().fill(UFTheme.control)
      }.frame(width: 3).padding(.leading, 66)
      VStack(spacing: 0) {
        ForEach(rows) { m in
          HStack(alignment: .top, spacing: 12) {
            Text(Dates.date(m.id), format: .dateTime.month(.abbreviated).year(.twoDigits)).font(
              UFTheme.font(10)
            ).frame(width: 55, alignment: .leading)
            VStack(spacing: 4) {
              if m.gap { Text("···").foregroundStyle(UFTheme.muted) }
              ForEach(m.items) { exam in
                NavigationLink {
                  AssessmentDetailView(id: exam.id)
                } label: {
                  HStack {
                    Circle().fill(Color(hex: store.workspace.module(exam.s("moduleId")).s("color")))
                      .frame(width: 8, height: 8)
                    Text(exam.s("title")).lineLimit(2).strikethrough(exam.b("completed"))
                    Spacer()
                    Text(String(exam.s("date").suffix(2)) + ".")
                  }.font(UFTheme.font(12)).padding(.horizontal, 10).frame(height: 40)
                    .background(UFTheme.surface, in: RoundedRectangle(cornerRadius: 12)).opacity(
                      exam.s("moduleId") == moduleID ? 1 : 0.65)
                }.buttonStyle(.plain)
              }
            }.padding(.leading, 8)
            Spacer(minLength: 0)
          }.frame(height: m.height, alignment: .top)
        }
      }
      HStack {
        Text("Heute").font(UFTheme.font(10)).frame(width: 56)
        Circle().fill(UFTheme.text).frame(width: 9, height: 9)
      }
      .offset(y: position(Dates.today, rows: rows) - 6).allowsHitTesting(false)
    }.padding(.vertical, 12)
  }
}

struct UFTrend: View {
  @EnvironmentObject var store: AppStore
  let moduleID: String
  @UFState private var trend = JSONValue.null
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Punkteverlauf").font(UFTheme.font(16))
      Canvas { context, size in
        let rows = trend["points"].array
        guard !rows.isEmpty else { return }
        let span = CGFloat(max(1, Dates.distance(trend.string("start"), trend.string("end"))))
        let maximum = max(1, rows.map { $0.number("value") }.max() ?? 1)
        var path = Path()
        for (i, p) in rows.enumerated() {
          let x =
            CGFloat(Dates.distance(trend.string("start"), p.string("date"))) / span * size.width
          let point = CGPoint(x: x, y: (1 - p.number("value") / maximum) * (size.height - 8) + 4)
          if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
          context.fill(
            Path(ellipseIn: CGRect(x: x - 3, y: point.y - 3, width: 6, height: 6)),
            with: .color(UFTheme.text))
        }
        context.stroke(
          path, with: .color(Color(hex: store.workspace.module(moduleID).s("color"))), lineWidth: 2)
      }.frame(height: 130)
      HStack {
        Text(trend.string("start"))
        Spacer()
        Text(trend.string("end"))
      }.font(UFTheme.font(10))
    }.ufCard(radius: 16).task(id: store.workspace["lastUpdate"]) {
      trend = WebRules.call("trend", store.workspace, id: moduleID)
    }
  }
}
