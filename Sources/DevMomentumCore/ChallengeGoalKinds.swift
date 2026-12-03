import Foundation

public enum ChallengeGoalKind: String, Codable, Sendable, CaseIterable {
    case commits
    case activeCodingDays
    case codingHours
    case focusHours
    case learningHours
    case learningSessions
    case milestones
    case restDays
    case weeklyReviews
    case completedProjects
    case completedTopics
    case completedModules
    case customChecklistCompletions
    case manual
}

public enum ChallengeGoalKindResolver {
    /// Legacy goals keep id-based scoring. New goals set `kind` explicitly.
    public static func resolvedKind(for goal: ChallengeGoal) -> ChallengeGoalKind? {
        if let kind = goal.kind { return kind }
        switch goal.id {
        case "commits": return .commits
        case "active-days": return .activeCodingDays
        case "coding-hours": return .codingHours
        case "learning-hours": return .learningHours
        case "rest-days": return .restDays
        case "reviews": return .weeklyReviews
        case "milestones": return .milestones
        case "python-sessions", "python", "ml-hours", "ml-projects", "oss", "articles", "products":
            return nil
        default:
            return goal.kind ?? .manual
        }
    }

    public static func isLegacyLanguageGoal(_ goal: ChallengeGoal) -> Bool {
        ["python-sessions", "python", "ml-hours"].contains(goal.id)
    }

    public static func isAutomatic(_ goal: ChallengeGoal) -> Bool {
        if isLegacyLanguageGoal(goal) { return true }
        guard let kind = resolvedKind(for: goal) else { return false }
        switch kind {
        case .manual: return false
        case .commits, .activeCodingDays, .codingHours, .focusHours, .learningHours, .learningSessions, .milestones, .restDays, .weeklyReviews,
                .completedProjects, .completedTopics, .completedModules, .customChecklistCompletions:
            return true
        }
    }
}