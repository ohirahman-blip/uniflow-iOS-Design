import Foundation

extension Workspace {
  /// Adds compatible defaults without stripping fields unknown to this iOS version.
  func normalized() -> Workspace {
    var w = self
    for key in [
      "assessments", "learningCheckins", "lessonTopics", "learningSessions", "learningPlans",
      "studyTasks", "scoreEvents", "creditGoals", "streakDays",
    ] where w[key] == .null { w[key] = .array([]) }
    if w["version"] == .null { w["version"] = .number(2) }
    if w["theme"] == .null { w["theme"] = .string("dark") }
    if w["weekEndDay"] == .null { w["weekEndDay"] = .number(4) }
    var offers = w.records("offerings").map { source -> Record in
      var source = source
      if source["contentId"] == .null {
        source["contentId"] = .string(source.s("familyId", source.id))
      }
      if source["overrides"] == .null { source["overrides"] = .object([:]) }
      if source["category"] == .null {
        source["category"] = .string(
          [
            "lecture": "Vorlesung", "exercise": "Übung", "tutorial": "Tutorium",
            "study": "Freies Lernen",
          ][source.s("kind")] ?? "Veranstaltung")
      }
      if source["selected"] == .null { source["selected"] = .bool(true) }
      return source
    }
    for alt in w.records("alternatives") where !offers.contains(where: { $0.id == alt.id }) {
      guard
        let parent = offers.first(where: {
          $0.id == alt.s("parentOfferingId") || $0.s("familyId") == alt.s("parentOfferingId")
        })
      else { continue }
      var row = alt
      row["contentId"] = .string(
        alt.s("kind") == "group" ? parent.s("contentId", parent.id) : alt.id)
      row["semesterId"] = parent["semesterId"]
      row["recurrence"] = .string(alt.s("recurrence", "once"))
      row["endDate"] = .string(
        row.s("recurrence") == "once" ? alt.s("date") : alt.s("endDate", parent.s("endDate")))
      row["overrides"] = .object([:])
      row["selected"] = .bool(false)
      offers.append(row)
    }
    w.set("offerings", offers)
    return w
  }
}
