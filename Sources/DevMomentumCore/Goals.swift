import Foundation

public enum GoalMetric: String, Codable, CaseIterable, Sendable, Identifiable {
    case dailyCommits
    case weeklyCommits
    case monthlyContributions
    case annualCommits
    case activeDays
    case learningSessions
    case learningHours
    case projectMilestones
    case openSourceContributions
    case completedExercises
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dailyCommits: return "Daily commits"
        case .weeklyCommits: return "Weekly commits"
        case .monthlyContributions: return "Monthly contributions"
        case .annualCommits: return "Annual commits"
        case .activeDays: return "Active development days"
        case .learningSessions: return "Learning sessions"
        case .learningHours: return "Learning hours"
        case .projectMilestones: return "Project milestones"
        case .openSourceContributions: return "Open-source contributions"
        case .completedExercises: return "Completed exercises"
        case .custom: return "Custom"
        }
    }

    public var defaultUnit: String {
        switch self {
        case .dailyCommits, .weeklyCommits, .annualCommits: return "commits"
        case .monthlyContributions, .openSourceContributions: return "contributions"
        case .activeDays: return "days"
        case .learningSessions: return "sessions"
        case .learningHours: return "hours"
        case .projectMilestones: return "milestones"
        case .completedExercises: return "exercises"
        case .custom: return "units"
        }
    }

    public var supportsAutomaticGitHub: Bool {
        switch self {
        case .dailyCommits, .weeklyCommits, .monthlyContributions, .annualCommits, .activeDays: return true
        case .learningSessions, .learningHours, .projectMilestones, .openSourceContributions, .completedExercises, .custom: return false
        }
    }
}

public enum GoalTracking: String, Codable, CaseIterable, Sendable, Identifiable {
    case automatic
    case manual

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .manual: return "Manual"
        }
    }
}

public enum GoalAssociation: Codable, Equatable, Hashable, Sendable {
    case overall
    case project(UUID)
    case track(UUID)
}

public struct EngineeringGoal: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var metric: GoalMetric
    public var target: Double
    public var manualProgress: Double
    public var start: DateKey
    public var end: DateKey?
    public var tracking: GoalTracking
    public var association: GoalAssociation
    public var reminderEnabled: Bool
    public var unit: String

    public init(
        id: UUID = UUID(),
        name: String,
        metric: GoalMetric,
        target: Double,
        manualProgress: Double = 0,
        start: DateKey,
        end: DateKey? = nil,
        tracking: GoalTracking,
        association: GoalAssociation = .overall,
        reminderEnabled: Bool = true,
        unit: String? = nil
    ) {
        self.id = id
        self.name = name
        self.metric = metric
        self.target = target
        self.manualProgress = manualProgress
        self.start = start
        self.end = end
        self.tracking = tracking
        self.association = association
        self.reminderEnabled = reminderEnabled
        self.unit = unit ?? metric.defaultUnit
    }
}

public enum GoalReadout: Equatable, Sendable {
    case scheduled(DateKey)
    case tracked(current: Double, fraction: Double, isComplete: Bool)
    case unavailable(String)
}

public struct GoalEvidence: Sendable {
    public var today: DateKey
    public var calendar: Calendar
    public var verifiedCommits: Int?
    public var contributionDays: [DateKey: Int]
    public var cachedYears: Set<Int>
    public var annualCommitContributions: Int?
    public var annualYear: Int?
    public var sessions: [StudySession]
    public var projects: [EngineeringProject]
    public var tracks: [LearningTrack]
    public var verifiedWeekCommits: Int?
    public var weekFrom: DateKey?
    public var weekThrough: DateKey?

    public init(
        today: DateKey,
        calendar: Calendar,
        verifiedCommits: Int?,
        contributionDays: [DateKey: Int],
        cachedYears: Set<Int>,
        annualCommitContributions: Int?,
        annualYear: Int?,
        sessions: [StudySession],
        projects: [EngineeringProject],
        tracks: [LearningTrack] = [],
        verifiedWeekCommits: Int? = nil,
        weekFrom: DateKey? = nil,
        weekThrough: DateKey? = nil
    ) {
        self.today = today
        self.calendar = calendar
        self.verifiedCommits = verifiedCommits
        self.contributionDays = contributionDays
        self.cachedYears = cachedYears
        self.annualCommitContributions = annualCommitContributions
        self.annualYear = annualYear
        self.sessions = sessions
        self.projects = projects
        self.tracks = tracks
        self.verifiedWeekCommits = verifiedWeekCommits
        self.weekFrom = weekFrom
        self.weekThrough = weekThrough
    }
}

