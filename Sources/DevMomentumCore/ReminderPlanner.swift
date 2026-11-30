import Foundation

public enum NoticeKind: String, Codable, Sendable {
    case commitTarget
    case syncUnavailable
    case learning
    case projectInactive
    case deadline
    case goalAchieved
    case challenge
}

public struct DueNotice: Equatable, Sendable, Identifiable {
    public var key: String
    public var kind: NoticeKind
    public var message: String

    public var id: String { key }

    public init(key: String, kind: NoticeKind, message: String) {
        self.key = key
        self.kind = kind
        self.message = message
    }
}

public struct NoticeLedgerEntry: Codable, Equatable, Sendable {
    public var key: String
    public var sent: Bool
    public var snoozedUntil: Date?

    public init(key: String, sent: Bool, snoozedUntil: Date? = nil) {
        self.key = key
        self.sent = sent
        self.snoozedUntil = snoozedUntil
    }
}

public struct ReminderSituation: Sendable {
    public var now: Date
    public var calendar: Calendar
    public var quietStartHour: Int
    public var quietEndHour: Int
    public var workingWeekdays: Set<Int>
    public var rest: RestPolicy
    public var reminderHour: Int
    public var reminderMinute: Int
    public var commitRemindersEnabled: Bool
    public var commitTarget: Int
    public var verifiedCommits: Int?
    public var verifiedContributions: Int?
    public var lastSuccess: Date?
    public var freshness: TimeInterval
    public var projects: [EngineeringProject]
    public var tracks: [LearningTrack]
    public var sessions: [StudySession]
    public var goals: [GoalReadoutNotice]
    public var challenge: ChallengeReminderState?
    public var ledger: [NoticeLedgerEntry]

    public init(
        now: Date,
        calendar: Calendar,
        quietStartHour: Int,
        quietEndHour: Int,
        workingWeekdays: Set<Int>,
        rest: RestPolicy,
        reminderHour: Int,
        reminderMinute: Int,
        commitRemindersEnabled: Bool,
        commitTarget: Int,
        verifiedCommits: Int?,
        verifiedContributions: Int?,
        lastSuccess: Date?,
        freshness: TimeInterval,
        projects: [EngineeringProject] = [],
        tracks: [LearningTrack] = [],
        sessions: [StudySession] = [],
        goals: [GoalReadoutNotice] = [],
        challenge: ChallengeReminderState? = nil,
        ledger: [NoticeLedgerEntry] = [],
        weeklyReviewDue: Bool = false
    ) {
        self.now = now
        self.calendar = calendar
        self.quietStartHour = quietStartHour
        self.quietEndHour = quietEndHour
        self.workingWeekdays = workingWeekdays
        self.rest = rest
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.commitRemindersEnabled = commitRemindersEnabled
        self.commitTarget = commitTarget
        self.verifiedCommits = verifiedCommits
        self.verifiedContributions = verifiedContributions
        self.lastSuccess = lastSuccess
        self.freshness = freshness
        self.projects = projects
        self.tracks = tracks
        self.sessions = sessions
        self.goals = goals
        self.challenge = challenge
        self.ledger = ledger
        self.weeklyReviewDue = weeklyReviewDue
    }

    public var weeklyReviewDue: Bool
}

public struct GoalReadoutNotice: Sendable {
    public var id: UUID
    public var name: String
    public var reminderEnabled: Bool
    public var isComplete: Bool
    public var isScheduled: Bool

    public init(id: UUID, name: String, reminderEnabled: Bool, isComplete: Bool, isScheduled: Bool) {
        self.id = id
        self.name = name
        self.reminderEnabled = reminderEnabled
        self.isComplete = isComplete
        self.isScheduled = isScheduled
    }
}

public struct ChallengeReminderState: Sendable {
    public var id: UUID
    public var name: String
    public var reminderEnabled: Bool
    public var isRunning: Bool
    public var checklistOpen: Bool
    public var isRestDay: Bool

    public init(id: UUID, name: String, reminderEnabled: Bool, isRunning: Bool, checklistOpen: Bool, isRestDay: Bool) {
        self.id = id
        self.name = name
        self.reminderEnabled = reminderEnabled
        self.isRunning = isRunning
        self.checklistOpen = checklistOpen
        self.isRestDay = isRestDay
    }
}

