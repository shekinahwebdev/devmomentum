import Foundation

public enum StudyState: String, Codable, Sendable {
    case running
    case paused
    case completed
}

public struct StudySession: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var trackName: String
    public var state: StudyState
    public var accumulated: TimeInterval
    public var runningSince: Date?
    public var startedAt: Date
    public var endedAt: Date?
    public var learned: String
    public var challenges: String
    public var topicName: String
    public var projectID: UUID?
    public var objective: String
    public var plannedDuration: TimeInterval?
    public var plannedEndAt: Date?
    public var trackID: UUID?
    public var topicID: UUID?
    public var confidence: Int?
    public var implemented: String
    public var sessionLabel: String

    public init(
        id: UUID,
        trackName: String,
        state: StudyState,
        accumulated: TimeInterval,
        runningSince: Date?,
        startedAt: Date,
        endedAt: Date?,
        learned: String,
        challenges: String,
        topicName: String = "",
        projectID: UUID? = nil,
        objective: String = "",
        plannedDuration: TimeInterval? = nil,
        plannedEndAt: Date? = nil,
        trackID: UUID? = nil,
        topicID: UUID? = nil,
        confidence: Int? = nil,
        implemented: String = "",
        sessionLabel: String = ""
    ) {
        self.id = id
        self.trackName = trackName
        self.state = state
        self.accumulated = accumulated
        self.runningSince = runningSince
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.learned = learned
        self.challenges = challenges
        self.topicName = topicName
        self.projectID = projectID
        self.objective = objective
        self.plannedDuration = plannedDuration
        self.plannedEndAt = plannedEndAt
        self.trackID = trackID
        self.topicID = topicID
        self.confidence = confidence
        self.implemented = implemented
        self.sessionLabel = sessionLabel
    }

    private enum CodingKeys: String, CodingKey {
        case id, trackName, state, accumulated, runningSince, startedAt, endedAt, learned, challenges, topicName
        case projectID, objective, plannedDuration, plannedEndAt
        case trackID, topicID, confidence, implemented, sessionLabel
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        trackName = try container.decode(String.self, forKey: .trackName)
        state = try container.decode(StudyState.self, forKey: .state)
        accumulated = try container.decode(TimeInterval.self, forKey: .accumulated)
        runningSince = try container.decodeIfPresent(Date.self, forKey: .runningSince)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        learned = try container.decodeIfPresent(String.self, forKey: .learned) ?? ""
        challenges = try container.decodeIfPresent(String.self, forKey: .challenges) ?? ""
        topicName = try container.decodeIfPresent(String.self, forKey: .topicName) ?? ""
        projectID = try container.decodeIfPresent(UUID.self, forKey: .projectID)
        objective = try container.decodeIfPresent(String.self, forKey: .objective) ?? ""
        plannedDuration = try container.decodeIfPresent(TimeInterval.self, forKey: .plannedDuration)
        plannedEndAt = try container.decodeIfPresent(Date.self, forKey: .plannedEndAt)
        trackID = try container.decodeIfPresent(UUID.self, forKey: .trackID)
        topicID = try container.decodeIfPresent(UUID.self, forKey: .topicID)
        confidence = try container.decodeIfPresent(Int.self, forKey: .confidence)
        implemented = try container.decodeIfPresent(String.self, forKey: .implemented) ?? ""
        sessionLabel = try container.decodeIfPresent(String.self, forKey: .sessionLabel) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(trackName, forKey: .trackName)
        try container.encode(state, forKey: .state)
        try container.encode(accumulated, forKey: .accumulated)
        try container.encodeIfPresent(runningSince, forKey: .runningSince)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encodeIfPresent(endedAt, forKey: .endedAt)
        try container.encode(learned, forKey: .learned)
        try container.encode(challenges, forKey: .challenges)
        try container.encode(topicName, forKey: .topicName)
        try container.encodeIfPresent(projectID, forKey: .projectID)
        try container.encode(objective, forKey: .objective)
        try container.encodeIfPresent(plannedDuration, forKey: .plannedDuration)
        try container.encodeIfPresent(plannedEndAt, forKey: .plannedEndAt)
        try container.encodeIfPresent(trackID, forKey: .trackID)
        try container.encodeIfPresent(topicID, forKey: .topicID)
        try container.encodeIfPresent(confidence, forKey: .confidence)
        try container.encode(implemented, forKey: .implemented)
        try container.encode(sessionLabel, forKey: .sessionLabel)
    }

    public static func start(at now: Date, trackName: String) -> StudySession {
        StudySession(
            id: UUID(),
            trackName: trackName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Independent study" : trackName,
            state: .running,
            accumulated: 0,
            runningSince: now,
            startedAt: now,
            endedAt: nil,
            learned: "",
            challenges: "",
            topicName: "",
            projectID: nil,
            objective: "",
            plannedDuration: nil,
            plannedEndAt: nil
        )
    }

    public func durationReached(at now: Date) -> Bool {
        if let plannedEndAt { return now >= plannedEndAt }
        if let plannedDuration { return elapsed(at: now) >= plannedDuration }
        return false
    }

    public func elapsed(at now: Date) -> TimeInterval {
        var total = accumulated
        if state == .running, let runningSince {
            total += max(0, now.timeIntervalSince(runningSince))
        }
        return total
    }

    public func pausing(at now: Date) -> StudySession {
        guard state == .running else { return self }
        var copy = self
        copy.accumulated = elapsed(at: now)
        copy.runningSince = nil
        copy.state = .paused
        return copy
    }

    public func resuming(at now: Date) -> StudySession {
        guard state == .paused else { return self }
        var copy = self
        copy.runningSince = now
        copy.state = .running
        return copy
    }

    public func completing(at now: Date, learned: String, challenges: String) -> StudySession {
        completing(at: now, reflection: SessionReflection(learned: learned, difficulties: challenges))
    }

    public func completing(at now: Date, reflection: SessionReflection) -> StudySession {
        guard state != .completed else { return self }
        var copy = self
        copy.accumulated = elapsed(at: now)
        copy.runningSince = nil
        copy.state = .completed
        copy.endedAt = now
        copy.learned = reflection.learned
        var lines = [reflection.difficulties]
        if !reflection.implemented.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Implemented: \(reflection.implemented)")
        }
        if !reflection.nextStudy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Next: \(reflection.nextStudy)")
        }
        copy.challenges = lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.joined(separator: "\n")
        copy.implemented = reflection.implemented
        copy.confidence = reflection.confidence
        return copy
    }

    public var displayTrackName: String {
        let label = sessionLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty { return label }
        return trackName
    }
}

public enum StudySessionCodec {
    public static func encode(_ session: StudySession) throws -> Data {
        try JSONEncoder().encode(session)
    }

    public static func decode(_ data: Data) throws -> StudySession {
        try JSONDecoder().decode(StudySession.self, from: data)
    }
}
