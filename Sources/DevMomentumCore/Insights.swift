import Foundation

public enum HistoryKind: String, CaseIterable, Sendable, Identifiable {
    case commit
    case pullRequest
    case issue
    case review
    case study
    case exercise
    case milestone
    case projectWork
    case goal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .commit: return "Commits"
        case .pullRequest: return "Pull requests"
        case .issue: return "Issues"
        case .review: return "Reviews"
        case .study: return "Study sessions"
        case .exercise: return "Exercises"
        case .milestone: return "Milestones"
        case .projectWork: return "Recorded work"
        case .goal: return "Goals"
        }
    }
}

public struct HistoryEntry: Equatable, Sendable, Identifiable {
    public var id: String
    public var occurredAt: Date
    public var day: DateKey
    public var kind: HistoryKind
    public var title: String
    public var detail: String
    public var projectID: UUID?
    public var trackName: String?

    public init(id: String, occurredAt: Date, day: DateKey, kind: HistoryKind, title: String, detail: String, projectID: UUID? = nil, trackName: String? = nil) {
        self.id = id
        self.occurredAt = occurredAt
        self.day = day
        self.kind = kind
        self.title = title
        self.detail = detail
        self.projectID = projectID
        self.trackName = trackName
    }
}

public struct HistoryQuery: Equatable, Sendable {
    public var kind: HistoryKind?
    public var projectID: UUID?
    public var trackName: String?
    public var from: DateKey?
    public var through: DateKey?

    public init(kind: HistoryKind? = nil, projectID: UUID? = nil, trackName: String? = nil, from: DateKey? = nil, through: DateKey? = nil) {
        self.kind = kind
        self.projectID = projectID
        self.trackName = trackName
        self.from = from
        self.through = through
    }
}

public enum HistoryBuilder {
    public static func entries(
        activities: [ActivityEvent],
        sessions: [StudySession],
        projects: [EngineeringProject],
        tracks: [LearningTrack],
        goals: [EngineeringGoal],
        calendar: Calendar,
        maskPrivate: Bool
    ) -> [HistoryEntry] {
        var rows: [HistoryEntry] = []
        for event in activities {
            let kind: HistoryKind
            switch event.kind {
            case .commits: kind = .commit
            case .pullRequest: kind = .pullRequest
            case .issue: kind = .issue
            case .review: kind = .review
            }
            let projectID = projects.first { $0.repositories.contains(event.repositoryName) }?.id
            rows.append(HistoryEntry(
                id: "github-\(event.id)",
                occurredAt: event.occurredAt,
                day: DateKey(date: event.occurredAt, calendar: calendar),
                kind: kind,
                title: ActivityPrivacy.repositoryLabel(event, maskPrivate: maskPrivate),
                detail: ActivityPrivacy.detailLabel(event, maskPrivate: maskPrivate),
                projectID: projectID
            ))
        }
        for session in sessions where session.state == .completed {
            let when = session.endedAt ?? session.startedAt
            rows.append(HistoryEntry(
                id: "study-\(session.id.uuidString)",
                occurredAt: when,
                day: DateKey(date: when, calendar: calendar),
                kind: .study,
                title: session.trackName,
                detail: session.learned.isEmpty ? "Study session" : session.learned,
                trackName: session.trackName
            ))
        }
        for track in tracks {
            for topic in track.topics {
                for exercise in topic.exercises {
                    guard exercise.isComplete, let day = exercise.completedOn else { continue }
                    rows.append(HistoryEntry(
                        id: "exercise-\(exercise.id.uuidString)",
                        occurredAt: day.date(in: calendar) ?? Date(),
                        day: day,
                        kind: .exercise,
                        title: exercise.title,
                        detail: track.name,
                        trackName: track.name
                    ))
                }
            }
        }
        for project in projects {
            for log in project.activity {
                let when = log.date.date(in: calendar) ?? Date()
                rows.append(HistoryEntry(
                    id: "work-\(log.id.uuidString)",
                    occurredAt: when,
                    day: log.date,
                    kind: .projectWork,
                    title: project.name,
                    detail: (log.isBaseline ? "Baseline. " : "") + (log.note.isEmpty ? log.kind.title : log.note),
                    projectID: project.id
                ))
            }
            for milestone in project.milestones where milestone.isComplete {
                guard let day = milestone.completedOn else { continue }
                rows.append(HistoryEntry(
                    id: "milestone-\(milestone.id.uuidString)",
                    occurredAt: day.date(in: calendar) ?? Date(),
                    day: day,
                    kind: .milestone,
                    title: milestone.title,
                    detail: project.name,
                    projectID: project.id
                ))
            }
        }
        return rows.sorted { $0.occurredAt > $1.occurredAt }
    }

