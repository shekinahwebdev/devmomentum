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
    public var sounds: SoundPreferences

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
        launchAtLoginRequested: Bool,
        sounds: SoundPreferences = .default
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
        self.sounds = sounds
    }

    private enum CodingKeys: String, CodingKey {
        case dailyCommitTarget, weeklyActiveDaysTarget, monthlyContributionTarget, annualCommitTarget
        case weeklyLearningSessionTarget, workingWeekdays, restWeekdays, oneOffRestDays
        case reminderHour, reminderMinute, quietStartHour, quietEndHour
        case inactivityRemindersEnabled, maskPrivateDetails, syncIntervalMinutes, menuBarMode
        case onboardingCompleted, launchAtLoginRequested, sounds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dailyCommitTarget = try container.decode(Int.self, forKey: .dailyCommitTarget)
        weeklyActiveDaysTarget = try container.decode(Int.self, forKey: .weeklyActiveDaysTarget)
        monthlyContributionTarget = try container.decode(Int.self, forKey: .monthlyContributionTarget)
        annualCommitTarget = try container.decode(Int.self, forKey: .annualCommitTarget)
        weeklyLearningSessionTarget = try container.decode(Int.self, forKey: .weeklyLearningSessionTarget)
        workingWeekdays = try container.decode([Int].self, forKey: .workingWeekdays)
        restWeekdays = try container.decode([Int].self, forKey: .restWeekdays)
        oneOffRestDays = try container.decode([String].self, forKey: .oneOffRestDays)
        reminderHour = try container.decode(Int.self, forKey: .reminderHour)
        reminderMinute = try container.decode(Int.self, forKey: .reminderMinute)
        quietStartHour = try container.decode(Int.self, forKey: .quietStartHour)
        quietEndHour = try container.decode(Int.self, forKey: .quietEndHour)
        inactivityRemindersEnabled = try container.decode(Bool.self, forKey: .inactivityRemindersEnabled)
        maskPrivateDetails = try container.decode(Bool.self, forKey: .maskPrivateDetails)
        syncIntervalMinutes = try container.decode(Int.self, forKey: .syncIntervalMinutes)
        menuBarMode = try container.decode(MenuBarMode.self, forKey: .menuBarMode)
        onboardingCompleted = try container.decode(Bool.self, forKey: .onboardingCompleted)
        launchAtLoginRequested = try container.decode(Bool.self, forKey: .launchAtLoginRequested)
        sounds = try container.decodeIfPresent(SoundPreferences.self, forKey: .sounds) ?? .default
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dailyCommitTarget, forKey: .dailyCommitTarget)
        try container.encode(weeklyActiveDaysTarget, forKey: .weeklyActiveDaysTarget)
        try container.encode(monthlyContributionTarget, forKey: .monthlyContributionTarget)
        try container.encode(annualCommitTarget, forKey: .annualCommitTarget)
        try container.encode(weeklyLearningSessionTarget, forKey: .weeklyLearningSessionTarget)
        try container.encode(workingWeekdays, forKey: .workingWeekdays)
        try container.encode(restWeekdays, forKey: .restWeekdays)
        try container.encode(oneOffRestDays, forKey: .oneOffRestDays)
        try container.encode(reminderHour, forKey: .reminderHour)
        try container.encode(reminderMinute, forKey: .reminderMinute)
        try container.encode(quietStartHour, forKey: .quietStartHour)
        try container.encode(quietEndHour, forKey: .quietEndHour)
        try container.encode(inactivityRemindersEnabled, forKey: .inactivityRemindersEnabled)
        try container.encode(maskPrivateDetails, forKey: .maskPrivateDetails)
        try container.encode(syncIntervalMinutes, forKey: .syncIntervalMinutes)
        try container.encode(menuBarMode, forKey: .menuBarMode)
        try container.encode(onboardingCompleted, forKey: .onboardingCompleted)
        try container.encode(launchAtLoginRequested, forKey: .launchAtLoginRequested)
        try container.encode(sounds, forKey: .sounds)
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
