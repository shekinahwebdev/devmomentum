import Foundation

public enum LearningOrigin: String, Codable, Sendable {
    case created
    case existing
    case template
    case imported
}

public enum TopicStanding: String, Codable, CaseIterable, Sendable, Identifiable {
    case upcoming
    case current
    case practicing
    case completed
    case revision

    public var id: String { rawValue }

    public var title: String {
        progressTitle
    }
}

public struct LearningExercise: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var isComplete: Bool
    /// Set only when the exercise is marked complete inside DevMomentum. Older completed exercises stay nil.
    public var completedOn: DateKey?
    /// Already finished before it was recorded here. It does not count toward goals.
    public var isBaseline: Bool

    public init(id: UUID = UUID(), title: String, isComplete: Bool = false, completedOn: DateKey? = nil, isBaseline: Bool = false) {
        self.id = id
        self.title = title
        self.isComplete = isComplete
        self.completedOn = completedOn
        self.isBaseline = isBaseline
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, isComplete, completedOn, isBaseline
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        isComplete = try container.decodeIfPresent(Bool.self, forKey: .isComplete) ?? false
        completedOn = try container.decodeIfPresent(DateKey.self, forKey: .completedOn)
        isBaseline = try container.decodeIfPresent(Bool.self, forKey: .isBaseline) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(isComplete, forKey: .isComplete)
        try container.encodeIfPresent(completedOn, forKey: .completedOn)
        try container.encode(isBaseline, forKey: .isBaseline)
    }
}

public struct LearningSubtopic: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var exercises: [LearningExercise]

    public init(id: UUID = UUID(), name: String, exercises: [LearningExercise] = []) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }
}

public struct LearningTopic: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var exercises: [LearningExercise]
    public var subtopics: [LearningSubtopic]
    public var standing: TopicStanding
    public var notes: String
    public var moduleName: String
    public var isBaseline: Bool
    public var objectives: String
    public var resources: [LearningResource]
    public var lastConfidence: Int?
    public var localPracticePath: String

    public init(
        id: UUID = UUID(),
        name: String,
        exercises: [LearningExercise] = [],
        subtopics: [LearningSubtopic] = [],
        standing: TopicStanding = .upcoming,
        notes: String = "",
        moduleName: String = "",
        isBaseline: Bool = false,
        objectives: String = "",
        resources: [LearningResource] = [],
        lastConfidence: Int? = nil,
        localPracticePath: String = ""
    ) {
        self.id = id
        self.name = name
        self.exercises = exercises
        self.subtopics = subtopics
        self.standing = standing
        self.notes = notes
        self.moduleName = moduleName
        self.isBaseline = isBaseline
        self.objectives = objectives
        self.resources = resources
        self.lastConfidence = lastConfidence
        self.localPracticePath = localPracticePath
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, exercises, subtopics, standing, notes, moduleName, isBaseline
        case objectives, resources, lastConfidence, localPracticePath
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        exercises = try container.decodeIfPresent([LearningExercise].self, forKey: .exercises) ?? []
        subtopics = try container.decodeIfPresent([LearningSubtopic].self, forKey: .subtopics) ?? []
        standing = try container.decodeIfPresent(TopicStanding.self, forKey: .standing) ?? .upcoming
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        moduleName = try container.decodeIfPresent(String.self, forKey: .moduleName) ?? ""
        isBaseline = try container.decodeIfPresent(Bool.self, forKey: .isBaseline) ?? false
        objectives = try container.decodeIfPresent(String.self, forKey: .objectives) ?? ""
        resources = try container.decodeIfPresent([LearningResource].self, forKey: .resources) ?? []
        lastConfidence = try container.decodeIfPresent(Int.self, forKey: .lastConfidence)
        localPracticePath = try container.decodeIfPresent(String.self, forKey: .localPracticePath) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(exercises, forKey: .exercises)
        try container.encode(subtopics, forKey: .subtopics)
        try container.encode(standing, forKey: .standing)
        try container.encode(notes, forKey: .notes)
        try container.encode(moduleName, forKey: .moduleName)
        try container.encode(isBaseline, forKey: .isBaseline)
        try container.encode(objectives, forKey: .objectives)
        try container.encode(resources, forKey: .resources)
        try container.encodeIfPresent(lastConfidence, forKey: .lastConfidence)
        try container.encode(localPracticePath, forKey: .localPracticePath)
    }
}

