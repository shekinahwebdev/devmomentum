import Foundation

public enum ChallengePhase: String, Sendable, Equatable {
    case upcoming
    case active
    case ended
}

public enum ChallengeLifecycle {
    public static func phase(of plan: ChallengePlan, today: DateKey) -> ChallengePhase {
        switch ChallengeStatus.recordStatus(of: plan, today: today) {
        case .active: return .active
        case .upcoming, .draft: return .upcoming
        case .completed, .ended, .archived: return .ended
        }
    }

    public static func recordStatus(of plan: ChallengePlan, today: DateKey) -> ChallengeRecordStatus {
        ChallengeStatus.recordStatus(of: plan, today: today)
    }

    public static func buckets(_ plans: [ChallengePlan], today: DateKey) -> ChallengeBuckets {
        ChallengeStatus.bucket(plans, today: today)
    }

    public static func sorted(_ plans: [ChallengePlan], today: DateKey) -> (active: [ChallengePlan], upcoming: [ChallengePlan], ended: [ChallengePlan]) {
        let bucketed = buckets(plans.filter { !$0.archived && ChallengeStatus.recordStatus(of: $0, today: today) != .draft }, today: today)
        return (bucketed.active, bucketed.upcoming, bucketed.completed + bucketed.ended)
    }

    /// Long-span challenges use pace-style review sections; shorter ones emphasize the daily calendar.
    public static func prefersPaceLayout(_ plan: ChallengePlan, calendar: Calendar = .current) -> Bool {
        if plan.draft.activation == .onlyOnOrAfterStart { return true }
        guard let start = plan.draft.starts.date(in: calendar),
              let end = plan.draft.ends.date(in: calendar) else { return false }
        let days = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return days > 62
    }
}