public struct CommitRangeCache: Codable, Equatable, Sendable, Identifiable {
    public var key: String
    public var from: DateKey
    public var through: DateKey
    public var commits: Int

    public var id: String { key }

    public init(key: String, from: DateKey, through: DateKey, commits: Int) {
        self.key = key
        self.from = from
        self.through = through
        self.commits = commits
    }
}

public enum GoalEvaluation {
    public static func readout(_ goal: EngineeringGoal, evidence: GoalEvidence) -> GoalReadout {
        if evidence.today < goal.start {
            return .scheduled(goal.start)
        }
        if goal.tracking == .automatic, let current = localAutomatic(goal, evidence: evidence) {
            return manualOrTracked(goal, current: current)
        }
        let periodEnded = goal.end.map { evidence.today > $0 } ?? false
        if periodEnded && (goal.metric == .dailyCommits || goal.tracking == .manual) {
            return manualOrTracked(goal, current: goal.manualProgress)
        }
        if goal.tracking == .manual || !goal.metric.supportsAutomaticGitHub {
            let current = goal.tracking == .automatic ? localAutomatic(goal, evidence: evidence) : goal.manualProgress
            return manualOrTracked(goal, current: current ?? goal.manualProgress)
        }
        switch goal.metric {
        case .dailyCommits:
            guard evidence.today >= goal.start, goal.end.map({ evidence.today <= $0 }) ?? true else {
                return manualOrTracked(goal, current: goal.manualProgress)
            }
            guard let commits = evidence.verifiedCommits else {
                return .unavailable("Today’s commit count is not verified. DevMomentum will not use zero.")
            }
            return manualOrTracked(goal, current: Double(commits))
        case .monthlyContributions:
            return contributions(in: evidence.today, goal: goal, evidence: evidence, component: .month)
        case .annualCommits:
            guard let year = goal.start.year, evidence.annualYear == year, let total = evidence.annualCommitContributions else {
                return .unavailable("The annual commit total for this goal’s year is not in the cache.")
            }
            return manualOrTracked(goal, current: Double(total))
        case .activeDays:
            return activeDays(goal, evidence: evidence)
        case .weeklyCommits:
            guard let commits = evidence.verifiedWeekCommits,
                  let from = evidence.weekFrom,
                  let through = evidence.weekThrough,
                  evidence.today >= from,
                  evidence.today <= through,
                  from >= goal.start,
                  goal.end.map({ through <= $0 }) ?? true else {
                return .unavailable("This week’s GitHub commit total is not in the cache. DevMomentum will not use zero.")
            }
            return manualOrTracked(goal, current: Double(commits))
        case .learningSessions, .learningHours, .projectMilestones, .completedExercises:
            return manualOrTracked(goal, current: localAutomatic(goal, evidence: evidence) ?? goal.manualProgress)
        case .openSourceContributions, .custom:
            return manualOrTracked(goal, current: goal.manualProgress)
        }
    }

    private static func manualOrTracked(_ goal: EngineeringGoal, current: Double) -> GoalReadout {
        let safe = max(0, current)
        guard goal.target > 0 else {
            return .tracked(current: safe, fraction: 0, isComplete: false)
        }
        return .tracked(current: safe, fraction: safe / goal.target, isComplete: safe >= goal.target)
    }

    private static func localAutomatic(_ goal: EngineeringGoal, evidence: GoalEvidence) -> Double? {
        switch goal.metric {
        case .learningSessions:
            return Double(sessions(goal, evidence: evidence).count)
        case .learningHours:
            return LearningMath.hours(sessions(goal, evidence: evidence))
        case .projectMilestones:
            var seen: Set<UUID> = []
            let milestones = scopedProjects(goal, evidence: evidence).flatMap(\.milestones).filter { milestone in
                guard milestone.isComplete, !milestone.isBaseline, seen.insert(milestone.id).inserted else { return false }
                if let completed = milestone.completedOn {
                    guard completed >= goal.start else { return false }
                    if let end = goal.end, completed > end { return false }
                    return true
                }
                return goal.end == nil
            }
            return Double(milestones.count)
        case .completedExercises:
            return Double(scopedTracks(goal, evidence: evidence).reduce(0) { $0 + completedExerciseCount($1) })
        default:
            return nil
        }
    }

