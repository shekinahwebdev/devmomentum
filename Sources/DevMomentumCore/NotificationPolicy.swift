import Foundation

public enum ReminderDecision: Equatable, Sendable {
    case deliverInactivity(String)
    case deliverSyncUnavailable(String)
    case suppress(String)
}

public enum NotificationPolicy {
    public static func dailyReminder(
        now: Date,
        calendar: Calendar,
        reminderHour: Int,
        reminderMinute: Int,
        quietStartHour: Int,
        quietEndHour: Int,
        workingWeekdays: Set<Int>,
        rest: RestPolicy,
        today: DateKey,
        verifiedCommits: Int?,
        verifiedContributions: Int?,
        commitTarget: Int = 1,
        lastSuccess: Date?,
        freshness: TimeInterval,
        notificationsEnabled: Bool,
        alreadySentInactivity: DateKey?,
        alreadySentSyncUnavailable: DateKey?
    ) -> ReminderDecision {
        guard notificationsEnabled else {
            return .suppress("Inactivity reminders are turned off.")
        }
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        if isQuiet(hour: hour, minute: minute, startHour: quietStartHour, endHour: quietEndHour) {
            return .suppress("Quiet hours are in effect.")
        }
        if !isAfterReminder(hour: hour, minute: minute, reminderHour: reminderHour, reminderMinute: reminderMinute) {
            return .suppress("The reminder time has not arrived.")
        }
        let weekday = calendar.component(.weekday, from: now)
        if !workingWeekdays.contains(weekday) || rest.isRest(today, calendar: calendar) {
            return .suppress("Today is a rest day or not a working day.")
        }
        let alreadyNotified = alreadySentInactivity == today || alreadySentSyncUnavailable == today
        let fresh = lastSuccess.map { now.timeIntervalSince($0) <= freshness } ?? false
        if alreadyNotified {
            return .suppress("A reminder was already sent today.")
        }
        let time = formatted(hour: reminderHour, minute: reminderMinute)
        guard fresh, let verifiedCommits else {
            return .deliverSyncUnavailable("DevMomentum couldn’t verify today’s GitHub commits because synchronization is unavailable. This is not a record of zero commits.")
        }
        guard commitTarget > 0 else {
            return .suppress("No daily commit target is set.")
        }
        if verifiedCommits >= commitTarget {
            return .suppress("The daily commit target is already met.")
        }
        let other = (verifiedContributions ?? 0) > 0 ? " Other contributions do not close the commit target." : ""
        if verifiedCommits == 0 {
            return .deliverInactivity("It’s \(time). No GitHub-counted commits have been recorded today.\(other)")
        }
        return .deliverInactivity("It’s \(time). GitHub has counted \(verifiedCommits) of \(commitTarget) commits today.\(other)")
    }

    public static func isQuiet(hour: Int, minute: Int, startHour: Int, endHour: Int) -> Bool {
        if startHour == endHour { return false }
        let nowMinutes = hour * 60 + minute
        let start = startHour * 60
        let end = endHour * 60
        if start < end {
            return nowMinutes >= start && nowMinutes < end
        }
        return nowMinutes >= start || nowMinutes < end
    }

    private static func isAfterReminder(hour: Int, minute: Int, reminderHour: Int, reminderMinute: Int) -> Bool {
        hour > reminderHour || (hour == reminderHour && minute >= reminderMinute)
    }

    private static func formatted(hour: Int, minute: Int) -> String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
