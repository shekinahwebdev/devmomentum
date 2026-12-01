import Foundation

public enum ProjectStatus: String, Codable, CaseIterable, Sendable, Identifiable {
    case planning
    case inProgress
    case onHold
    case completed
    case archived

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .planning: return "Planning"
        case .inProgress: return "In Progress"
        case .onHold: return "On Hold"
        case .completed: return "Completed"
        case .archived: return "Archived"
        }
    }
}

public enum ProjectCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case product
    case learning
    case openSource
    case research
    case client
    case personal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .product: return "Product Development"
        case .learning: return "Learning"
        case .openSource: return "Open Source"
        case .research: return "Research"
        case .client: return "Client Work"
        case .personal: return "Personal"
        }
    }
}

public enum ProjectPriority: String, Codable, CaseIterable, Sendable, Identifiable {
    case low
    case medium
    case high

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }
}

public enum ProjectOrigin: String, Codable, Sendable {
    case created
    case imported
    case existing
}

public enum ProjectWorkKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case development
    case learning
    case research
    case testing
    case documentation
    case design
    case technicalWriting

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .development: return "Development"
        case .learning: return "Learning"
        case .research: return "Research"
        case .testing: return "Testing"
        case .documentation: return "Documentation"
        case .design: return "Design"
        case .technicalWriting: return "Technical writing"
        }
    }
}

public struct ProjectMilestone: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var isComplete: Bool
    public var due: DateKey?
    /// The day the milestone was marked complete. Absent means the completion day is unknown.
    public var completedOn: DateKey?
    public var priority: ProjectPriority
    /// Progress that already existed. It can change the project fraction and is excluded from challenge and goal counts.
    public var isBaseline: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        isComplete: Bool = false,
        due: DateKey? = nil,
        completedOn: DateKey? = nil,
        priority: ProjectPriority = .medium,
        isBaseline: Bool = false
    ) {
        self.id = id
        self.title = title
        self.isComplete = isComplete
        self.due = due
        self.completedOn = completedOn
        self.priority = priority
        self.isBaseline = isBaseline
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, isComplete, due, completedOn, priority, isBaseline
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        isComplete = try container.decodeIfPresent(Bool.self, forKey: .isComplete) ?? false
        due = try container.decodeIfPresent(DateKey.self, forKey: .due)
        completedOn = try container.decodeIfPresent(DateKey.self, forKey: .completedOn)
        priority = try container.decodeIfPresent(ProjectPriority.self, forKey: .priority) ?? .medium
        isBaseline = try container.decodeIfPresent(Bool.self, forKey: .isBaseline) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(isComplete, forKey: .isComplete)
        try container.encodeIfPresent(due, forKey: .due)
        try container.encodeIfPresent(completedOn, forKey: .completedOn)
        try container.encode(priority, forKey: .priority)
        try container.encode(isBaseline, forKey: .isBaseline)
    }
}

public struct ProjectActivityLog: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var date: DateKey
    public var note: String
    public var kind: ProjectWorkKind
    public var isBaseline: Bool

    public init(
        id: UUID = UUID(),
        date: DateKey,
        note: String,
        kind: ProjectWorkKind = .development,
        isBaseline: Bool = false
    ) {
        self.id = id
        self.date = date
        self.note = note
        self.kind = kind
        self.isBaseline = isBaseline
    }

    private enum CodingKeys: String, CodingKey {
        case id, date, note, kind, isBaseline
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(DateKey.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        kind = try container.decodeIfPresent(ProjectWorkKind.self, forKey: .kind) ?? .development
        isBaseline = try container.decodeIfPresent(Bool.self, forKey: .isBaseline) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(note, forKey: .note)
        try container.encode(kind, forKey: .kind)
        try container.encode(isBaseline, forKey: .isBaseline)
    }
}

public struct ProjectReminderPlan: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var inactiveAfterDays: Int
    public var deadlineLeadDays: Int
    public var hour: Int
    public var minute: Int

    public init(enabled: Bool = true, inactiveAfterDays: Int = 3, deadlineLeadDays: Int = 7, hour: Int = 18, minute: Int = 0) {
        self.enabled = enabled
        self.inactiveAfterDays = inactiveAfterDays
        self.deadlineLeadDays = deadlineLeadDays
        self.hour = hour
        self.minute = minute
    }
}

