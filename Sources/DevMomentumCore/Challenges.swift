import Foundation

public struct ChallengeGoal: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var target: Double
    public var progress: Double
    public var unit: String

    public init(id: String, name: String, target: Double, progress: Double, unit: String) {
        self.id = id
        self.name = name
        self.target = target
        self.progress = progress
        self.unit = unit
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
    public var starts: DateKey
    public var ends: DateKey
    public var goals: [ChallengeGoal]
    public var isActive: Bool
    public var activation: ChallengeActivationPolicy

    public init(
        name: String,
        starts: DateKey,
        ends: DateKey,
        goals: [ChallengeGoal],
        isActive: Bool,
        activation: ChallengeActivationPolicy = .armBeforeStart
    ) {
        self.name = name
        self.starts = starts
        self.ends = ends
        self.goals = goals
        self.isActive = isActive
        self.activation = activation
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

public enum ChallengeTemplates {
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

    public var id: String { date.raw }

    public init(date: DateKey, note: String = "", didEngineering: Bool = false, didLearning: Bool = false, isRest: Bool = false) {
        self.date = date
        self.note = note
        self.didEngineering = didEngineering
        self.didLearning = didLearning
        self.isRest = isRest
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

    public var isRunning: Bool { draft.isActive }

    public init(
        id: UUID = UUID(),
        draft: ChallengeDraft,
        approved: Bool = false,
        checks: [ChallengeDayCheck] = [],
        reviews: [ChallengeReview]? = nil,
        reminderEnabled: Bool = true
    ) {
        self.id = id
        self.draft = draft
        self.approved = approved
        self.checks = checks
        self.reviews = reviews ?? ChallengePlan.defaultReviews(for: draft)
        self.reminderEnabled = reminderEnabled
    }

    public static func december2026() -> ChallengePlan {
        ChallengePlan(draft: ChallengeTemplates.december2026())
    }

    public static func year2027() -> ChallengePlan {
        ChallengePlan(draft: ChallengeTemplates.year2027())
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

    /// Replaces the original unstarted December suggestion. An approved or edited plan is left alone.
    public static func updatingUnstartedDecember(_ plan: ChallengePlan) -> ChallengePlan {
        guard plan.draft.name == ChallengeTemplates.december2026().name, !plan.approved else { return plan }
        guard plan.draft.goals.map(\.target) == legacyDecemberTargets else { return plan }
        var copy = plan
        copy.draft.goals = ChallengeTemplates.december2026().goals
        return copy
    }
}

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
        ["active-days", "rest-days", "reviews", "commits", "python-sessions", "python", "coding-hours", "learning-hours", "ml-hours", "milestones"].contains(goalID)
    }

    public static func countsTowardTotal(_ goal: ChallengeGoal, evidence: ChallengeEvidence) -> Bool {
        goal.id == "commits" ? evidence.verifiedCommits != nil : true
    }

    public static func explanation(for goalID: String, evidence: ChallengeEvidence) -> String {
        switch goalID {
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
        default:
            return "This number is recorded on the challenge. It is not added on top of an automatic count."
        }
    }

    public static func displayedGoals(_ plan: ChallengePlan, evidence: ChallengeEvidence = .none) -> [ChallengeGoal] {
        let activity = ChallengeActivity.measure(evidence, plan: plan)
        return plan.draft.goals.map { goal in
            var copy = goal
            switch goal.id {
            case "active-days":
                if plan.draft.activation == .onlyOnOrAfterStart {
                    copy.progress = Double(ChallengeActivity.engineeringDays(evidence, plan: plan).count)
                } else {
                    copy.progress = Double(plan.checks.filter(\.didEngineering).count)
                }
            case "rest-days":
                copy.progress = Double(plan.checks.filter(\.isRest).count)
            case "reviews":
                copy.progress = Double(plan.reviews.filter { $0.kind == .weekly && $0.isComplete }.count)
            case "commits":
                if let commits = evidence.verifiedCommits {
                    copy.progress = Double(commits)
                }
            case "python-sessions", "python":
                copy.progress = Double(activity.pythonSessions)
            case "coding-hours":
                copy.progress = activity.codingHours
            case "learning-hours":
                copy.progress = activity.learningHours
            case "ml-hours":
                copy.progress = activity.machineLearningHours
            case "milestones":
                copy.progress = Double(activity.milestones)
            default:
                break
            }
            return copy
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
        let finished = uniqueSessions(evidence.sessions).filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            let day = DateKey(date: ended, calendar: evidence.calendar)
            return day >= plan.draft.starts && day <= plan.draft.ends
        }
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
