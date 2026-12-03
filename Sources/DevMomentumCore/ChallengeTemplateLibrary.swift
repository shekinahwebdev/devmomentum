import Foundation

public struct ChallengeTemplate: Identifiable, Sendable, Equatable {
    public var id: String
    public var title: String
    public var summary: String

    public init(id: String, title: String, summary: String) {
        self.id = id
        self.title = title
        self.summary = summary
    }

    public func makeDraft(start: DateKey, calendar: Calendar) -> ChallengeDraft? {
        let range = dateRange(starting: start, calendar: calendar)
        guard let starts = range?.0, let ends = range?.1 else { return nil }
        return ChallengeDraft(
            name: title,
            summary: summary,
            starts: starts,
            ends: ends,
            goals: goals,
            isActive: false,
            activation: activation
        )
    }

    private var activation: ChallengeActivationPolicy {
        id == "annual-engineering" ? .onlyOnOrAfterStart : .armBeforeStart
    }

    private func dateRange(starting start: DateKey, calendar: Calendar) -> (DateKey, DateKey)? {
        switch id {
        case "30-day-coding":
            guard let end = start.addingDays(29, calendar: calendar) else { return nil }
            return (start, end)
        case "100-days-of-code":
            guard let end = start.addingDays(99, calendar: calendar) else { return nil }
            return (start, end)
        case "monthly-engineering":
            guard let date = start.date(in: calendar),
                  let interval = calendar.dateInterval(of: .month, for: date) else { return nil }
            let first = DateKey(date: interval.start, calendar: calendar)
            let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
            return (first, DateKey(date: lastDay, calendar: calendar))
        case "quarterly-engineering-growth":
            guard let date = start.date(in: calendar),
                  let interval = calendar.dateInterval(of: .quarter, for: date) else { return nil }
            let first = DateKey(date: interval.start, calendar: calendar)
            let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
            return (first, DateKey(date: lastDay, calendar: calendar))
        case "project-completion", "learning-mastery":
            guard let end = start.addingDays(59, calendar: calendar) else { return nil }
            return (start, end)
        case "open-source-contributions", "deep-work", "custom":
            guard let end = start.addingDays(29, calendar: calendar) else { return nil }
            return (start, end)
        case "annual-engineering":
            guard let date = start.date(in: calendar) else { return nil }
            let year = calendar.component(.year, from: date)
            guard let starts = DateKey(raw: String(format: "%04d-01-01", year)),
                  let ends = DateKey(raw: String(format: "%04d-12-31", year)) else { return nil }
            return (starts, ends)
        default:
            guard let end = start.addingDays(29, calendar: calendar) else { return nil }
            return (start, end)
        }
    }