public struct LinkedRepository: Codable, Equatable, Sendable, Identifiable {
    public var fullName: String
    public var summary: String
    public var language: String
    public var isPrivate: Bool?
    public var created: String
    public var updated: String
    public var htmlURL: String

    public var id: String { fullName }

    public init(
        fullName: String,
        summary: String = "",
        language: String = "",
        isPrivate: Bool? = nil,
        created: String = "",
        updated: String = "",
        htmlURL: String = ""
    ) {
        self.fullName = fullName
        self.summary = summary
        self.language = language
        self.isPrivate = isPrivate
        self.created = created
        self.updated = updated
        self.htmlURL = htmlURL
    }

    public var visibilityLabel: String {
        switch isPrivate {
        case true: return "Private"
        case false: return "Public"
        case nil: return "Visibility not stored"
        }
    }
}

public struct EngineeringProject: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var summary: String
    public var logoPNG: Data?
    public var category: ProjectCategory
    public var repositories: [String]
    public var start: DateKey
    public var deadline: DateKey?
    public var priority: ProjectPriority
    public var weeklyActivityTarget: Int
    public var status: ProjectStatus
    public var milestones: [ProjectMilestone]
    public var explicitProgress: Double
    public var reminder: ProjectReminderPlan
    public var activity: [ProjectActivityLog]
    public var technologies: [String]
    public var origin: ProjectOrigin
    public var repositoryDetails: [LinkedRepository]
    public var localDirectory: String

    public init(
        id: UUID = UUID(),
        name: String,
        summary: String = "",
        logoPNG: Data? = nil,
        category: ProjectCategory = .personal,
        repositories: [String] = [],
        start: DateKey,
        deadline: DateKey? = nil,
        priority: ProjectPriority = .medium,
        weeklyActivityTarget: Int = 3,
        status: ProjectStatus = .planning,
        milestones: [ProjectMilestone] = [],
        explicitProgress: Double = 0,
        reminder: ProjectReminderPlan = ProjectReminderPlan(),
        activity: [ProjectActivityLog] = [],
        technologies: [String] = [],
        origin: ProjectOrigin = .created,
        repositoryDetails: [LinkedRepository] = [],
        localDirectory: String = ""
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.logoPNG = logoPNG
        self.category = category
        self.repositories = repositories
        self.start = start
        self.deadline = deadline
        self.priority = priority
        self.weeklyActivityTarget = weeklyActivityTarget
        self.status = status
        self.milestones = milestones
        self.explicitProgress = explicitProgress
        self.reminder = reminder
        self.activity = activity
        self.technologies = technologies
        self.origin = origin
        self.repositoryDetails = repositoryDetails
        self.localDirectory = localDirectory
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, summary, logoPNG, category, repositories, start, deadline, priority
        case weeklyActivityTarget, status, milestones, explicitProgress, reminder, activity
        case technologies, origin, repositoryDetails, localDirectory
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        logoPNG = try container.decodeIfPresent(Data.self, forKey: .logoPNG)
        category = try container.decodeIfPresent(ProjectCategory.self, forKey: .category) ?? .personal
        repositories = try container.decodeIfPresent([String].self, forKey: .repositories) ?? []
        start = try container.decode(DateKey.self, forKey: .start)
        deadline = try container.decodeIfPresent(DateKey.self, forKey: .deadline)
        priority = try container.decodeIfPresent(ProjectPriority.self, forKey: .priority) ?? .medium
        weeklyActivityTarget = try container.decodeIfPresent(Int.self, forKey: .weeklyActivityTarget) ?? 3
        status = try container.decodeIfPresent(ProjectStatus.self, forKey: .status) ?? .planning
        milestones = try container.decodeIfPresent([ProjectMilestone].self, forKey: .milestones) ?? []
        explicitProgress = try container.decodeIfPresent(Double.self, forKey: .explicitProgress) ?? 0
        reminder = try container.decodeIfPresent(ProjectReminderPlan.self, forKey: .reminder) ?? ProjectReminderPlan()
        activity = try container.decodeIfPresent([ProjectActivityLog].self, forKey: .activity) ?? []
        technologies = try container.decodeIfPresent([String].self, forKey: .technologies) ?? []
        origin = try container.decodeIfPresent(ProjectOrigin.self, forKey: .origin) ?? .created
        repositoryDetails = try container.decodeIfPresent([LinkedRepository].self, forKey: .repositoryDetails) ?? []
        localDirectory = try container.decodeIfPresent(String.self, forKey: .localDirectory) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(summary, forKey: .summary)
        try container.encodeIfPresent(logoPNG, forKey: .logoPNG)
        try container.encode(category, forKey: .category)
        try container.encode(repositories, forKey: .repositories)
        try container.encode(start, forKey: .start)
        try container.encodeIfPresent(deadline, forKey: .deadline)
        try container.encode(priority, forKey: .priority)
        try container.encode(weeklyActivityTarget, forKey: .weeklyActivityTarget)
        try container.encode(status, forKey: .status)
        try container.encode(milestones, forKey: .milestones)
        try container.encode(explicitProgress, forKey: .explicitProgress)
        try container.encode(reminder, forKey: .reminder)
        try container.encode(activity, forKey: .activity)
        try container.encode(technologies, forKey: .technologies)
        try container.encode(origin, forKey: .origin)
        try container.encode(repositoryDetails, forKey: .repositoryDetails)
        try container.encode(localDirectory, forKey: .localDirectory)
    }
}