    private static func sessions(_ goal: EngineeringGoal, evidence: GoalEvidence) -> [StudySession] {
        var seen: Set<UUID> = []
        return evidence.sessions.filter { session in
            guard seen.insert(session.id).inserted else { return false }
            guard session.state == .completed, let ended = session.endedAt else { return false }
            let day = DateKey(date: ended, calendar: evidence.calendar)
            guard day >= goal.start, goal.end.map({ day <= $0 }) ?? true else { return false }
            if case .track(let id) = goal.association {
                guard let name = evidence.tracks.first(where: { $0.id == id })?.name else { return false }
                return session.trackName == name
            }
            return true
        }
    }

    public static func pace(_ goal: EngineeringGoal, current: Double, today: DateKey, calendar: Calendar) -> PaceComparison {
        guard let end = goal.end, today >= goal.start else {
            return PaceComparison(expected: 0, actual: current)
        }
        guard let startDate = goal.start.date(in: calendar),
              let endDate = end.date(in: calendar),
              let currentDate = min(today, end).date(in: calendar) else {
            return PaceComparison(expected: 0, actual: current)
        }
        let span = calendar.dateComponents([.day], from: startDate, to: endDate).day ?? 0
        let elapsed = calendar.dateComponents([.day], from: startDate, to: currentDate).day ?? 0
        let fraction = span <= 0 ? 1 : min(max(Double(elapsed) / Double(span), 0), 1)
        return PaceComparison(expected: fraction * max(goal.target, 0), actual: current)
    }

    private static func completedExerciseCount(_ track: LearningTrack) -> Int {
        track.topics.reduce(0) { count, topic in
            let direct = topic.exercises.filter { $0.isComplete && !$0.isBaseline }.count
            let nested = topic.subtopics.flatMap(\.exercises).filter { $0.isComplete && !$0.isBaseline }.count
            return count + direct + nested
        }
    }

    private static func scopedTracks(_ goal: EngineeringGoal, evidence: GoalEvidence) -> [LearningTrack] {
        if case .track(let id) = goal.association {
            return evidence.tracks.filter { $0.id == id }
        }
        return evidence.tracks
    }

    private static func scopedProjects(_ goal: EngineeringGoal, evidence: GoalEvidence) -> [EngineeringProject] {
        if case .project(let id) = goal.association {
            return evidence.projects.filter { $0.id == id }
        }
        return evidence.projects
    }

    private static func contributions(in day: DateKey, goal: EngineeringGoal, evidence: GoalEvidence, component: Calendar.Component) -> GoalReadout {
        let focus = min(day, goal.end ?? day)
        guard let date = focus.date(in: evidence.calendar),
              let interval = evidence.calendar.dateInterval(of: component, for: date),
              let year = focus.year else {
            return .unavailable("The month could not be resolved on this calendar.")
        }
        guard evidence.cachedYears.contains(year) else {
            return .unavailable("That month is not in the contribution cache, so it is not shown as zero.")
        }
        var total = 0
        var cursor = interval.start
        while cursor < interval.end {
            let key = DateKey(date: cursor, calendar: evidence.calendar)
            if key >= goal.start, goal.end.map({ key <= $0 }) ?? true, key <= evidence.today {
                guard let count = evidence.contributionDays[key] else {
                    return .unavailable("A day in this month is missing from the cache. The month is not filled with zeros.")
                }
                total += count
            }
            guard let next = evidence.calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return manualOrTracked(goal, current: Double(total))
    }

    private static func activeDays(_ goal: EngineeringGoal, evidence: GoalEvidence) -> GoalReadout {
        guard let year = evidence.today.year, evidence.cachedYears.contains(year) else {
            return .unavailable("Active days need a cached contribution calendar. Missing days are not counted as inactive.")
        }
        let count = evidence.contributionDays.reduce(0) { partial, entry in
            guard entry.value > 0, entry.key >= goal.start, entry.key <= evidence.today else { return partial }
            if let end = goal.end, entry.key > end { return partial }
            return partial + 1
        }
        return manualOrTracked(goal, current: Double(count))
    }
}
