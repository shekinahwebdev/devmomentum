import Foundation

public struct ChallengeGoal: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var target: Double
    public var progress: Double
    public var unit: String
    public var kind: ChallengeGoalKind?
    /// When set, learning-related goals count only these tracks. Empty or nil means all tracks.
    public var trackFilterIDs: [UUID]

    public init(
        id: String,
        name: String,
        target: Double,
        progress: Double,
        unit: String,
        kind: ChallengeGoalKind? = nil,
        trackFilterIDs: [UUID] = []
    ) {
        self.id = id
        self.name = name
        self.target = target
        self.progress = progress
        self.unit = unit
        self.kind = kind
        self.trackFilterIDs = trackFilterIDs
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, target, progress, unit, kind, trackFilterIDs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        target = try container.decode(Double.self, forKey: .target)
        progress = try container.decodeIfPresent(Double.self, forKey: .progress) ?? 0
        unit = try container.decode(String.self, forKey: .unit)
        kind = try container.decodeIfPresent(ChallengeGoalKind.self, forKey: .kind)
        trackFilterIDs = try container.decodeIfPresent([UUID].self, forKey: .trackFilterIDs) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(target, forKey: .target)
        try container.encode(progress, forKey: .progress)
        try container.encode(unit, forKey: .unit)
        try container.encodeIfPresent(kind, forKey: .kind)
        if !trackFilterIDs.isEmpty {
            try container.encode(trackFilterIDs, forKey: .trackFilterIDs)
        }
    }
}

public enum ChallengeActivationPolicy: String, Codable, Sendable {
    /// The user may approve before the start date. The challenge runs only inside its dates.
    case armBeforeStart
    /// Approval is refused until the start date. Configuration can still be saved.
    case onlyOnOrAfterStart
}

public struct ChallengeDraft: Codable, Equatable, Sendable {
    public var name: String
    public var summary: String
    public var motivation: String
    public var successCriteria: String
    public var starts: DateKey
    public var ends: DateKey
    public var goals: [ChallengeGoal]
    public var checklistItems: [ChallengeChecklistItem]
    public var reviewFrequency: ChallengeReviewFrequency
    public var isActive: Bool
    public var activation: ChallengeActivationPolicy

    public init(
        name: String,
        summary: String = "",
        motivation: String = "",
        successCriteria: String = "",
        starts: DateKey,
        ends: DateKey,
        goals: [ChallengeGoal],
        checklistItems: [ChallengeChecklistItem] = [],
        reviewFrequency: ChallengeReviewFrequency = .weekly,
        isActive: Bool,
        activation: ChallengeActivationPolicy = .armBeforeStart
    ) {
        self.name = name
        self.summary = summary
        self.motivation = motivation
        self.successCriteria = successCriteria
        self.starts = starts
        self.ends = ends
        self.goals = goals
        self.checklistItems = checklistItems
        self.reviewFrequency = reviewFrequency
        self.isActive = isActive
        self.activation = activation
    }

    private enum CodingKeys: String, CodingKey {
        case name, summary, motivation, successCriteria, starts, ends, goals, checklistItems, reviewFrequency, isActive, activation
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        motivation = try container.decodeIfPresent(String.self, forKey: .motivation) ?? ""
        successCriteria = try container.decodeIfPresent(String.self, forKey: .successCriteria) ?? ""
        starts = try container.decode(DateKey.self, forKey: .starts)
        ends = try container.decode(DateKey.self, forKey: .ends)
        goals = try container.decode([ChallengeGoal].self, forKey: .goals)
        checklistItems = try container.decodeIfPresent([ChallengeChecklistItem].self, forKey: .checklistItems) ?? []
        reviewFrequency = try container.decodeIfPresent(ChallengeReviewFrequency.self, forKey: .reviewFrequency) ?? .weekly
        isActive = try container.decode(Bool.self, forKey: .isActive)
        activation = try container.decodeIfPresent(ChallengeActivationPolicy.self, forKey: .activation) ?? .armBeforeStart
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(summary, forKey: .summary)
        try container.encode(motivation, forKey: .motivation)
        try container.encode(successCriteria, forKey: .successCriteria)
        try container.encode(starts, forKey: .starts)
        try container.encode(ends, forKey: .ends)
        try container.encode(goals, forKey: .goals)
        try container.encode(checklistItems, forKey: .checklistItems)
        try container.encode(reviewFrequency, forKey: .reviewFrequency)
        try container.encode(isActive, forKey: .isActive)
        try container.encode(activation, forKey: .activation)
    }
}

