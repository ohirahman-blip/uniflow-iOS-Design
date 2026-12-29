import SwiftUI

struct GoalsView: View {
  @EnvironmentObject var store: AppStore
  @State private var editor: EditorRequest?
  var goals: [Record] {
    store.workspace.records("creditGoals").filter {
      $0.s("degreeId") == store.workspace.activeDegreeID
    }
  }
  var body: some View {
    List {
      ForEach(goals) { goal in
        NavigationLink {
          GoalDetailView(id: goal.id)
        } label: {
          VStack(alignment: .leading, spacing: 10) {
            Text(goal.name).font(.system(size: 15, weight: .semibold))
            ProgressView(
              value: min(goal.n("targetCredits"), credits(goal)),
              total: max(1, goal.n("targetCredits")))
            Text("\(Int(credits(goal))) / \(Int(goal.n("targetCredits"))) LP")
              .font(.system(size: 11))
              .foregroundStyle(.secondary)
          }
        }
        HStack {
          ForEach([-1, 1], id: \.self) { delta in
            if let i = goals.firstIndex(where: { $0.id == goal.id }),
              goals.indices.contains(i + delta)
            {
              Button(delta < 0 ? "Nach oben" : "Nach unten") {
                let from = IndexSet(integer: i)
                let to = delta < 0 ? i - 1 : i + 2
                var rows = goals
                rows.move(fromOffsets: from, toOffset: to)
                store.edit { w in
                  let other = w.records("creditGoals").filter {
                    $0.s("degreeId") != w.activeDegreeID
                  }
                  w.set("creditGoals", rows + other)
                }
              }
            }
          }
        }
      }
      if goals.isEmpty {
        VStack(alignment: .center, spacing: 8) {
          Image(systemName: "target")
            .font(.system(size: 28))
            .foregroundStyle(.secondary)
          Text("Setze dein erstes Ziel").font(.headline)
          Text("Wähle passende Module und ein LP-Ziel.").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
      }
    }
    .navigationTitle("Ziele")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          editor = EditorRequest(.goal, RecordDefaults.make(.goal, store.workspace))
        } label: {
          Image(systemName: "plus")
        }
      }
    }
    .sheet(item: $editor) { item in
      RecordEditorView(item)
    }
  }
  func credits(_ goal: Record) -> Double {
    store.workspace.modules.filter {
      goal["moduleIds"].array.contains(.string($0.id))
        && ["passed", "recognized"].contains($0.s("status")) && $0.b("counted", true)
    }.reduce(0) { $0 + $1.n("credits") }
  }
}
struct GoalDetailView: View {
  @EnvironmentObject var store: AppStore
  let id: String
  @State private var editor: EditorRequest?
  var goal: Record { store.workspace.records("creditGoals").first { $0.id == id } ?? Record() }
  var body: some View {
    List {
      Section {
        Text("Ziel: \(Int(goal.n("targetCredits"))) LP").font(.system(size: 22, weight: .semibold))
      }
      ForEach(store.workspace.modules.filter { goal["moduleIds"].array.contains(.string($0.id)) }) {
        m in
        NavigationLink {
          ModuleDetailView(moduleID: m.id)
        } label: {
          ModuleRow(module: m)
        }
      }
      Button("Ziel bearbeiten") { editor = EditorRequest(.goal, goal) }
    }
    .navigationTitle(goal.name)
    .sheet(item: $editor) { item in
      RecordEditorView(item)
    }
  }
}


#Preview {
    NavigationStack {
        GoalsView()
    }
    .environmentObject(AppStore())
}
