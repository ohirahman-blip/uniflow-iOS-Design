import SwiftUI

struct TimerStartView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String
  @UFState private var target = 30.0
  var body: some View {
    UFForm {
      if store.workspace["studyTimer"] != .null {
        UFGroup { StudyTimerView() }
      } else {
        UFGroup(store.workspace.module(moduleID).name) {
          UFInputPanel(
            title: "Lernziel",
            value: Binding(get: { String(Int(target)) }, set: { target = Double($0) ?? 30 }),
            kind: .duration)
          UFAction("Fokus starten", "play.fill") {
            let timer = Record([
              "id": .string(Record.uid()), "moduleId": .string(moduleID),
              "startedAt": .string(Dates.now), "runningSince": .number(Dates.timestamp),
              "elapsedMs": .number(0), "targetMinutes": .number(target),
            ])
            store.setValue("studyTimer", timer.raw)
          }
        }
      }
    }.ufTitle("Fokus")
  }
}
struct StudyTimerView: View {
  @EnvironmentObject var store: AppStore
  @UFState private var finishing: Record?
  @UFState private var discard = false
  var timer: Record { Record(raw: store.workspace["studyTimer"]) }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(store.workspace.module(timer.s("moduleId")).name).font(UFTheme.font(15, .semibold))
      TimelineView(.periodic(from: .now, by: 1)) { _ in
        let seconds = Int(LearningEngine.elapsed(timer) / 1000)
        Text(String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60))
          .font(.system(size: 42, weight: .medium, design: .rounded)).monospacedDigit()
        ProgressView(
          value: min(Double(seconds), timer.n("targetMinutes", 30) * 60),
          total: max(1, timer.n("targetMinutes", 30) * 60))
      }
      HStack {
        Button(
          timer["runningSince"] == .null ? "Fortsetzen" : "Pause",
          systemImage: timer["runningSince"] == .null ? "play" : "pause"
        ) {
          var next = timer
          if next["runningSince"] == .null {
            next["runningSince"] = .number(Dates.timestamp)
          } else {
            next["elapsedMs"] = .number(LearningEngine.elapsed(next))
            next["runningSince"] = .null
          }
          store.setValue("studyTimer", next.raw)
        }
        Spacer()
        Button("Beenden") {
          var next = timer
          next["elapsedMs"] = .number(LearningEngine.elapsed(next))
          next["runningSince"] = .null
          store.setValue("studyTimer", next.raw)
          finishing = next
        }
        Button(role: .destructive) {
          discard = true
        } label: {
          UFIcon("trash", 18)
        }.accessibilityLabel("Timer verwerfen")
      }.buttonStyle(.borderless)
    }.padding(.vertical, 8)
      .ufSheet(item: $finishing) { timer in
        NavigationStack { SessionFormView(moduleID: timer.s("moduleId"), timer: timer) }
      }
      .ufConfirmation("Lernzeit verwerfen?", isPresented: $discard, titleVisibility: .visible) {
        Button("Verwerfen", role: .destructive) {
          discard = false
          store.setValue("studyTimer", .null)
        }
      }
  }
}
