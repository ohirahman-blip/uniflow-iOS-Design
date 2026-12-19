import Foundation
import JavaScriptCore

struct StudyBlock: Identifiable {
  var date: String
  var moduleID: String
  var examID: String
  var key: String
  var title: String
  var minutes: Int
  var target: Int
  var id: String { date + ":" + key + ":" + String(target) }
}
struct StudyPlan {
  var blocks: [StudyBlock] = []
  var completed: [JSONValue] = []
  var notices: [String] = []
}

// Local, immutable bundle of the same TypeScript rules used by the web client.
// Pass data as an argument, never as executable text. No web view or network.
enum WebRules {
  private static let context: JSContext? = {
    guard let url = Bundle.main.url(forResource: "UniRules", withExtension: "js"),
      let script = try? String(contentsOf: url, encoding: .utf8), let js = JSContext()
    else { return nil }
    js.evaluateScript(script)
    return js
  }()
  static func call(
    _ op: String, _ workspace: Workspace? = nil, date: String = Dates.today,
    id: String = "", extra: [String: JSONValue] = [:]
  ) -> JSONValue {
    var payload = extra
    var w = workspace?.raw ?? .object([:])
    // Avoid copying base64 covers into the planning runtime.
    if workspace != nil {
      w["modules"] = .array(
        w["modules"].array.map { row in
          var item = row.object
          item.removeValue(forKey: "coverImage")
          return .object(item)
        })
    }
    payload["w"] = w
    payload["date"] = .string(date)
    payload["id"] = .string(id)
    payload["op"] = .string(op)
    guard let bytes = try? JSONEncoder().encode(payload), let js = context,
      let result = js.objectForKeyedSubscript("UniRules")?.invokeMethod(
        "run", withArguments: [String(decoding: bytes, as: UTF8.self)]),
      !result.isUndefined, let raw = result.toString(),
      let value = try? JSONDecoder().decode(JSONValue.self, from: Data(raw.utf8))
    else { return .null }
    return value
  }
}
enum StudyPlanner {
  struct Window {
    var from: Int
    var to: Int
  }
  static func preferences(_ w: Workspace) -> JSONValue {
    WebRules.call("preferences", Workspace(raw: .object(["studySchedule": w["studySchedule"]])))
  }
  static func windows(_ w: Workspace, day: String, prefs: JSONValue) -> [Window] {
    var data = w
    data["studySchedule"] = prefs
    return WebRules.call("windows", data, date: day).array.map {
      Window(from: Int($0.number("from")), to: Int($0.number("to")))
    }
  }
  static func build(_ w: Workspace, reference: String = Dates.today) -> StudyPlan {
    let output = WebRules.call("plan", w, date: reference)
    var plan = StudyPlan()
    guard output != .null else {
      plan.notices = ["Der Lernplan konnte nicht berechnet werden."]
      return plan
    }
    plan.notices = output["notices"].array.map { $0.string("message") }
    for bundle in output["bundles"].array {
      if bundle.bool("completed") {
        plan.completed.append(bundle)
        continue
      }
      for item in bundle["items"].array {
        plan.blocks.append(
          StudyBlock(
            date: bundle.string("date"), moduleID: bundle.string("moduleId"),
            examID: bundle.string("examId"), key: item.string("key"), title: item.string("label"),
            minutes: Int(item.number("minutes")), target: Int(item.number("target"))))
      }
    }
    return plan
  }
}
