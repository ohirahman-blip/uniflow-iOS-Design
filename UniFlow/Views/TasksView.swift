import SwiftUI

struct TasksView: View {
  @EnvironmentObject var store: AppStore
  var moduleID: String? = nil
  @State private var completed = false
  @State private var editor: EditorRequest?
  var tasks: [Record] {
    store.workspace.records("studyTasks").filter {
      (moduleID == nil || $0.s("moduleId") == moduleID)
        && (completed || $0.s("completedAt").isEmpty)
    }.sorted { $0.s("dueDate", "9999") < $1.s("dueDate", "9999") }
  }
  var body: some View {
    UFList {
      Toggle("Erledigte anzeigen", isOn: $completed)
      ForEach(tasks) { task in
        HStack {
          Button {
            store.toggleTask(task)
          } label: {
            Image(systemName: task.s("completedAt").isEmpty ? "circle" : "checkmark.circle.fill")
          }.buttonStyle(.borderless)
          Button {
            editor = EditorRequest(.task, task)
          } label: {
            VStack(alignment: .leading, spacing: 5) {
              Text(task.s("title")).strikethrough(!task.s("completedAt").isEmpty)
              Text(store.workspace.module(task.s("moduleId")).name).font(UFTheme.font(11))
                .foregroundStyle(
                  .secondary)
              if !task.s("dueDate").isEmpty {
                Text(Dates.label(task.s("dueDate"), short: true) + " " + task.s("dueTime")).font(
                  .caption
                ).foregroundStyle(task.s("dueDate") < Dates.today ? .red : .secondary)
              }
            }
          }.buttonStyle(.plain)
          Spacer()
        }
      }
      if tasks.isEmpty {
        EmptyState(
          title: "Alles erledigt", detail: "Hier erscheinen deine offenen Aufgaben.",
          icon: "checkmark.circle")
      }
    }.ufTitle("Aufgaben").toolbar {
      Button {
        editor = EditorRequest(
          .task, RecordDefaults.make(.task, store.workspace, moduleID: moduleID))
      } label: {
        Image(systemName: "plus")
      }
    }.sheet(item: $editor) { RecordEditorView($0) }
  }
}
