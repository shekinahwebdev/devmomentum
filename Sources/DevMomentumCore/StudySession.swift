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
        topicName: String = ""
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
    }

    private enum CodingKeys: String, CodingKey {
        case id, trackName, state, accumulated, runningSince, startedAt, endedAt, learned, challenges, topicName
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
            topicName: ""
        )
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
        guard state != .completed else { return self }
        var copy = self
        copy.accumulated = elapsed(at: now)
        copy.runningSince = nil
        copy.state = .completed
        copy.endedAt = now
        copy.learned = learned
        copy.challenges = challenges
        return copy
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
