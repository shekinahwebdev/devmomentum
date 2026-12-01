import Foundation

public let independentStudyTrackName = "Independent study"

public enum LearningTrackStatus: String, Codable, CaseIterable, Sendable, Identifiable {
    case active
    case paused
    case upcoming
    case completed
    case archived

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .active: return "Active"
        case .paused: return "Paused"
        case .upcoming: return "Upcoming"
        case .completed: return "Completed"
        case .archived: return "Archived"
        }
    }
}

public extension TopicStanding {
    var progressTitle: String {
        switch self {
        case .upcoming: return "Not started"
        case .current: return "Learning"
        case .practicing: return "Practicing"
        case .revision: return "Needs revision"
        case .completed: return "Completed"
        }
    }
}

public extension TopicStanding {
    static var progressOptions: [TopicStanding] {
        [.upcoming, .current, .practicing, .revision, .completed]
    }
}

public struct LearningModule: Equatable, Sendable, Identifiable {
    public var id: String { name }
    public var name: String
    public var topics: [LearningTopic]

    public init(name: String, topics: [LearningTopic]) {
        self.name = name
        self.topics = topics
    }
}

public enum LearningCurriculum {
    public static func modules(in track: LearningTrack) -> [LearningModule] {
        let grouped = Dictionary(grouping: track.topics.filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            $0.moduleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Topics" : $0.moduleName
        }
        return grouped.keys.sorted().map { name in
            LearningModule(name: name, topics: grouped[name] ?? [])
        }
    }

    public static func orderedTopics(_ track: LearningTrack) -> [LearningTopic] {
        modules(in: track).flatMap(\.topics)
    }

    public static func topic(with id: UUID, in track: LearningTrack) -> LearningTopic? {
        track.topics.first { $0.id == id }
    }

    public static func nextTopic(after topicID: UUID, in track: LearningTrack) -> LearningTopic? {
        let ordered = orderedTopics(track)
        guard let index = ordered.firstIndex(where: { $0.id == topicID }), ordered.indices.contains(index + 1) else { return nil }
        return ordered[index + 1]
    }

    public static func previousTopic(before topicID: UUID, in track: LearningTrack) -> LearningTopic? {
        let ordered = orderedTopics(track)
        guard let index = ordered.firstIndex(where: { $0.id == topicID }), index > 0 else { return nil }
        return ordered[index - 1]
    }

    public static func revisionQueue(in tracks: [LearningTrack]) -> [(LearningTrack, LearningTopic)] {
        tracks.flatMap { track in
            track.topics.compactMap { topic -> (LearningTrack, LearningTopic)? in
                guard !topic.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                if topic.standing == .revision { return (track, topic) }
                if let confidence = topic.lastConfidence, confidence <= 2 { return (track, topic) }
                if topic.exercises.contains(where: { !$0.isComplete && !$0.isBaseline }) && topic.standing == .revision {
                    return (track, topic)
                }
                return nil
            }
        }
    }

    public static func pendingExercises(in track: LearningTrack, topic: LearningTopic) -> [LearningExercise] {
        topic.exercises.filter { !$0.isComplete && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

public struct SessionReflection: Equatable, Sendable {
    public var learned: String
    public var implemented: String
    public var difficulties: String
    public var confidence: Int
    public var nextStudy: String
    public var completedExerciseIDs: [UUID]
    public var topicStanding: TopicStanding?

    public init(
        learned: String = "",
        implemented: String = "",
        difficulties: String = "",
        confidence: Int = 3,
        nextStudy: String = "",
        completedExerciseIDs: [UUID] = [],
        topicStanding: TopicStanding? = nil
    ) {
        self.learned = learned
        self.implemented = implemented
        self.difficulties = difficulties
        self.confidence = min(max(confidence, 1), 5)
        self.nextStudy = nextStudy
        self.completedExerciseIDs = completedExerciseIDs
        self.topicStanding = topicStanding
    }
}

public enum TrackDeletionMode: Sendable {
    case archive
    case deleteKeepSessions
    case deleteAll
}

public struct TrackDeletionSummary: Equatable, Sendable {
    public var moduleCount: Int
    public var topicCount: Int
    public var sessionCount: Int
    public var exerciseCount: Int
    public var resourceCount: Int

    public init(moduleCount: Int, topicCount: Int, sessionCount: Int, exerciseCount: Int, resourceCount: Int) {
        self.moduleCount = moduleCount
        self.topicCount = topicCount
        self.sessionCount = sessionCount
        self.exerciseCount = exerciseCount
        self.resourceCount = resourceCount
    }
}

public enum LearningNavigation {
    public static func primaryTrack(in tracks: [LearningTrack]) -> LearningTrack? {
        tracks.first { $0.isPrimaryFocus && $0.status != .archived && $0.status != .completed }
    }

    public static func visibleTracks(_ tracks: [LearningTrack], primaryID: UUID?) -> (primary: LearningTrack?, active: [LearningTrack], upcoming: [LearningTrack]) {
        let open = tracks.filter { $0.status != .archived && $0.status != .completed }
        let primary = open.first { $0.isPrimaryFocus }
        let active = open.filter { track in
            guard track.id != primary?.id else { return false }
            return track.status == .active || track.status == .paused
        }
        let upcoming = open.filter { $0.status == .upcoming }
        return (primary, active, upcoming)
    }

    public static func isIndependentStudy(_ session: StudySession, tracks: [LearningTrack]) -> Bool {
        if let id = session.trackID {
            return !tracks.contains { $0.id == id }
        }
        let name = session.trackName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty || name == independentStudyTrackName { return true }
        return !tracks.contains { $0.name == name }
    }
}