public struct LearningMilestone: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var isComplete: Bool
    public var due: DateKey?
    public var isBaseline: Bool

    public init(id: UUID = UUID(), title: String, isComplete: Bool = false, due: DateKey? = nil, isBaseline: Bool = false) {
        self.id = id
        self.title = title
        self.isComplete = isComplete
        self.due = due
        self.isBaseline = isBaseline
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, isComplete, due, isBaseline
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        isComplete = try container.decodeIfPresent(Bool.self, forKey: .isComplete) ?? false
        due = try container.decodeIfPresent(DateKey.self, forKey: .due)
        isBaseline = try container.decodeIfPresent(Bool.self, forKey: .isBaseline) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(isComplete, forKey: .isComplete)
        try container.encodeIfPresent(due, forKey: .due)
        try container.encode(isBaseline, forKey: .isBaseline)
    }
}

public struct LearningResource: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var url: String
    public var kind: String

    public init(id: UUID = UUID(), title: String, url: String = "", kind: String = "Documentation") {
        self.id = id
        self.title = title
        self.url = url
        self.kind = kind
    }
}

public struct LearningPractical: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var summary: String
    public var isComplete: Bool
    public var isBaseline: Bool

    public init(id: UUID = UUID(), title: String, summary: String = "", isComplete: Bool = false, isBaseline: Bool = false) {
        self.id = id
        self.title = title
        self.summary = summary
        self.isComplete = isComplete
        self.isBaseline = isBaseline
    }
}

public struct LearningReminderPlan: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var hour: Int
    public var minute: Int

    public init(enabled: Bool = true, hour: Int = 18, minute: Int = 0) {
        self.enabled = enabled
        self.hour = hour
        self.minute = minute
    }
}

public struct LearningTrack: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var summary: String
    public var start: DateKey
    public var targetEnd: DateKey?
    public var weeklySessionTarget: Int
    public var weeklyHourTarget: Double
    public var repositories: [String]
    public var topics: [LearningTopic]
    public var milestones: [LearningMilestone]
    public var notes: String
    public var reminder: LearningReminderPlan
    public var origin: LearningOrigin
    public var baselineHours: Double
    public var currentTopicID: UUID?
    public var resources: [LearningResource]
    public var practicals: [LearningPractical]
    public var status: LearningTrackStatus
    public var isPrimaryFocus: Bool
    public var dailySessionTarget: Int
    public var associatedProjectIDs: [UUID]

    public init(
        id: UUID = UUID(),
        name: String,
        summary: String = "",
        start: DateKey,
        targetEnd: DateKey? = nil,
        weeklySessionTarget: Int = 3,
        weeklyHourTarget: Double = 3,
        repositories: [String] = [],
        topics: [LearningTopic] = [],
        milestones: [LearningMilestone] = [],
        notes: String = "",
        reminder: LearningReminderPlan = LearningReminderPlan(),
        origin: LearningOrigin = .created,
        baselineHours: Double = 0,
        currentTopicID: UUID? = nil,
        resources: [LearningResource] = [],
        practicals: [LearningPractical] = [],
        status: LearningTrackStatus = .active,
        isPrimaryFocus: Bool = false,
        dailySessionTarget: Int = 0,
        associatedProjectIDs: [UUID] = []
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.start = start
        self.targetEnd = targetEnd
        self.weeklySessionTarget = weeklySessionTarget
        self.weeklyHourTarget = weeklyHourTarget
        self.repositories = repositories
        self.topics = topics
        self.milestones = milestones
        self.notes = notes
        self.reminder = reminder
        self.origin = origin
        self.baselineHours = baselineHours
        self.currentTopicID = currentTopicID
        self.resources = resources
        self.practicals = practicals
        self.status = status
        self.isPrimaryFocus = isPrimaryFocus
        self.dailySessionTarget = dailySessionTarget
        self.associatedProjectIDs = associatedProjectIDs
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, summary, start, targetEnd, weeklySessionTarget, weeklyHourTarget, repositories
        case topics, milestones, notes, reminder, origin, baselineHours, currentTopicID, resources, practicals
        case status, isPrimaryFocus, dailySessionTarget, associatedProjectIDs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        start = try container.decode(DateKey.self, forKey: .start)
        targetEnd = try container.decodeIfPresent(DateKey.self, forKey: .targetEnd)
        weeklySessionTarget = try container.decodeIfPresent(Int.self, forKey: .weeklySessionTarget) ?? 3
        weeklyHourTarget = try container.decodeIfPresent(Double.self, forKey: .weeklyHourTarget) ?? 3
        repositories = try container.decodeIfPresent([String].self, forKey: .repositories) ?? []
        topics = try container.decodeIfPresent([LearningTopic].self, forKey: .topics) ?? []
        milestones = try container.decodeIfPresent([LearningMilestone].self, forKey: .milestones) ?? []
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        reminder = try container.decodeIfPresent(LearningReminderPlan.self, forKey: .reminder) ?? LearningReminderPlan()
        origin = try container.decodeIfPresent(LearningOrigin.self, forKey: .origin) ?? .created
        baselineHours = try container.decodeIfPresent(Double.self, forKey: .baselineHours) ?? 0
        currentTopicID = try container.decodeIfPresent(UUID.self, forKey: .currentTopicID)
        resources = try container.decodeIfPresent([LearningResource].self, forKey: .resources) ?? []
        practicals = try container.decodeIfPresent([LearningPractical].self, forKey: .practicals) ?? []
        status = try container.decodeIfPresent(LearningTrackStatus.self, forKey: .status) ?? .active
        isPrimaryFocus = try container.decodeIfPresent(Bool.self, forKey: .isPrimaryFocus) ?? false
        dailySessionTarget = try container.decodeIfPresent(Int.self, forKey: .dailySessionTarget) ?? 0
        associatedProjectIDs = try container.decodeIfPresent([UUID].self, forKey: .associatedProjectIDs) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(summary, forKey: .summary)
        try container.encode(start, forKey: .start)
        try container.encodeIfPresent(targetEnd, forKey: .targetEnd)
        try container.encode(weeklySessionTarget, forKey: .weeklySessionTarget)
        try container.encode(weeklyHourTarget, forKey: .weeklyHourTarget)
        try container.encode(repositories, forKey: .repositories)
        try container.encode(topics, forKey: .topics)
        try container.encode(milestones, forKey: .milestones)
        try container.encode(notes, forKey: .notes)
        try container.encode(reminder, forKey: .reminder)
        try container.encode(origin, forKey: .origin)
        try container.encode(baselineHours, forKey: .baselineHours)
        try container.encodeIfPresent(currentTopicID, forKey: .currentTopicID)
        try container.encode(resources, forKey: .resources)
        try container.encode(practicals, forKey: .practicals)
        try container.encode(status, forKey: .status)
        try container.encode(isPrimaryFocus, forKey: .isPrimaryFocus)
        try container.encode(dailySessionTarget, forKey: .dailySessionTarget)
        try container.encode(associatedProjectIDs, forKey: .associatedProjectIDs)
    }
}