public struct ChallengeProgress: Equatable, Sendable {
    public var fraction: Double
    public var completedCount: Int
    public var remainingCount: Int
    public var daysRemaining: Int?
    public var goalFractions: [String: Double]

    public init(fraction: Double, completedCount: Int, remainingCount: Int, daysRemaining: Int?, goalFractions: [String: Double]) {
        self.fraction = fraction
        self.completedCount = completedCount
        self.remainingCount = remainingCount
        self.daysRemaining = daysRemaining
        self.goalFractions = goalFractions
    }
}

/// Fixed-date personal challenges retained for tests and existing user data compatibility. Not used for seeding new installs.
public enum LegacyChallengeFixtures {
    private static func requiredKey(_ raw: String) -> DateKey {
        guard let key = DateKey(raw: raw) else {
            preconditionFailure("Challenge date \(raw) is not a calendar day.")
        }
        return key
    }

    public static func december2026() -> ChallengeDraft {
        ChallengeDraft(
            name: "December 2026 — Engineering Focus",
            starts: requiredKey("2026-12-01"),
            ends: requiredKey("2026-12-31"),
            goals: [
                ChallengeGoal(id: "active-days", name: "Active engineering days", target: 26, progress: 0, unit: "days"),
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 50, progress: 0, unit: "commits"),
                ChallengeGoal(id: "python-sessions", name: "Python learning sessions", target: 20, progress: 0, unit: "sessions"),
                ChallengeGoal(id: "coding-hours", name: "Independent coding", target: 25, progress: 0, unit: "hours"),
                ChallengeGoal(id: "ml-hours", name: "Machine learning exploration", target: 5, progress: 0, unit: "hours"),
                ChallengeGoal(id: "articles", name: "Technical articles", target: 2, progress: 0, unit: "articles"),
                ChallengeGoal(id: "milestones", name: "Personal project milestones", target: 2, progress: 0, unit: "milestones"),
                ChallengeGoal(id: "reviews", name: "Weekly progress reviews", target: 4, progress: 0, unit: "reviews"),
                ChallengeGoal(id: "rest-days", name: "Planned rest days", target: 5, progress: 0, unit: "days")
            ],
            isActive: false,
            activation: .armBeforeStart
        )
    }

    public static func year2027() -> ChallengeDraft {
        ChallengeDraft(
            name: "2027 — The Year of Intentional Engineering",
            starts: requiredKey("2027-01-01"),
            ends: requiredKey("2027-12-31"),
            goals: [
                ChallengeGoal(id: "commits", name: "Annual commit target", target: 0, progress: 0, unit: "commits"),
                ChallengeGoal(id: "active-days", name: "Annual active development days", target: 0, progress: 0, unit: "days"),
                ChallengeGoal(id: "learning-hours", name: "Learning hours", target: 0, progress: 0, unit: "hours"),
                ChallengeGoal(id: "python", name: "Python practice sessions", target: 0, progress: 0, unit: "sessions"),
                ChallengeGoal(id: "ml-projects", name: "Machine learning projects", target: 0, progress: 0, unit: "projects"),
                ChallengeGoal(id: "oss", name: "Open-source contributions", target: 0, progress: 0, unit: "contributions"),
                ChallengeGoal(id: "articles", name: "Technical articles", target: 0, progress: 0, unit: "articles"),
                ChallengeGoal(id: "products", name: "Personal products completed", target: 0, progress: 0, unit: "products")
            ],
            isActive: false,
            activation: .onlyOnOrAfterStart
        )
    }
}

public enum ChallengeMath {
    /// Each goal has equal weight. Fractions are capped at 1 so one large goal cannot hide the others.
    public static func progress(of draft: ChallengeDraft, on today: DateKey, calendar: Calendar) -> ChallengeProgress {
        let fractions = Dictionary(uniqueKeysWithValues: draft.goals.map { goal in
            (goal.id, goal.target > 0 ? min(max(goal.progress, 0) / goal.target, 1) : 0)
        })
        let fraction = fractions.isEmpty ? 0 : fractions.values.reduce(0, +) / Double(fractions.count)
        let completed = draft.goals.filter { $0.target > 0 && $0.progress >= $0.target }.count
        let remaining = draft.goals.count - completed
        return ChallengeProgress(
            fraction: fraction,
            completedCount: completed,
            remainingCount: remaining,
            daysRemaining: daysRemaining(from: today, to: draft.ends, calendar: calendar),
            goalFractions: fractions
        )
    }