    public static func filtered(_ entries: [HistoryEntry], query: HistoryQuery) -> [HistoryEntry] {
        entries.filter { entry in
            if let kind = query.kind, entry.kind != kind { return false }
            if let projectID = query.projectID, entry.projectID != projectID { return false }
            if let trackName = query.trackName, entry.trackName != trackName { return false }
            if let from = query.from, entry.day < from { return false }
            if let through = query.through, entry.day > through { return false }
            return true
        }
    }
}

public struct AnalyticsReport: Equatable, Sendable {
    public var learningHours: Double
    public var recordedProjectActivities: Int
    public var productActivities: Int
    public var learningProjectActivities: Int
    public var completedGoals: Int
    public var goalCount: Int
    public var mostActiveWeekday: String?
    public var repositoryNames: [String]
    public var weeklySummary: String

    public init(learningHours: Double, recordedProjectActivities: Int, productActivities: Int, learningProjectActivities: Int, completedGoals: Int, goalCount: Int, mostActiveWeekday: String?, repositoryNames: [String], weeklySummary: String) {
        self.learningHours = learningHours
        self.recordedProjectActivities = recordedProjectActivities
        self.productActivities = productActivities
        self.learningProjectActivities = learningProjectActivities
        self.completedGoals = completedGoals
        self.goalCount = goalCount
        self.mostActiveWeekday = mostActiveWeekday
        self.repositoryNames = repositoryNames
        self.weeklySummary = weeklySummary
    }
}

public enum AnalyticsMath {
    public static func report(
        days: [ContributionDay],
        activities: [ActivityEvent],
        sessions: [StudySession],
        projects: [EngineeringProject],
        goalsComplete: Int,
        goalCount: Int,
        calendar: Calendar
    ) -> AnalyticsReport {
        let hours = sessions.filter { $0.state == .completed }.reduce(0.0) { partial, session in
            partial + session.elapsed(at: session.endedAt ?? session.startedAt) / 3600
        }
        let logs = projects.flatMap(\.activity)
        let product = logs.filter { log in
            projects.first { $0.activity.contains { $0.id == log.id } }?.category == .product
        }.count
        let learning = logs.filter { log in
            projects.first { $0.activity.contains { $0.id == log.id } }?.category == .learning
        }.count
        var weekdayCounts: [Int: Int] = [:]
        for day in days where day.count > 0 {
            if let weekday = day.date.weekday(in: calendar) {
                weekdayCounts[weekday, default: 0] += 1
            }
        }
        let topWeekday = weekdayCounts.max { $0.value < $1.value }?.key
        let weekdayName = topWeekday.flatMap { index in
            calendar.weekdaySymbols.indices.contains(index - 1) ? calendar.weekdaySymbols[index - 1] : nil
        }
        let repos = HeatmapBuilder.repositorySample(activities).prefix(5).map(\.name)
        let active = days.filter { $0.count > 0 }.count
        let summary = "This cache has \(active) active contribution days and \(String(format: "%.1f", hours)) recorded study hours. \(logs.count) project activities were recorded by hand."
        return AnalyticsReport(
            learningHours: hours,
            recordedProjectActivities: logs.count,
            productActivities: product,
            learningProjectActivities: learning,
            completedGoals: goalsComplete,
            goalCount: goalCount,
            mostActiveWeekday: weekdayName,
            repositoryNames: Array(repos),
            weeklySummary: summary
        )
    }
}

public struct LocalGitSnapshot: Equatable, Sendable {
    public var branch: String
    public var committedAt: Date?
    public var subject: String
    public var unpushed: Int?

    public init(branch: String, committedAt: Date?, subject: String, unpushed: Int?) {
        self.branch = branch
        self.committedAt = committedAt
        self.subject = subject
        self.unpushed = unpushed
    }
}

public enum LocalGitParser {
    public static func branch(_ text: String) -> String {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return line.isEmpty || line == "HEAD" ? "Detached HEAD" : line
    }

    public static func logLine(_ text: String) -> (date: Date?, subject: String) {
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\u{1f}", maxSplits: 1).map(String.init)
        guard let first = parts.first else { return (nil, "") }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let date = formatter.date(from: first)
        let subject = parts.count > 1 ? parts[1] : ""
        return (date, subject)
    }

    public static func unpushedCount(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let value = Int(trimmed), value >= 0 else { return nil }
        return value
    }
}
