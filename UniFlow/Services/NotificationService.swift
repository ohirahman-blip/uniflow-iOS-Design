import Foundation
import UserNotifications

@MainActor enum NotificationService {
  static func enable(_ enabled: Bool, workspace: Workspace) async throws {
    if enabled {
      let allowed = try await UNUserNotificationCenter.current().requestAuthorization(options: [
        .alert, .sound, .badge,
      ])
      guard allowed else {
        throw AppError.message(
          "Mitteilungen wurden nicht erlaubt. Du kannst sie in den iOS-Einstellungen aktivieren.")
      }
    }
    UserDefaults.standard.set(enabled, forKey: "nativeNotifications")
    await schedule(workspace)
  }
  static func schedule(_ w: Workspace) async {
    let center = UNUserNotificationCenter.current()
    let pending = await center.pendingNotificationRequests()
    center.removePendingNotificationRequests(
      withIdentifiers: pending.filter { $0.identifier.hasPrefix("uniflow:") }.map(\.identifier))
    guard UserDefaults.standard.bool(forKey: "nativeNotifications"),
      w["notificationPreferences"].bool("lessonFeedback")
    else { return }
    var count = 0
    for offset in 0..<14 {
      for item in CalendarEngine.on(Dates.add(Dates.today, offset), workspace: w)
      where !item.unknownEnd && item.offering.s("category") != "Freies Lernen" {
        if count >= 60 { return }
        var components = Calendar.current.dateComponents(
          [.year, .month, .day], from: Dates.date(item.date))
        components.hour = Dates.minutes(item.to) / 60
        components.minute = Dates.minutes(item.to) % 60
        guard let date = Calendar.current.date(from: components), date > Date() else { continue }
        let content = UNMutableNotificationContent()
        content.title = "Wie lief deine Veranstaltung?"
        content.body = w.module(item.offering.s("moduleId")).name + " · " + item.offering.name
        content.sound = .default
        content.userInfo = ["offeringID": item.offering.id, "origin": item.origin]
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(
          UNNotificationRequest(
            identifier: "uniflow:" + item.id, content: content, trigger: trigger))
        count += 1
      }
    }
  }
}