    private static func daysRemaining(from today: DateKey, to end: DateKey, calendar: Calendar) -> Int? {
        guard let status = DeadlineCalculator.status(deadline: end, today: today, calendar: calendar) else { return nil }
        switch status {
        case .upcoming(let days): return days
        case .dueToday: return 0
        case .overdue: return 0
        }
    }
}

public struct ChallengeDayCheck: Codable, Equatable, Sendable, Identifiable {
    public var date: DateKey
    public var note: String
    public var didEngineering: Bool
    public var didLearning: Bool
    public var isRest: Bool
    /// Custom checklist item completions keyed by item id. Historical keys are preserved when items are removed.
    public var itemCompletions: [String: Bool]

    public var id: String { date.raw }

    public init(
        date: DateKey,
        note: String = "",
        didEngineering: Bool = false,
        didLearning: Bool = false,
        isRest: Bool = false,
        itemCompletions: [String: Bool] = [:]
    ) {
        self.date = date
        self.note = note
        self.didEngineering = didEngineering
        self.didLearning = didLearning
        self.isRest = isRest
        self.itemCompletions = itemCompletions
    }

    private enum CodingKeys: String, CodingKey {
        case date, note, didEngineering, didLearning, isRest, itemCompletions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try container.decode(DateKey.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        didEngineering = try container.decodeIfPresent(Bool.self, forKey: .didEngineering) ?? false
        didLearning = try container.decodeIfPresent(Bool.self, forKey: .didLearning) ?? false
        isRest = try container.decodeIfPresent(Bool.self, forKey: .isRest) ?? false
        itemCompletions = try container.decodeIfPresent([String: Bool].self, forKey: .itemCompletions) ?? [:]
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(date, forKey: .date)
        try container.encode(note, forKey: .note)
        try container.encode(didEngineering, forKey: .didEngineering)
        try container.encode(didLearning, forKey: .didLearning)
        try container.encode(isRest, forKey: .isRest)
        if !itemCompletions.isEmpty {
            try container.encode(itemCompletions, forKey: .itemCompletions)
        }
    }
}

public enum ChallengeReviewKind: String, Codable, Sendable {
    case weekly
    case quarterly
    case monthlyCheckpoint
}

public struct ChallengeReview: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var kind: ChallengeReviewKind
    public var note: String
    public var isComplete: Bool

    public init(id: String, title: String, kind: ChallengeReviewKind, note: String = "", isComplete: Bool = false) {
        self.id = id
        self.title = title
        self.kind = kind
        self.note = note
        self.isComplete = isComplete
    }
}

public struct ChallengePlan: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var draft: ChallengeDraft
    public var approved: Bool
    public var checks: [ChallengeDayCheck]
    public var reviews: [ChallengeReview]
    public var reminderEnabled: Bool
    public var archived: Bool
    public var userCompletedAt: DateKey?

    public var isRunning: Bool { draft.isActive }

    public init(
        id: UUID = UUID(),
        draft: ChallengeDraft,
        approved: Bool = false,
        checks: [ChallengeDayCheck] = [],
        reviews: [ChallengeReview]? = nil,
        reminderEnabled: Bool = true,
        archived: Bool = false,
        userCompletedAt: DateKey? = nil
    ) {
        self.id = id
        self.draft = draft
        self.approved = approved
        self.checks = checks
        self.reviews = reviews ?? ChallengePlan.defaultReviews(for: draft)
        self.reminderEnabled = reminderEnabled
        self.archived = archived
        self.userCompletedAt = userCompletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, draft, approved, checks, reviews, reminderEnabled, archived, userCompletedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        draft = try container.decode(ChallengeDraft.self, forKey: .draft)
        approved = try container.decode(Bool.self, forKey: .approved)
        checks = try container.decodeIfPresent([ChallengeDayCheck].self, forKey: .checks) ?? []
        reviews = try container.decodeIfPresent([ChallengeReview].self, forKey: .reviews) ?? ChallengePlan.defaultReviews(for: draft)
        reminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? true
        archived = try container.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        userCompletedAt = try container.decodeIfPresent(DateKey.self, forKey: .userCompletedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(draft, forKey: .draft)
        try container.encode(approved, forKey: .approved)
        try container.encode(checks, forKey: .checks)
        try container.encode(reviews, forKey: .reviews)
        try container.encode(reminderEnabled, forKey: .reminderEnabled)
        if archived {
            try container.encode(archived, forKey: .archived)
        }
        try container.encodeIfPresent(userCompletedAt, forKey: .userCompletedAt)
    }

    public static func december2026() -> ChallengePlan {
        ChallengePlan(draft: LegacyChallengeFixtures.december2026())
    }

    public static func year2027() -> ChallengePlan {
        ChallengePlan(draft: LegacyChallengeFixtures.year2027())
    }

    public static func make(from draft: ChallengeDraft) -> ChallengePlan {
        ChallengePlan(draft: draft)
    }

    private static func defaultReviews(for draft: ChallengeDraft) -> [ChallengeReview] {
        if draft.activation == .onlyOnOrAfterStart {
            let quarters = (1...4).map {
                ChallengeReview(id: "q\($0)", title: "Q\($0) review", kind: .quarterly)
            }
            let months = (1...12).map {
                ChallengeReview(id: "month-\($0)", title: "Month \($0) checkpoint", kind: .monthlyCheckpoint)
            }
            return quarters + months
        }
        let count = Int(draft.goals.first { $0.id == "reviews" }?.target ?? 4)
        return (1...max(count, 1)).map {
            ChallengeReview(id: "week-\($0)", title: "Week \($0) review", kind: .weekly)
        }
    }
}

