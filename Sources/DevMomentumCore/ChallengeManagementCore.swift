import Foundation

public enum ChallengeRecordStatus: String, Codable, Sendable, CaseIterable {
    case draft
    case upcoming
    case active
    case completed
    case ended
    case archived
}

public enum ChallengeChecklistCadence: String, Codable, Sendable {
    case daily
    case weekly
}

public struct ChallengeChecklistItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var sortOrder: Int
    public var cadence: ChallengeChecklistCadence
    /// Archived items stay out of active checklists but keep their ids for historical `itemCompletions`.
    public var archived: Bool

    public init(
        id: String = UUID().uuidString,
        title: String,
        sortOrder: Int,
        cadence: ChallengeChecklistCadence = .daily,
        archived: Bool = false
    ) {
        self.id = id
        self.title = title
        self.sortOrder = sortOrder
        self.cadence = cadence
        self.archived = archived
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, sortOrder, cadence, archived
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        sortOrder = try container.decode(Int.self, forKey: .sortOrder)
        cadence = try container.decodeIfPresent(ChallengeChecklistCadence.self, forKey: .cadence) ?? .daily
        archived = try container.decodeIfPresent(Bool.self, forKey: .archived) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(sortOrder, forKey: .sortOrder)
        try container.encode(cadence, forKey: .cadence)
        if archived {
            try container.encode(archived, forKey: .archived)
        }
    }
}

public enum ChallengeChecklistEditing {
    public static func activeItems(_ items: [ChallengeChecklistItem]) -> [ChallengeChecklistItem] {
        items.filter { !$0.archived }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public static func archiveItem(id: String, in items: [ChallengeChecklistItem]) -> [ChallengeChecklistItem] {
        items.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.archived = true
            return copy
        }
    }
}

public enum ChallengeReviewFrequency: String, Codable, Sendable, CaseIterable {
    case weekly
    case monthly
    case quarterly
    case none
}

public struct ChallengeBuckets: Sendable, Equatable {
    public var drafts: [ChallengePlan]
    public var upcoming: [ChallengePlan]
    public var active: [ChallengePlan]
    public var completed: [ChallengePlan]
    public var ended: [ChallengePlan]
    public var archived: [ChallengePlan]
}

public enum ChallengeStatus {
    public static func recordStatus(of plan: ChallengePlan, today: DateKey) -> ChallengeRecordStatus {
        if plan.archived { return .archived }
        if plan.userCompletedAt != nil { return .completed }
        if !plan.approved { return .draft }
        if today > plan.draft.ends { return .ended }
        if ChallengeActivation.running(plan, today: today) { return .active }
        if today < plan.draft.starts { return .upcoming }
        if plan.approved, today >= plan.draft.starts, today <= plan.draft.ends { return .active }
        return .upcoming
    }

    public static func bucket(_ plans: [ChallengePlan], today: DateKey) -> ChallengeBuckets {
        var buckets = ChallengeBuckets(drafts: [], upcoming: [], active: [], completed: [], ended: [], archived: [])
        for plan in plans {
            switch recordStatus(of: plan, today: today) {
            case .draft: buckets.drafts.append(plan)
            case .upcoming: buckets.upcoming.append(plan)
            case .active: buckets.active.append(plan)
            case .completed: buckets.completed.append(plan)
            case .ended: buckets.ended.append(plan)
            case .archived: buckets.archived.append(plan)
            }
        }
        let byStart = { (a: ChallengePlan, b: ChallengePlan) in a.draft.starts < b.draft.starts }
        buckets.drafts.sort(by: byStart)
        buckets.upcoming.sort(by: byStart)
        buckets.active.sort(by: byStart)
        buckets.completed.sort { ($0.userCompletedAt ?? $0.draft.ends) > ($1.userCompletedAt ?? $1.draft.ends) }
        buckets.ended.sort { $0.draft.ends > $1.draft.ends }
        buckets.archived.sort { $0.draft.ends > $1.draft.ends }
        return buckets
    }

    public static func validate(_ draft: ChallengeDraft) -> [String] {
        var errors: [String] = []
        if draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append("Challenge name is required.")
        }
        if draft.ends < draft.starts {
            errors.append("End date must be on or after the start date.")
        }
        for goal in draft.goals where goal.target < 0 {
            errors.append("Goal “\(goal.name)” cannot have a negative target.")
        }
        return errors
    }
}

public struct ChallengeAnalyticsSummary: Sendable, Equatable {
    public var overallFraction: Double
    public var daysRemaining: Int?
    public var elapsedDayCount: Int
    public var totalDayCount: Int
    public var weeklyChecklistDays: Int
    public var consistencyFraction: Double
    public var paceLabel: String

    public init(
        overallFraction: Double,
        daysRemaining: Int?,
        elapsedDayCount: Int,
        totalDayCount: Int,
        weeklyChecklistDays: Int,
        consistencyFraction: Double,
        paceLabel: String
    ) {
        self.overallFraction = overallFraction
        self.daysRemaining = daysRemaining
        self.elapsedDayCount = elapsedDayCount
        self.totalDayCount = totalDayCount
        self.weeklyChecklistDays = weeklyChecklistDays
        self.consistencyFraction = consistencyFraction
        self.paceLabel = paceLabel
    }
}

public enum ChallengeAnalytics {
    public static func summary(for plan: ChallengePlan, evidence: ChallengeEvidence, today: DateKey, calendar: Calendar) -> ChallengeAnalyticsSummary {
        let counted = ChallengeScoring.countedGoals(plan, evidence: evidence)
        let draft = ChallengeDraft(
            name: plan.draft.name,
            starts: plan.draft.starts,
            ends: plan.draft.ends,
            goals: counted,
            isActive: plan.draft.isActive,
            activation: plan.draft.activation
        )
        let progress = ChallengeMath.progress(of: draft, on: today, calendar: calendar)
        let start = plan.draft.starts
        let end = min(plan.draft.ends, today)
        let elapsed = max(0, daySpan(from: start, through: end, calendar: calendar))
        let total = max(1, daySpan(from: plan.draft.starts, through: plan.draft.ends, calendar: calendar))
        let activeChecks = plan.checks.filter { check in
            check.date >= plan.draft.starts && check.date <= end && (check.didEngineering || check.didLearning || check.isRest || !check.itemCompletions.isEmpty)
        }
        let consistency = elapsed > 0 ? Double(activeChecks.count) / Double(elapsed) : 0
        let paceGap = progress.fraction - (Double(elapsed) / Double(total))
        let paceLabel: String
        if today < plan.draft.starts {
            paceLabel = "Not started"
        } else if paceGap > 0.08 {
            paceLabel = "Ahead of schedule"
        } else if paceGap < -0.08 {
            paceLabel = "Behind schedule"
        } else {
            paceLabel = "On pace"
        }
        return ChallengeAnalyticsSummary(
            overallFraction: progress.fraction,
            daysRemaining: progress.daysRemaining,
            elapsedDayCount: elapsed,
            totalDayCount: total,
            weeklyChecklistDays: activeChecks.filter { check in
                guard let date = check.date.date(in: calendar),
                      let anchor = today.date(in: calendar) else { return false }
                return calendar.isDate(date, equalTo: anchor, toGranularity: .weekOfYear)
            }.count,
            consistencyFraction: min(max(consistency, 0), 1),
            paceLabel: paceLabel
        )
    }

    private static func daySpan(from: DateKey, through: DateKey, calendar: Calendar) -> Int {
        guard let start = from.date(in: calendar), let end = through.date(in: calendar) else { return 0 }
        return (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1
    }
}