public enum LearningTemplates {
    public static func catalog(starting start: DateKey) -> [LearningTrack] {
        [
            python(start),
            machineLearning(start),
            ai(start),
            vision(start),
            cloud(start),
            systems(start),
            devops(start)
        ]
    }

    private static func python(_ start: DateKey) -> LearningTrack {
        track(
            "Python Engineering",
            "Language, packaging, testing, and the standard library.",
            start,
            modules: [
                ("Foundations", ["Variables and data types", "Conditional statements", "Loops", "Functions", "Collections"]),
                ("Working with data", ["File handling", "JSON", "Virtual environments"]),
                ("Engineering practice", ["Testing", "Packaging"])
            ],
            milestones: ["Finish the language foundations", "Ship a small tested program"]
        )
    }

    private static func machineLearning(_ start: DateKey) -> LearningTrack {
        track(
            "Machine Learning",
            "Models, data, and evaluation.",
            start,
            modules: [
                ("Data", ["Data preparation", "Features and leakage", "Train and test splits"]),
                ("Models", ["Model training", "Regularization", "Evaluation"])
            ],
            milestones: ["Train and evaluate one model on a fixed dataset"]
        )
    }

    private static func ai(_ start: DateKey) -> LearningTrack {
        track(
            "AI Engineering",
            "Building software around models.",
            start,
            modules: [
                ("Product surface", ["Prompt and tool design", "Structured outputs"]),
                ("Quality", ["Evaluation harness", "Failure cases"]),
                ("Delivery", ["Serving", "Cost and latency"])
            ],
            milestones: ["Ship an evaluated model-backed feature"]
        )
    }

    private static func vision(_ start: DateKey) -> LearningTrack {
        track(
            "Computer Vision",
            "Images, features, and models.",
            start,
            modules: [
                ("Images", ["Image fundamentals", "Color and geometry"]),
                ("Methods", ["Classical methods", "Neural models", "Evaluation"])
            ],
            milestones: ["Measure one vision model on a held-out set"]
        )
    }

    private static func cloud(_ start: DateKey) -> LearningTrack {
        track(
            "Cloud Infrastructure",
            "Accounts, networks, and deployment.",
            start,
            modules: [
                ("Accounts", ["Identity", "Permissions"]),
                ("Networks", ["Networking", "Private access"]),
                ("Delivery", ["Deployment", "Backups"])
            ],
            milestones: ["Deploy one service with a documented rollback"]
        )
    }