public struct PaceComparison: Equatable, Sendable {
    public var expected: Double
    public var actual: Double

    public init(expected: Double, actual: Double) {
        self.expected = expected
        self.actual = actual
    }
}

public enum ChallengeMigration {
    private static let legacyDecemberTargets = [26.0, 20, 20, 2, 2, 4, 5]

    /// Legacy helper for tests. Does not run on application launch.
    public static func updatingUnstartedDecember(_ plan: ChallengePlan) -> ChallengePlan {
        guard plan.draft.name == LegacyChallengeFixtures.december2026().name, !plan.approved else { return plan }
        guard plan.draft.goals.map(\.target) == legacyDecemberTargets else { return plan }
        var copy = plan
        copy.draft.goals = LegacyChallengeFixtures.december2026().goals
        return copy
    }
}

public typealias ChallengeTemplates = LegacyChallengeFixtures

public enum ChallengeActivation {
    public static func running(_ plan: ChallengePlan, today: DateKey) -> Bool {
        plan.approved && today >= plan.draft.starts && today <= plan.draft.ends
    }

    public static func canApprove(_ plan: ChallengePlan, today: DateKey) -> Bool {
        guard today <= plan.draft.ends else { return false }
        switch plan.draft.activation {
        case .armBeforeStart:
            return true
        case .onlyOnOrAfterStart:
            return today >= plan.draft.starts
        }
    }

    /// Approval never turns a future challenge on before its start date.
    public static func applyingApproval(_ plan: ChallengePlan, today: DateKey) -> ChallengePlan? {
        guard canApprove(plan, today: today) else { return nil }
        var copy = plan
        copy.approved = true
        copy.draft.isActive = running(copy, today: today)
        return copy
    }

    public static func refreshed(_ plan: ChallengePlan, today: DateKey) -> ChallengePlan {
        var copy = plan
        copy.draft.isActive = running(copy, today: today)
        return copy
    }
}

public enum ChallengeCalendarBuilder {
    public static func days(of plan: ChallengePlan, today: DateKey, calendar: Calendar) -> [ChallengeDayCheck] {
        var cursor: DateKey? = plan.draft.starts
        var results: [ChallengeDayCheck] = []
        var guardrail = 0
        while let day = cursor, day <= plan.draft.ends, guardrail < 400 {
            guardrail += 1
            let existing = plan.checks.first { $0.date == day }
            results.append(existing ?? ChallengeDayCheck(date: day))
            cursor = day.addingDays(1, calendar: calendar)
        }
        return results
    }
}

public struct ChallengeCommitWindow: Codable, Equatable, Sendable, Identifiable {
    public var challengeID: UUID
    public var from: DateKey
    public var through: DateKey
    public var commitContributions: Int
    public var verifiedAt: Date

    public var id: UUID { challengeID }

    public init(challengeID: UUID, from: DateKey, through: DateKey, commitContributions: Int, verifiedAt: Date) {
        self.challengeID = challengeID
        self.from = from
        self.through = through
        self.commitContributions = commitContributions
        self.verifiedAt = verifiedAt
    }
}

public struct ChallengeEvidence: Equatable, Sendable {
    public var sessions: [StudySession]
    public var tracks: [LearningTrack]
    public var projects: [EngineeringProject]
    /// GitHub `totalCommitContributions` for this challenge’s dates. Nil means the window was not verified.
    public var verifiedCommits: Int?
    public var verifiedThrough: DateKey?
    public var contributionDays: [DateKey: Int]
    public var today: DateKey
    public var calendar: Calendar

