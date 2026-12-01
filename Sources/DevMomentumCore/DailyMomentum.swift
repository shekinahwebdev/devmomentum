import Foundation

public struct DailyMomentumSnapshot: Equatable, Sendable {
    public var fraction: Double
    public var percentLabel: String
    public var headline: String
    public var tooltip: String
    public var components: [Component]

    public struct Component: Equatable, Sendable {
        public var name: String
        public var detail: String
        public var fraction: Double?

        public init(name: String, detail: String, fraction: Double?) {
            self.name = name
            self.detail = detail
            self.fraction = fraction
        }
    }

    public init(fraction: Double, percentLabel: String, headline: String, tooltip: String, components: [Component]) {
        self.fraction = fraction
        self.percentLabel = percentLabel
        self.headline = headline
        self.tooltip = tooltip
        self.components = components
    }
}

public enum DailyMomentum {
  public struct Inputs: Sendable {
        public var dailyCommitTarget: Int
        public var weeklyLearningSessionTarget: Int
        public var verifiedCommits: Int?
        public var commitsUnavailable: Bool
        public var sessionsCompletedToday: Int
        public var focusSecondsToday: TimeInterval
        public var todaysGoals: [(name: String, complete: Bool, scheduled: Bool)]
        public var workingDaysPerWeek: Int

        public init(
            dailyCommitTarget: Int,
            weeklyLearningSessionTarget: Int,
            verifiedCommits: Int?,
            commitsUnavailable: Bool,
            sessionsCompletedToday: Int,
            focusSecondsToday: TimeInterval,
            todaysGoals: [(name: String, complete: Bool, scheduled: Bool)],
            workingDaysPerWeek: Int = 5
        ) {
            self.dailyCommitTarget = dailyCommitTarget
            self.weeklyLearningSessionTarget = weeklyLearningSessionTarget
            self.verifiedCommits = verifiedCommits
            self.commitsUnavailable = commitsUnavailable
            self.sessionsCompletedToday = sessionsCompletedToday
            self.focusSecondsToday = focusSecondsToday
            self.todaysGoals = todaysGoals
            self.workingDaysPerWeek = max(1, workingDaysPerWeek)
        }
    }

    public static func snapshot(_ inputs: Inputs) -> DailyMomentumSnapshot {
        var parts: [DailyMomentumSnapshot.Component] = []

        if inputs.dailyCommitTarget > 0 {
            if inputs.commitsUnavailable {
                parts.append(DailyMomentumSnapshot.Component(name: "Commits", detail: "Not verified", fraction: nil))
            } else if let commits = inputs.verifiedCommits {
                let fraction = min(Double(commits) / Double(inputs.dailyCommitTarget), 1)
                parts.append(DailyMomentumSnapshot.Component(
                    name: "Commits",
                    detail: "\(commits) of \(inputs.dailyCommitTarget)",
                    fraction: fraction
                ))
            }
        }

        if inputs.weeklyLearningSessionTarget > 0 {
            let dailyTarget = max(1, Int(ceil(Double(inputs.weeklyLearningSessionTarget) / Double(inputs.workingDaysPerWeek))))
            let fraction = min(Double(inputs.sessionsCompletedToday) / Double(dailyTarget), 1)
            parts.append(DailyMomentumSnapshot.Component(
                name: "Learning sessions",
                detail: "\(inputs.sessionsCompletedToday) of \(dailyTarget) today",
                fraction: fraction
            ))
        }

        let activeGoals = inputs.todaysGoals.filter { !$0.scheduled }
        if !activeGoals.isEmpty {
            let done = activeGoals.filter(\.complete).count
            let fraction = Double(done) / Double(activeGoals.count)
            parts.append(DailyMomentumSnapshot.Component(
                name: "Today's goals",
                detail: "\(done) of \(activeGoals.count) complete",
                fraction: fraction
            ))
        }

        let measurable = parts.compactMap(\.fraction)
        let fraction = measurable.isEmpty ? 0 : measurable.reduce(0, +) / Double(measurable.count)
        let percent = Int((fraction * 100).rounded())
        let headline = measurable.isEmpty ? "Daily momentum" : "Daily momentum"
        let tooltip = tooltipText(parts: parts, measurableCount: measurable.count)

        return DailyMomentumSnapshot(
            fraction: fraction,
            percentLabel: measurable.isEmpty ? "–" : "\(percent)%",
            headline: headline,
            tooltip: tooltip,
            components: parts
        )
    }

    private static func tooltipText(parts: [DailyMomentumSnapshot.Component], measurableCount: Int) -> String {
        if measurableCount == 0 {
            return "Today's ring averages only configured daily targets. Unverified GitHub commits are excluded. Add a commit target, learning session target, or today's goals to measure momentum."
        }
        let lines = parts.map { component -> String in
            if let fraction = component.fraction {
                let percent = Int((fraction * 100).rounded())
                return "\(component.name): \(component.detail) (\(percent)%)."
            }
            return "\(component.name): \(component.detail) (excluded until verified)."
        }
        return "Today's momentum is the average of \(measurableCount) configured target\(measurableCount == 1 ? "" : "s"). " + lines.joined(separator: " ")
    }
}