public enum ReminderPlanner {
    public static func dueNotices(_ situation: ReminderSituation) -> [DueNotice] {
        let today = DateKey(date: situation.now, calendar: situation.calendar)
        var notices: [DueNotice] = []
        if let commit = commitNotice(situation, today: today) {
            notices.append(commit)
        }
        notices.append(contentsOf: learningNotices(situation, today: today))
        notices.append(contentsOf: projectNotices(situation, today: today))
        notices.append(contentsOf: goalNotices(situation))
        if let challenge = challengeNotice(situation, today: today) {
            notices.append(challenge)
        }
        if situation.weeklyReviewDue, passesSharedGates(situation, today: today, requireWorkingDay: true), isAfter(situation, hour: situation.reminderHour, minute: situation.reminderMinute) {
            notices.append(DueNotice(
                key: "weekly-review.\(today.raw)",
                kind: .challenge,
                message: "A weekly challenge review is still open."
            ))
        }
        return notices.filter { !isBlocked($0.key, situation: situation) }
    }

    public static func snoozing(_ entry: NoticeLedgerEntry, until: Date) -> NoticeLedgerEntry {
        NoticeLedgerEntry(key: entry.key, sent: true, snoozedUntil: until)
    }

    private static func commitNotice(_ situation: ReminderSituation, today: DateKey) -> DueNotice? {
        guard situation.commitRemindersEnabled else { return nil }
        guard passesSharedGates(situation, today: today, requireWorkingDay: true) else { return nil }
        guard isAfter(situation, hour: situation.reminderHour, minute: situation.reminderMinute) else { return nil }
        guard situation.commitTarget > 0 else { return nil }
        let time = clock(situation.reminderHour, situation.reminderMinute)
        let fresh = situation.lastSuccess.map { situation.now.timeIntervalSince($0) <= situation.freshness } ?? false
        guard fresh, let commits = situation.verifiedCommits else {
            return DueNotice(
                key: "sync.\(today.raw)",
                kind: .syncUnavailable,
                message: "DevMomentum couldn’t verify today’s GitHub commits because synchronization is unavailable. This is not a record of zero commits."
            )
        }
        if commits >= situation.commitTarget { return nil }
        let contributionNote = (situation.verifiedContributions ?? 0) > 0
            ? " Issues, reviews, and pull requests do not close this commit target."
            : ""
        let message: String
        if commits == 0 {
            message = "It’s \(time). No GitHub-counted commits have been recorded today. The daily target is \(situation.commitTarget).\(contributionNote)"
        } else {
            message = "It’s \(time). GitHub has counted \(commits) of \(situation.commitTarget) commits today.\(contributionNote)"
        }
        return DueNotice(key: "commit.\(today.raw)", kind: .commitTarget, message: message)
    }

    private static func learningNotices(_ situation: ReminderSituation, today: DateKey) -> [DueNotice] {
        guard passesSharedGates(situation, today: today, requireWorkingDay: true) else { return [] }
        return situation.tracks.compactMap { track in
            guard track.reminder.enabled, track.weeklySessionTarget > 0 else { return nil }
            guard isAfter(situation, hour: track.reminder.hour, minute: track.reminder.minute) else { return nil }
            guard learningStillPending(track, situation: situation, today: today) else { return nil }
            return DueNotice(
                key: "learning.\(track.id.uuidString).\(today.raw)",
                kind: .learning,
                message: "Your \(track.name) learning session is still pending today."
            )
        }
    }