    public init(
        sessions: [StudySession] = [],
        tracks: [LearningTrack] = [],
        projects: [EngineeringProject] = [],
        verifiedCommits: Int? = nil,
        verifiedThrough: DateKey? = nil,
        contributionDays: [DateKey: Int] = [:],
        today: DateKey? = nil,
        calendar: Calendar = .current
    ) {
        self.sessions = sessions
        self.tracks = tracks
        self.projects = projects
        self.verifiedCommits = verifiedCommits
        self.verifiedThrough = verifiedThrough
        self.contributionDays = contributionDays
        self.calendar = calendar
        self.today = today ?? DateKey(date: Date(), calendar: calendar)
    }

    public static var none: ChallengeEvidence { ChallengeEvidence() }
}

public enum ChallengeScoring {
    public static func isAutomatic(_ goalID: String) -> Bool {
        let stub = ChallengeGoal(id: goalID, name: "", target: 0, progress: 0, unit: "")
        return isAutomatic(stub)
    }

    public static func isAutomatic(_ goal: ChallengeGoal) -> Bool {
        ChallengeGoalKindResolver.isAutomatic(goal)
    }

    public static func countsTowardTotal(_ goal: ChallengeGoal, evidence: ChallengeEvidence) -> Bool {
        if goal.id == "commits" || ChallengeGoalKindResolver.resolvedKind(for: goal) == .commits {
            return evidence.verifiedCommits != nil
        }
        return true
    }

    public static func explanation(for goalID: String, evidence: ChallengeEvidence) -> String {
        explanation(for: ChallengeGoal(id: goalID, name: "", target: 0, progress: 0, unit: ""), evidence: evidence)
    }

    public static func explanation(for goal: ChallengeGoal, evidence: ChallengeEvidence) -> String {
        if ChallengeGoalKindResolver.isLegacyLanguageGoal(goal) {
            switch goal.id {
            case "python-sessions", "python":
                return "Legacy goal: completed study sessions on tracks whose names contain Python, inside challenge dates."
            case "ml-hours":
                return "Legacy goal: hours from tracks whose names contain Machine Learning, inside challenge dates."
            default:
                break
            }
        }
        if let kind = ChallengeGoalKindResolver.resolvedKind(for: goal), goal.kind != nil || kind != .manual {
            return explanation(for: kind, trackFilter: goal.trackFilterIDs, evidence: evidence)
        }
        switch goal.id {
        case "commits":
            if let through = evidence.verifiedThrough, evidence.verifiedCommits != nil {
                return "GitHub counted commits from the challenge start through \(through.raw). Pull requests, issues, reviews, and contribution-day totals are not included."
            }
            return "GitHub has not verified commits inside this challenge. This goal is left out of the percentage and is not treated as zero."
        case "python-sessions", "python":
            return "Each completed study session on a track whose name contains Python counts once, on the day it ended, inside the challenge dates."
        case "coding-hours":
            return "Hours from completed study sessions inside the challenge dates. A Machine Learning session’s hours are counted only in the machine-learning goal."
        case "learning-hours":
            return "Hours from every completed study session that ended inside the challenge dates."
        case "ml-hours":
            return "Hours from completed study sessions on a track whose name contains Machine Learning. Those hours are not also added to independent coding."
        case "milestones":
            return "Project milestones marked complete on a date inside the challenge. A milestone with no completion date is not counted."
        case "active-days":
            return "Days marked as engineering work on the checklist. An annual challenge counts each day once when GitHub recorded a contribution or you recorded study, project work, or a completed milestone."
        case "rest-days":
            return "Days marked as rest on the checklist."
        case "reviews":
            return "Weekly reviews marked complete."
        case "oss", "articles", "products", "ml-projects":
            return "This number is recorded on the challenge. It is not added on top of an automatic count."
        default:
            return "This number is recorded on the challenge. It is not added on top of an automatic count."
        }
    }

