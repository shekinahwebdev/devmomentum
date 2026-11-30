import Foundation

public enum MenuBarMode: String, Codable, Sendable, CaseIterable {
    case icon
    case commits
    case progress
}

public struct UserPreferences: Codable, Equatable, Sendable {
    public var dailyCommitTarget: Int
    public var weeklyActiveDaysTarget: Int
    public var monthlyContributionTarget: Int
    public var annualCommitTarget: Int
    public var weeklyLearningSessionTarget: Int
    public var workingWeekdays: [Int]
    public var restWeekdays: [Int]
    public var oneOffRestDays: [String]
    public var reminderHour: Int
    public var reminderMinute: Int
    public var quietStartHour: Int
    public var quietEndHour: Int
    public var inactivityRemindersEnabled: Bool
    public var maskPrivateDetails: Bool
    public var syncIntervalMinutes: Int
    public var menuBarMode: MenuBarMode
    public var onboardingCompleted: Bool
    public var launchAtLoginRequested: Bool

    public init(
        dailyCommitTarget: Int,
        weeklyActiveDaysTarget: Int,
        monthlyContributionTarget: Int,
        annualCommitTarget: Int,
        weeklyLearningSessionTarget: Int,
        workingWeekdays: [Int],
        restWeekdays: [Int],
        oneOffRestDays: [String],
        reminderHour: Int,
        reminderMinute: Int,
        quietStartHour: Int,
        quietEndHour: Int,
        inactivityRemindersEnabled: Bool,
        maskPrivateDetails: Bool,
        syncIntervalMinutes: Int,
        menuBarMode: MenuBarMode,
        onboardingCompleted: Bool,
        launchAtLoginRequested: Bool
    ) {
        self.dailyCommitTarget = dailyCommitTarget
        self.weeklyActiveDaysTarget = weeklyActiveDaysTarget
        self.monthlyContributionTarget = monthlyContributionTarget
        self.annualCommitTarget = annualCommitTarget
        self.weeklyLearningSessionTarget = weeklyLearningSessionTarget
        self.workingWeekdays = workingWeekdays
        self.restWeekdays = restWeekdays
        self.oneOffRestDays = oneOffRestDays
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.quietStartHour = quietStartHour
        self.quietEndHour = quietEndHour
        self.inactivityRemindersEnabled = inactivityRemindersEnabled
        self.maskPrivateDetails = maskPrivateDetails
        self.syncIntervalMinutes = syncIntervalMinutes
        self.menuBarMode = menuBarMode
        self.onboardingCompleted = onboardingCompleted
        self.launchAtLoginRequested = launchAtLoginRequested
    }

    public static let `default` = UserPreferences(
        dailyCommitTarget: 1,
        weeklyActiveDaysTarget: 5,
        monthlyContributionTarget: 20,
        annualCommitTarget: 300,
        weeklyLearningSessionTarget: 3,
        workingWeekdays: [2, 3, 4, 5, 6],
        restWeekdays: [1, 7],
        oneOffRestDays: [],
        reminderHour: 18,
        reminderMinute: 0,
        quietStartHour: 21,
        quietEndHour: 8,
        inactivityRemindersEnabled: true,
        maskPrivateDetails: true,
        syncIntervalMinutes: 30,
        menuBarMode: .progress,
        onboardingCompleted: false,
        launchAtLoginRequested: false
    )

    public var syncInterval: TimeInterval {
        TimeInterval(max(15, syncIntervalMinutes) * 60)
    }

    public var restPolicy: RestPolicy {
        RestPolicy(
            restWeekdays: Set(restWeekdays),
            oneOffRestDays: Set(oneOffRestDays.compactMap(DateKey.init(raw:)))
        )
    }
}

public struct RestPolicy: Equatable, Sendable {
    public var restWeekdays: Set<Int>
    public var oneOffRestDays: Set<DateKey>

    public init(restWeekdays: Set<Int>, oneOffRestDays: Set<DateKey>) {
        self.restWeekdays = restWeekdays
        self.oneOffRestDays = oneOffRestDays
    }

    /// A day marked as both a working day and a rest day is a rest day.
    public func isRest(_ key: DateKey, calendar: Calendar) -> Bool {
        if oneOffRestDays.contains(key) { return true }
        guard let weekday = key.weekday(in: calendar) else { return false }
        return restWeekdays.contains(weekday)
    }
}