    private static func projectNotices(_ situation: ReminderSituation, today: DateKey) -> [DueNotice] {
        var notices: [DueNotice] = []
        for project in situation.projects {
            guard project.reminder.enabled, project.status != .completed, project.status != .archived else { continue }
            if project.status == .inProgress,
               passesSharedGates(situation, today: today, requireWorkingDay: true),
               isAfter(situation, hour: project.reminder.hour, minute: project.reminder.minute),
               let elapsed = ProjectMath.daysSinceLastActivity(project, today: today, calendar: situation.calendar),
               elapsed >= max(1, project.reminder.inactiveAfterDays) {
                notices.append(DueNotice(
                    key: "project-idle.\(project.id.uuidString).\(today.raw)",
                    kind: .projectInactive,
                    message: "You haven’t recorded activity on \(project.name) in \(elapsed) days."
                ))
            }
            if let deadline = project.deadline,
               isAfter(situation, hour: project.reminder.hour, minute: project.reminder.minute),
               !isQuiet(situation),
               let status = DeadlineCalculator.status(deadline: deadline, today: today, calendar: situation.calendar) {
                let lead = max(0, project.reminder.deadlineLeadDays)
                let within: Bool
                switch status {
                case .upcoming(let days): within = days <= lead
                case .dueToday: within = true
                case .overdue: within = false
                }
                if within {
                    let when: String
                    switch status {
                    case .upcoming(let days): when = days == 1 ? "one day" : "\(days) days"
                    case .dueToday: when = "today"
                    case .overdue: when = ""
                    }
                    notices.append(DueNotice(
                        key: "deadline.\(project.id.uuidString).\(deadline.raw)",
                        kind: .deadline,
                        message: "Your \(project.name) deadline is \(when) away."
                    ))
                }
            }
        }
        return notices
    }

    private static func goalNotices(_ situation: ReminderSituation) -> [DueNotice] {
        situation.goals.compactMap { goal in
            guard goal.reminderEnabled, goal.isComplete, !goal.isScheduled else { return nil }
            return DueNotice(
                key: "goal.\(goal.id.uuidString)",
                kind: .goalAchieved,
                message: "You’ve achieved \(goal.name)."
            )
        }
    }

    private static func challengeNotice(_ situation: ReminderSituation, today: DateKey) -> DueNotice? {
        guard let challenge = situation.challenge, challenge.reminderEnabled, challenge.isRunning, challenge.checklistOpen, !challenge.isRestDay else {
            return nil
        }
        guard passesSharedGates(situation, today: today, requireWorkingDay: true) else { return nil }
        guard isAfter(situation, hour: situation.reminderHour, minute: situation.reminderMinute) else { return nil }
        return DueNotice(
            key: "challenge.\(challenge.id.uuidString).\(today.raw)",
            kind: .challenge,
            message: "\(challenge.name) still has an open item for today."
        )
    }

    private static func learningStillPending(_ track: LearningTrack, situation: ReminderSituation, today: DateKey) -> Bool {
        guard let date = today.date(in: situation.calendar),
              let week = situation.calendar.dateInterval(of: .weekOfYear, for: date) else { return false }
        let completed = LearningMath.completedSessions(situation.sessions, track: track, in: week)
        if completed.count >= track.weeklySessionTarget { return false }
        let touchedToday = situation.sessions.contains { session in
            session.trackName == track.name && DateKey(date: session.endedAt ?? session.startedAt, calendar: situation.calendar) == today
        }
        return !touchedToday
    }

    private static func passesSharedGates(_ situation: ReminderSituation, today: DateKey, requireWorkingDay: Bool) -> Bool {
        if isQuiet(situation) { return false }
        if situation.rest.isRest(today, calendar: situation.calendar) { return false }
        if requireWorkingDay {
            let weekday = situation.calendar.component(.weekday, from: situation.now)
            if !situation.workingWeekdays.contains(weekday) { return false }
        }
        return true
    }

    private static func isQuiet(_ situation: ReminderSituation) -> Bool {
        let hour = situation.calendar.component(.hour, from: situation.now)
        let minute = situation.calendar.component(.minute, from: situation.now)
        return NotificationPolicy.isQuiet(hour: hour, minute: minute, startHour: situation.quietStartHour, endHour: situation.quietEndHour)
    }

    private static func isAfter(_ situation: ReminderSituation, hour: Int, minute: Int) -> Bool {
        let nowHour = situation.calendar.component(.hour, from: situation.now)
        let nowMinute = situation.calendar.component(.minute, from: situation.now)
        return nowHour > hour || (nowHour == hour && nowMinute >= minute)
    }

    private static func isBlocked(_ key: String, situation: ReminderSituation) -> Bool {
        guard let entry = situation.ledger.first(where: { $0.key == key }) else { return false }
        if let until = entry.snoozedUntil {
            return situation.now < until
        }
        return entry.sent
    }

    private static func clock(_ hour: Int, _ minute: Int) -> String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}