    private static func explanation(for kind: ChallengeGoalKind, trackFilter: [UUID], evidence: ChallengeEvidence) -> String {
        let trackNote = trackFilter.isEmpty ? "all learning tracks" : "selected learning tracks"
        switch kind {
        case .commits:
            if let through = evidence.verifiedThrough, evidence.verifiedCommits != nil {
                return "GitHub counted commits through \(through.raw)."
            }
            return "GitHub has not verified commits for this window. Excluded from overall percent, not treated as zero."
        case .activeCodingDays:
            return "Active engineering days from checklist marks or recorded activity inside the challenge."
        case .codingHours:
            return "Hours from completed study sessions inside the challenge dates. Legacy December challenges exclude Machine Learning track hours from this goal."
        case .focusHours:
            return "Hours from completed focus-timer sessions (sessions started with a planned duration). Other study time is not included."
        case .learningHours:
            return "Learning hours from completed sessions on \(trackNote)."
        case .learningSessions:
            return "Completed learning sessions on \(trackNote) that ended inside the challenge."
        case .milestones:
            return "Project milestones completed inside the challenge dates."
        case .restDays:
            return "Days marked as rest on the checklist."
        case .weeklyReviews:
            return "Weekly reviews marked complete."
        case .completedProjects:
            return "Projects marked completed with activity inside the challenge window."
        case .completedTopics:
            return "Learning topics marked completed inside the challenge."
        case .completedModules:
            return "Learning modules fully completed inside the challenge."
        case .customChecklistCompletions:
            return "Checklist items marked complete across the challenge calendar."
        case .manual:
            return "You record progress manually on the challenge detail page."
        }
    }

    public static func displayedGoals(_ plan: ChallengePlan, evidence: ChallengeEvidence = .none) -> [ChallengeGoal] {
        let activity = ChallengeActivity.measure(evidence, plan: plan)
        return plan.draft.goals.map { goal in
            var copy = goal
            applyLegacyScoring(&copy, plan: plan, evidence: evidence, activity: activity)
            if goal.kind != nil, let kind = ChallengeGoalKindResolver.resolvedKind(for: goal) {
                applyKindScoring(&copy, kind: kind, plan: plan, evidence: evidence, activity: activity)
            } else if !legacyGoalIDs.contains(goal.id), let kind = ChallengeGoalKindResolver.resolvedKind(for: goal) {
                applyKindScoring(&copy, kind: kind, plan: plan, evidence: evidence, activity: activity)
            }
            return copy
        }
    }

    private static let legacyGoalIDs: Set<String> = [
        "active-days", "rest-days", "reviews", "commits", "python-sessions", "python",
        "coding-hours", "learning-hours", "ml-hours", "milestones"
    ]

    private static func applyLegacyScoring(
        _ goal: inout ChallengeGoal,
        plan: ChallengePlan,
        evidence: ChallengeEvidence,
        activity: ChallengeActivity.Measurement
    ) {
        switch goal.id {
        case "active-days":
            if plan.draft.activation == .onlyOnOrAfterStart {
                goal.progress = Double(ChallengeActivity.engineeringDays(evidence, plan: plan).count)
            } else {
                goal.progress = Double(plan.checks.filter(\.didEngineering).count)
            }
        case "rest-days":
            goal.progress = Double(plan.checks.filter(\.isRest).count)
        case "reviews":
            goal.progress = Double(plan.reviews.filter { $0.kind == .weekly && $0.isComplete }.count)
        case "commits":
            if let commits = evidence.verifiedCommits {
                goal.progress = Double(commits)
            }
        case "python-sessions", "python":
            goal.progress = Double(activity.pythonSessions)
        case "coding-hours":
            goal.progress = activity.codingHours
        case "learning-hours":
            goal.progress = activity.learningHours
        case "ml-hours":
            goal.progress = activity.machineLearningHours
        case "milestones":
            goal.progress = Double(activity.milestones)
        default:
            break
        }
    }

    private static func applyKindScoring(
        _ goal: inout ChallengeGoal,
        kind: ChallengeGoalKind,
        plan: ChallengePlan,
        evidence: ChallengeEvidence,
        activity: ChallengeActivity.Measurement
    ) {
        switch kind {
        case .commits:
            if let commits = evidence.verifiedCommits {
                goal.progress = Double(commits)
            }
        case .activeCodingDays:
            if plan.draft.activation == .onlyOnOrAfterStart {
                goal.progress = Double(ChallengeActivity.engineeringDays(evidence, plan: plan).count)
            } else {
                goal.progress = Double(plan.checks.filter(\.didEngineering).count)
            }
        case .restDays:
            goal.progress = Double(plan.checks.filter(\.isRest).count)
        case .weeklyReviews:
            goal.progress = Double(plan.reviews.filter { $0.kind == .weekly && $0.isComplete }.count)
        case .codingHours:
            goal.progress = ChallengeActivity.codingHoursFiltered(evidence, plan: plan, trackFilter: goal.trackFilterIDs)
        case .focusHours:
            goal.progress = ChallengeActivity.focusHours(evidence, plan: plan)
        case .learningHours:
            goal.progress = ChallengeActivity.learningHoursFiltered(evidence, plan: plan, trackFilter: goal.trackFilterIDs)
        case .learningSessions:
            goal.progress = Double(ChallengeActivity.learningSessions(evidence, plan: plan, trackFilter: goal.trackFilterIDs))
        case .milestones:
            goal.progress = Double(activity.milestones)
        case .completedProjects:
            goal.progress = Double(ChallengeActivity.completedProjects(evidence, plan: plan))
        case .completedTopics:
            goal.progress = Double(ChallengeActivity.completedTopics(evidence, plan: plan, trackFilter: goal.trackFilterIDs))
        case .completedModules:
            goal.progress = Double(ChallengeActivity.completedModules(evidence, plan: plan, trackFilter: goal.trackFilterIDs))
        case .customChecklistCompletions:
            goal.progress = Double(ChallengeActivity.customChecklistCompletions(plan))
        case .manual:
            break
        }
    }