    private static func systems(_ start: DateKey) -> LearningTrack {
        track(
            "System Design",
            "Boundaries, data, and failure.",
            start,
            modules: [
                ("Problem", ["Requirements", "Capacity sketch"]),
                ("Shape", ["Data model", "API boundaries"]),
                ("Failure", ["Failure modes", "Observability"])
            ],
            milestones: ["Write one design with failure modes and a data model"]
        )
    }

    private static func devops(_ start: DateKey) -> LearningTrack {
        track(
            "DevOps",
            "Build, release, and operate.",
            start,
            modules: [
                ("Build", ["Pipelines", "Tests in the pipeline"]),
                ("Release", ["Environments", "Rollbacks"]),
                ("Operate", ["Observability", "Incidents"])
            ],
            milestones: ["Run one change through build, release, and a rollback"]
        )
    }

    private static func track(
        _ name: String,
        _ summary: String,
        _ start: DateKey,
        modules: [(String, [String])],
        milestones: [String]
    ) -> LearningTrack {
        let topics = modules.flatMap { module, names in
            names.map { topic in
                LearningTopic(
                    name: topic,
                    exercises: [LearningExercise(title: "Practice: \(topic)")],
                    moduleName: module
                )
            }
        }
        return LearningTrack(
            name: name,
            summary: summary,
            start: start,
            topics: topics,
            milestones: milestones.map { LearningMilestone(title: $0) },
            origin: .template
        )
    }
}

public enum LearningMath {
    public static func exerciseFraction(_ track: LearningTrack) -> Double {
        let exercises = allExercises(track).filter { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !exercises.isEmpty else { return 0 }
        return Double(exercises.filter(\.isComplete).count) / Double(exercises.count)
    }

    /// Topics marked completed, including a historical baseline. Study time does not change this.
    public static func curriculumFraction(_ track: LearningTrack) -> Double {
        let topics = namedTopics(track)
        guard !topics.isEmpty else { return 0 }
        return Double(topics.filter { $0.standing == .completed }.count) / Double(topics.count)
    }

    public static func currentTopic(_ track: LearningTrack) -> LearningTopic? {
        if let id = track.currentTopicID, let topic = track.topics.first(where: { $0.id == id }) {
            return topic
        }
        if let current = namedTopics(track).first(where: { $0.standing == .current }) {
            return current
        }
        return namedTopics(track).first { $0.standing != .completed }
    }

    public static func upcomingMilestone(_ track: LearningTrack) -> LearningMilestone? {
        track.milestones.first { !$0.isComplete && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public static func milestoneFraction(_ track: LearningTrack) -> Double {
        let milestones = track.milestones.filter { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !milestones.isEmpty else { return 0 }
        return Double(milestones.filter(\.isComplete).count) / Double(milestones.count)
    }

    /// Completing a GitHub commit does not change topics, exercises, or milestones.
    public static func afterCommit(_ track: LearningTrack) -> LearningTrack {
        track
    }

    public static func completedSessions(_ sessions: [StudySession], track: LearningTrack, in interval: DateInterval) -> [StudySession] {
        sessions.filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            return session.trackName == track.name && interval.contains(ended)
        }
    }

    /// Hours from stored sessions only. `baselineHours` is not included.
    public static func hours(_ sessions: [StudySession]) -> Double {
        sessions.reduce(0) { $0 + $1.elapsed(at: $1.endedAt ?? $1.startedAt) } / 3600
    }

    public static func allExercises(_ track: LearningTrack) -> [LearningExercise] {
        track.topics.flatMap { $0.exercises + $0.subtopics.flatMap(\.exercises) }
    }

    public static func goalExercises(_ track: LearningTrack) -> [LearningExercise] {
        allExercises(track).filter { $0.isComplete && !$0.isBaseline }
    }

    private static func namedTopics(_ track: LearningTrack) -> [LearningTopic] {
        track.topics.filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

public enum SessionLedger {
    public static func isDuplicate(_ candidate: StudySession, among sessions: [StudySession], calendar: Calendar) -> Bool {
        guard candidate.state == .completed, let ended = candidate.endedAt else { return false }
        let day = DateKey(date: ended, calendar: calendar)
        return sessions.contains { existing in
            guard existing.id != candidate.id, existing.state == .completed, let otherEnd = existing.endedAt else { return false }
            return existing.trackName == candidate.trackName
                && existing.learned == candidate.learned
                && existing.topicName == candidate.topicName
                && abs(existing.accumulated - candidate.accumulated) < 1
                && DateKey(date: otherEnd, calendar: calendar) == day
        }
    }
}