    private var goals: [ChallengeGoal] {
        switch id {
        case "30-day-coding":
            return [
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 20, progress: 0, unit: "commits"),
                ChallengeGoal(id: "active-days", name: "Active engineering days", target: 20, progress: 0, unit: "days"),
                ChallengeGoal(id: "coding-hours", name: "Focus and coding hours", target: 15, progress: 0, unit: "hours"),
                ChallengeGoal(id: "reviews", name: "Progress reviews", target: 4, progress: 0, unit: "reviews")
            ]
        case "100-days-of-code":
            return [
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 100, progress: 0, unit: "commits"),
                ChallengeGoal(id: "active-days", name: "Active engineering days", target: 60, progress: 0, unit: "days")
            ]
        case "monthly-engineering":
            return [
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 15, progress: 0, unit: "commits", kind: .commits),
                ChallengeGoal(id: UUID().uuidString, name: "Learning hours", target: 8, progress: 0, unit: "hours", kind: .learningHours),
                ChallengeGoal(id: "milestones", name: "Project milestones", target: 1, progress: 0, unit: "milestones", kind: .milestones)
            ]
        case "quarterly-engineering-growth":
            return [
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 40, progress: 0, unit: "commits", kind: .commits),
                ChallengeGoal(id: UUID().uuidString, name: "Learning sessions", target: 24, progress: 0, unit: "sessions", kind: .learningSessions),
                ChallengeGoal(id: "milestones", name: "Project milestones", target: 3, progress: 0, unit: "milestones", kind: .milestones)
            ]
        case "project-completion":
            return [
                ChallengeGoal(id: "milestones", name: "Project milestones", target: 3, progress: 0, unit: "milestones", kind: .milestones),
                ChallengeGoal(id: UUID().uuidString, name: "Completed projects", target: 1, progress: 0, unit: "projects", kind: .completedProjects)
            ]
        case "learning-mastery":
            return [
                ChallengeGoal(id: UUID().uuidString, name: "Learning sessions", target: 30, progress: 0, unit: "sessions", kind: .learningSessions),
                ChallengeGoal(id: UUID().uuidString, name: "Completed topics", target: 10, progress: 0, unit: "topics", kind: .completedTopics),
                ChallengeGoal(id: UUID().uuidString, name: "Learning hours", target: 25, progress: 0, unit: "hours", kind: .learningHours)
            ]
        case "open-source-contributions":
            return [
                ChallengeGoal(id: "commits", name: "GitHub-counted commits", target: 10, progress: 0, unit: "commits"),
                ChallengeGoal(id: "articles", name: "Open-source contributions (recorded)", target: 5, progress: 0, unit: "contributions")
            ]
        case "deep-work":
            return [
                ChallengeGoal(id: "coding-hours", name: "Focus and coding hours", target: 25, progress: 0, unit: "hours"),
                ChallengeGoal(id: "learning-hours", name: "Learning hours", target: 10, progress: 0, unit: "hours"),
                ChallengeGoal(id: "rest-days", name: "Planned rest days", target: 4, progress: 0, unit: "days")
            ]
        case "annual-engineering":
            return [
                ChallengeGoal(id: "commits", name: "Annual commit target", target: 200, progress: 0, unit: "commits"),
                ChallengeGoal(id: "active-days", name: "Active development days", target: 150, progress: 0, unit: "days"),
                ChallengeGoal(id: "learning-hours", name: "Learning hours", target: 80, progress: 0, unit: "hours"),
                ChallengeGoal(id: "milestones", name: "Project milestones", target: 6, progress: 0, unit: "milestones")
            ]
        case "custom":
            return [
                ChallengeGoal(id: "articles", name: "Custom goal (record manually)", target: 1, progress: 0, unit: "items")
            ]
        default:
            return []
        }
    }
}

public enum ChallengeTemplateLibrary {
    public static func catalog() -> [ChallengeTemplate] {
        [
            ChallengeTemplate(
                id: "30-day-coding",
                title: "30-Day Coding Challenge",
                summary: "Four weeks of commits, active days, coding hours, and short reviews. GitHub goals need a successful sync."
            ),
            ChallengeTemplate(
                id: "100-days-of-code",
                title: "100 Days of Code",
                summary: "A long streak of commits and active engineering days."
            ),
            ChallengeTemplate(
                id: "monthly-engineering",
                title: "Monthly Engineering Focus",
                summary: "One calendar month of commits, learning time, and a milestone."
            ),
            ChallengeTemplate(
                id: "quarterly-engineering-growth",
                title: "Quarterly Engineering Growth",
                summary: "One calendar quarter with commits, sessions, and milestones."
            ),
            ChallengeTemplate(
                id: "project-completion",
                title: "Project Completion Challenge",
                summary: "Finish milestones and ship at least one project."
            ),
            ChallengeTemplate(
                id: "learning-mastery",
                title: "Learning Mastery Challenge",
                summary: "Sessions, topics, and learning hours across your tracks."
            ),
            ChallengeTemplate(
                id: "open-source-contributions",
                title: "Open Source Contribution Challenge",
                summary: "Verified commits plus manually recorded contributions."
            ),
            ChallengeTemplate(
                id: "deep-work",
                title: "Deep Work Challenge",
                summary: "Thirty days of recorded focus and learning hours, with planned rest."
            ),
            ChallengeTemplate(
                id: "annual-engineering",
                title: "Annual Engineering Goals",
                summary: "A full calendar year with pace tracking. Activate on or after the start date."
            ),
            ChallengeTemplate(
                id: "custom",
                title: "Custom Challenge",
                summary: "Pick your dates and goals. Start from a single manual target and edit freely."
            )
        ]
    }
}