    public static func countedGoals(_ plan: ChallengePlan, evidence: ChallengeEvidence = .none) -> [ChallengeGoal] {
        displayedGoals(plan, evidence: evidence).filter { countsTowardTotal($0, evidence: evidence) }
    }

    public static func pace(goal: ChallengeGoal, plan: ChallengePlan, today: DateKey, calendar: Calendar, evidence: ChallengeEvidence = .none) -> PaceComparison {
        let actual = displayedGoals(plan, evidence: evidence).first { $0.id == goal.id }?.progress ?? goal.progress
        guard today >= plan.draft.starts else {
            return PaceComparison(expected: 0, actual: actual)
        }
        guard let start = plan.draft.starts.date(in: calendar),
              let end = plan.draft.ends.date(in: calendar),
              let current = min(today, plan.draft.ends).date(in: calendar) else {
            return PaceComparison(expected: 0, actual: actual)
        }
        let span = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        let elapsed = calendar.dateComponents([.day], from: start, to: current).day ?? 0
        let fraction = span <= 0 ? 1 : min(max(Double(elapsed) / Double(span), 0), 1)
        return PaceComparison(expected: fraction * max(goal.target, 0), actual: actual)
    }
}

enum ChallengeActivity {
    struct Measurement {
        var pythonSessions: Int
        var codingHours: Double
        var learningHours: Double
        var machineLearningHours: Double
        var milestones: Int
    }

    static func measure(_ evidence: ChallengeEvidence, plan: ChallengePlan) -> Measurement {
        let finished = sessionsInWindow(evidence, plan: plan)
        let machineLearning = finished.filter { isMachineLearning($0.trackName) }
        let coding = finished.filter { !isMachineLearning($0.trackName) }
        return Measurement(
            pythonSessions: finished.filter { isPython($0.trackName) }.count,
            codingHours: LearningMath.hours(coding),
            learningHours: LearningMath.hours(finished),
            machineLearningHours: LearningMath.hours(machineLearning),
            milestones: uniqueMilestones(evidence.projects, from: plan.draft.starts, through: plan.draft.ends).count
        )
    }