public enum RepositoryName {
    public static func normalized(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutHost = trimmed
            .replacingOccurrences(of: "https://github.com/", with: "")
            .replacingOccurrences(of: "http://github.com/", with: "")
            .replacingOccurrences(of: ".git", with: "")
        let parts = withoutHost.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard parts.count >= 2 else { return nil }
        let owner = parts[0]
        let repo = parts[1]
        guard !owner.isEmpty, !repo.isEmpty, !owner.contains(" "), !repo.contains(" ") else { return nil }
        return "\(owner)/\(repo)"
    }

    public static func adding(_ raw: String, to existing: [String]) -> [String] {
        guard let name = normalized(raw) else { return existing }
        guard !existing.contains(name) else { return existing }
        return existing + [name]
    }

    public static func owner(of repository: String, in projects: [EngineeringProject]) -> String? {
        guard let name = normalized(repository) else { return nil }
        return projects.first { $0.repositories.contains(name) }?.name
    }
}

public enum ProjectMath {
    /// Milestone completion wins when any milestone exists. Otherwise the stored fraction is used.
    /// Commit counts are not an input. Baseline milestones still count toward this project’s own fraction.
    public static func fraction(_ project: EngineeringProject) -> Double {
        let milestones = project.milestones.filter { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if !milestones.isEmpty {
            let done = milestones.filter(\.isComplete).count
            return Double(done) / Double(milestones.count)
        }
        return min(max(project.explicitProgress, 0), 1)
    }

    public static func lastRecordedDay(_ project: EngineeringProject) -> DateKey? {
        project.activity.filter { !$0.isBaseline }.map(\.date).max()
    }

    public static func weeklyCount(_ project: EngineeringProject, today: DateKey, calendar: Calendar) -> Int {
        guard let date = today.date(in: calendar),
              let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return 0 }
        return project.activity.filter { log in
            guard !log.isBaseline, let logged = log.date.date(in: calendar) else { return false }
            return interval.contains(logged)
        }.count
    }

    public static func daysSinceLastActivity(_ project: EngineeringProject, today: DateKey, calendar: Calendar) -> Int? {
        let anchor = lastRecordedDay(project) ?? project.start
        guard let status = DeadlineCalculator.status(deadline: today, today: anchor, calendar: calendar) else { return nil }
        switch status {
        case .upcoming(let days): return days
        case .dueToday: return 0
        case .overdue: return 0
        }
    }

    public static func nextMilestone(_ project: EngineeringProject) -> ProjectMilestone? {
        project.milestones.first { !$0.isComplete && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

public enum TechnologyList {
    public static func parse(_ raw: String) -> [String] {
        var seen: Set<String> = []
        return raw.split(separator: ",").compactMap { part in
            let name = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let key = name.lowercased()
            guard seen.insert(key).inserted else { return nil }
            return name
        }
    }
}
