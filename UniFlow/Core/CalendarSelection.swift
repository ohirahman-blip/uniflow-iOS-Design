import Foundation

extension CalendarEngine {
  static func choose(
    _ w: inout Workspace, main: Occurrence, alternative: Occurrence, future: Bool, keepBoth: Bool
  ) {
    let original = w.records("offerings")
    func sameGroup(_ a: Record, _ b: Record) -> Bool {
      a.s("semesterId") == b.s("semesterId") && a.s("moduleId") == b.s("moduleId")
        && a.s("contentId", a.s("familyId", a.id)) == b.s("contentId", b.s("familyId", b.id))
        && a.s("alternativeId", a.id) == b.s("alternativeId", b.id)
    }
    let source = original.filter { sameGroup($0, main.offering) }
    let target = original.filter { sameGroup($0, alternative.offering) }
    var week = Dates.monday(main.origin)
    let end =
      future ? (source + target).map { $0.s("endDate") }.max() ?? main.origin : Dates.add(week, 6)
    for _ in 0..<210 {
      if week > end { break }
      let from = source.compactMap {
        occurrence($0, Dates.add(week, Dates.weekday($0.s("date"))), all: true)
      }
      let to = target.compactMap {
        occurrence($0, Dates.add(week, Dates.weekday($0.s("date"))), all: true)
      }
      for item in from { change(&w, item: item, selected: keepBoth) }
      for item in to {
        change(&w, item: item, selected: true)
        if !keepBoth {
          for conflict in on(item.date, workspace: w)
          where conflict.id != item.id && !to.contains(where: { $0.id == conflict.id })
            && Dates.minutes(conflict.from) < Dates.minutes(item.to)
            && Dates.minutes(conflict.to) > Dates.minutes(item.from)
          { change(&w, item: conflict, selected: false) }
        }
      }
      if !future { break }
      week = Dates.add(week, 7)
    }
  }
}