    static func sessionsInWindow(_ evidence: ChallengeEvidence, plan: ChallengePlan) -> [StudySession] {
        uniqueSessions(evidence.sessions).filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            let day = DateKey(date: ended, calendar: evidence.calendar)
            return day >= plan.draft.starts && day <= plan.draft.ends
        }
    }

    static func learningSessions(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> Int {
        filteredSessions(evidence, plan: plan, trackFilter: trackFilter).count
    }

    static func learningHoursFiltered(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> Double {
        LearningMath.hours(filteredSessions(evidence, plan: plan, trackFilter: trackFilter))
    }

    static func codingHoursFiltered(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> Double {
        LearningMath.hours(filteredSessions(evidence, plan: plan, trackFilter: trackFilter))
    }

    static func focusHours(_ evidence: ChallengeEvidence, plan: ChallengePlan) -> Double {
        let focus = sessionsInWindow(evidence, plan: plan).filter { session in
            guard let planned = session.plannedDuration else { return false }
            return planned > 0
        }
        return LearningMath.hours(focus)
    }

    static func completedProjects(_ evidence: ChallengeEvidence, plan: ChallengePlan) -> Int {
        evidence.projects.filter { project in
            guard project.status == .completed else { return false }
            let relevant = project.activity.filter { log in
                !log.isBaseline && log.date >= plan.draft.starts && log.date <= plan.draft.ends
            }
            if !relevant.isEmpty { return true }
            if let deadline = project.deadline, deadline >= plan.draft.starts, deadline <= plan.draft.ends { return true }
            return false
        }.count
    }

    static func completedTopics(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> Int {
        filteredTracks(evidence, trackFilter: trackFilter).flatMap(\.topics).filter { topic in
            guard topic.standing == .completed else { return false }
            guard let day = topic.exercises.compactMap(\.completedOn).max() else { return false }
            return day >= plan.draft.starts && day <= plan.draft.ends
        }.count
    }

    static func completedModules(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> Int {
        let tracks = filteredTracks(evidence, trackFilter: trackFilter)
        var count = 0
        for track in tracks {
            let modules = Dictionary(grouping: track.topics, by: \.moduleName)
            for (_, topics) in modules where !topics.isEmpty {
                guard topics.allSatisfy({ $0.standing == .completed }) else { continue }
                let days = topics.flatMap(\.exercises).compactMap(\.completedOn)
                guard let latest = days.max(), latest >= plan.draft.starts, latest <= plan.draft.ends else { continue }
                count += 1
            }
        }
        return count
    }

    static func customChecklistCompletions(_ plan: ChallengePlan) -> Int {
        let itemIDs = Set(ChallengeChecklistEditing.activeItems(plan.draft.checklistItems).map(\.id))
        let historicalIDs = Set(plan.draft.checklistItems.map(\.id))
        let allowed = itemIDs.isEmpty ? historicalIDs : itemIDs.union(historicalIDs)
        guard !allowed.isEmpty else { return 0 }
        return plan.checks.reduce(0) { partial, check in
            partial + check.itemCompletions.filter { allowed.contains($0.key) && $0.value }.count
        }
    }

    private static func filteredSessions(_ evidence: ChallengeEvidence, plan: ChallengePlan, trackFilter: [UUID]) -> [StudySession] {
        let finished = sessionsInWindow(evidence, plan: plan)
        guard !trackFilter.isEmpty else { return finished }
        return finished.filter { session in
            if let trackID = session.trackID { return trackFilter.contains(trackID) }
            guard let track = evidence.tracks.first(where: { $0.name == session.trackName }) else { return false }
            return trackFilter.contains(track.id)
        }
    }

    private static func filteredTracks(_ evidence: ChallengeEvidence, trackFilter: [UUID]) -> [LearningTrack] {
        guard !trackFilter.isEmpty else { return evidence.tracks }
        return evidence.tracks.filter { trackFilter.contains($0.id) }
    }

    private static func uniqueSessions(_ sessions: [StudySession]) -> [StudySession] {
        var seen: Set<UUID> = []
        return sessions.filter { seen.insert($0.id).inserted }
    }

    private static func uniqueMilestones(_ projects: [EngineeringProject], from: DateKey, through: DateKey) -> [ProjectMilestone] {
        var seen: Set<UUID> = []
        return projects.flatMap(\.milestones).filter { milestone in
            guard milestone.isComplete, !milestone.isBaseline, let completed = milestone.completedOn else { return false }
            guard completed >= from, completed <= through else { return false }
            return seen.insert(milestone.id).inserted
        }
    }

    static func engineeringDays(_ evidence: ChallengeEvidence, plan: ChallengePlan) -> Set<DateKey> {
        let end = min(plan.draft.ends, evidence.today)
        guard end >= plan.draft.starts else { return [] }
        var days: Set<DateKey> = []
        for (day, count) in evidence.contributionDays where count > 0 && day >= plan.draft.starts && day <= end {
            days.insert(day)
        }
        for session in uniqueSessions(evidence.sessions) {
            guard session.state == .completed, let ended = session.endedAt else { continue }
            let day = DateKey(date: ended, calendar: evidence.calendar)
            if day >= plan.draft.starts && day <= end { days.insert(day) }
        }
        for project in evidence.projects {
            for log in project.activity where !log.isBaseline && log.date >= plan.draft.starts && log.date <= end {
                days.insert(log.date)
            }
            for milestone in project.milestones {
                guard milestone.isComplete, !milestone.isBaseline, let day = milestone.completedOn, day >= plan.draft.starts, day <= end else { continue }
                days.insert(day)
            }
        }
        return days
    }

    private static func isPython(_ name: String) -> Bool {
        name.range(of: "python", options: .caseInsensitive) != nil
    }

    private static func isMachineLearning(_ name: String) -> Bool {
        name.range(of: "machine learning", options: .caseInsensitive) != nil
    }
}
