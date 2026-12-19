import SwiftUI

struct LessonsView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String
  @State private var filter = false
  var lessons: [Occurrence] {
    CalendarEngine.lessons(store.workspace, moduleID: moduleID).filter {
      !filter || $0.date <= Dates.today
    }
  }
  var body: some View {
    UFList {
      Toggle("Nur bisherige Veranstaltungen", isOn: $filter)
      ForEach(lessons) { item in
        NavigationLink {
          LessonFeedbackView(item: item)
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            Text(LearningEngine.topic(store.workspace, item)).font(UFTheme.font(15, .semibold))
            Text(Dates.label(item.date, short: true) + " · " + item.range).font(UFTheme.font(11))
              .foregroundStyle(UFTheme.muted)
            LessonProgressView(key: item.lessonKey)
          }
        }
      }
      if lessons.isEmpty {
        EmptyState(
          title: "Noch keine Inhalte", detail: "Lege Veranstaltungen im Modulstundenplan an.",
          icon: "text.book.closed")
      }
    }.ufTitle("Besuch und Verständnis").navigationBarTitleDisplayMode(.inline)
  }
}
struct LessonFeedbackView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss
  let item: Occurrence
  @State private var attended = true
  @State private var rating = ""
  @State private var topic = ""
  @State private var difficulty = "medium"
  var body: some View {
    UFForm {
      Section {
        EventRow(item: item)
        Text(Dates.label(item.date))
        TextField("Thema dieser Einheit", text: $topic, axis: .vertical).lineLimit(1...4)
      }
      Section("Besuch") { Toggle("Ich war da", isOn: $attended) }
      Section("Verständnis") {
        Picker("Wie gut verstanden?", selection: $rating) {
          Text("Noch nicht bewerten").tag("")
          ForEach(LearningEngine.ratings, id: \.0) { Text($0.1).tag($0.0) }
        }.pickerStyle(.inline)
      }
      Section("Lernplan") {
        Picker("Schwierigkeit", selection: $difficulty) {
          Text("Leicht · 30 Min.").tag("easy")
          Text("Mittel · 60 Min.").tag("medium")
          Text("Schwer · 120 Min.").tag("hard")
        }
        Button("Erneut zur Wiederholung vormerken") {
          store.edit { $0["studySchedule"]["reviewAfter"][item.lessonKey] = .string(Dates.now) }
        }
        NavigationLink {
          SessionFormView(moduleID: item.offering.s("moduleId"), initialKeys: [item.lessonKey])
        } label: {
          Label("Diese Einheit lernen", systemImage: "book.closed")
        }
      }
      Button("Eintrag speichern") {
        store.edit { w in
          LearningEngine.feedback(
            &w, item: item, attended: attended, rating: rating.isEmpty ? nil : rating, topic: topic)
          w["studySchedule"]["lessonDifficulty"][item.lessonKey] = .string(difficulty)
        }
        dismiss()
      }.disabled(
        item.date > Dates.today
          || (item.date == Dates.today && Dates.minutes(item.from) > currentMinute))
    }.ufTitle("Einheit eintragen").navigationBarTitleDisplayMode(.inline).onAppear {
      let checkin = store.workspace.records("learningCheckins").first { $0.id == item.lessonKey }
      attended = checkin?.b("attended", checkin?.s("rating") != "absent") ?? true
      rating =
        checkin?.b("understandingSelected", true) == true && checkin?.s("rating") != "absent"
        ? checkin?.s("rating") ?? "" : ""
      topic = LearningEngine.topic(store.workspace, item)
      difficulty = StudyPlanner.preferences(store.workspace)["lessonDifficulty"].string(
        item.lessonKey, "medium")
    }
  }
  var currentMinute: Int {
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
  }
}
