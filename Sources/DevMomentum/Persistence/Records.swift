import Foundation
import SwiftData
import DevMomentumCore

@Model
final class PreferenceRecord {
    var singleton: String = "main"
    var dailyCommitTarget: Int = 1
    var weeklyActiveDaysTarget: Int = 5
    var monthlyContributionTarget: Int = 20
    var annualCommitTarget: Int = 300
    var weeklyLearningSessionTarget: Int = 3
    var workingWeekdays: [Int] = [2, 3, 4, 5, 6]
    var restWeekdays: [Int] = [1, 7]
    var oneOffRestDays: [String] = []
    var reminderHour: Int = 18
    var reminderMinute: Int = 0
    var quietStartHour: Int = 21
    var quietEndHour: Int = 8
    var inactivityRemindersEnabled: Bool = true
    var maskPrivateDetails: Bool = true
    var syncIntervalMinutes: Int = 30
    var menuBarModeRaw: String = MenuBarMode.progress.rawValue
    var onboardingCompleted: Bool = false
    var launchAtLoginRequested: Bool = false
    var notificationSoundsEnabled: Bool = true
    var inAppSoundsEnabled: Bool = true
    var inAppVolume: Double = 0.65
    var focusCompletionSoundRaw: String = SoundAsset.focusComplete.rawValue
    var reminderSoundRaw: String = SoundAsset.reminder.rawValue
    var achievementSoundRaw: String = SoundAsset.achievement.rawValue
    var githubLogin: String = ""
    var githubName: String = ""
    var avatarURL: String = ""

    init() {}
}

@Model
final class SyncRecord {
    var singleton: String = "main"
    var lastAttemptAt: Date?
    var lastSuccessAt: Date?
    var lastError: String = ""
    var rateLimitRemaining: Int?
    var rateLimitReset: Date?
    var consecutiveFailures: Int = 0
    var needsReauth: Bool = false
    var lastInactivityNoticeDay: String = ""
    var lastSyncNoticeDay: String = ""
    var todayKey: String = ""
    var todayCommits: Int = 0
    var todayContributions: Int = 0
    var todayIssues: Int = 0
    var todayPullRequests: Int = 0
    var todayReviews: Int = 0
    var hasToday: Bool = false
    var sawPrivateRepository: Bool = false
    var hasYear: Bool = false
    var year: Int = 0
    var totalContributions: Int = 0
    var commitContributions: Int = 0
    var issueContributions: Int = 0
    var pullRequestContributions: Int = 0
    var reviewContributions: Int = 0
    var repositoryContributions: Int = 0
    var restrictedCount: Int = 0
    var hasAnyRestricted: Bool = false

    init() {}
}

@Model
final class ContributionDayRecord {
    @Attribute(.unique) var dateKey: String = ""
    var count: Int = 0
    var level: String = ContributionLevel.none.rawValue
    var colorHex: String = ""

    init(dateKey: String, count: Int, level: String, colorHex: String) {
        self.dateKey = dateKey
        self.count = count
        self.level = level
        self.colorHex = colorHex
    }
}

@Model
final class ActivityRecord {
    @Attribute(.unique) var eventID: String = ""
    var occurredAt: Date = Date()
    var kind: String = ActivityKind.commits.rawValue
    var repositoryName: String = ""
    var isPrivate: Bool = false
    var isRestricted: Bool = false
    var detail: String = ""
    var detailSource: String = DetailSource.unavailable.rawValue
    var commitCount: Int = 0

    init(
        eventID: String,
        occurredAt: Date,
        kind: String,
        repositoryName: String,
        isPrivate: Bool,
        isRestricted: Bool,
        detail: String,
        detailSource: String,
        commitCount: Int
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.kind = kind
        self.repositoryName = repositoryName
        self.isPrivate = isPrivate
        self.isRestricted = isRestricted
        self.detail = detail
        self.detailSource = detailSource
        self.commitCount = commitCount
    }
}

@Model
final class StudySessionRecord {
    var sessionID: UUID = UUID()
    var trackName: String = "Independent study"
    var stateRaw: String = StudyState.running.rawValue
    var accumulated: Double = 0
    var runningSince: Date?
    var startedAt: Date = Date()
    var endedAt: Date?
    var learned: String = ""
    var challenges: String = ""
    var topicName: String = ""
    var projectID: String = ""
    var objective: String = ""
    var plannedDuration: Double?
    var plannedEndAt: Date?
    var trackID: String = ""
    var topicID: String = ""
    var confidence: Int?
    var implementedNotes: String = ""
    var sessionLabel: String = ""

    init(session: StudySession) {
        self.sessionID = session.id
        self.trackName = session.trackName
        self.stateRaw = session.state.rawValue
        self.accumulated = session.accumulated
        self.runningSince = session.runningSince
        self.startedAt = session.startedAt
        self.endedAt = session.endedAt
        self.learned = session.learned
        self.challenges = session.challenges
        self.topicName = session.topicName
        self.projectID = session.projectID?.uuidString ?? ""
        self.objective = session.objective
        self.plannedDuration = session.plannedDuration
        self.plannedEndAt = session.plannedEndAt
        self.trackID = session.trackID?.uuidString ?? ""
        self.topicID = session.topicID?.uuidString ?? ""
        self.confidence = session.confidence
        self.implementedNotes = session.implemented
        self.sessionLabel = session.sessionLabel
    }

    func session() -> StudySession? {
        guard let state = StudyState(rawValue: stateRaw) else { return nil }
        return StudySession(
            id: sessionID,
            trackName: trackName,
            state: state,
            accumulated: accumulated,
            runningSince: runningSince,
            startedAt: startedAt,
            endedAt: endedAt,
            learned: learned,
            challenges: challenges,
            topicName: topicName,
            projectID: projectID.isEmpty ? nil : UUID(uuidString: projectID),
            objective: objective,
            plannedDuration: plannedDuration,
            plannedEndAt: plannedEndAt,
            trackID: trackID.isEmpty ? nil : UUID(uuidString: trackID),
            topicID: topicID.isEmpty ? nil : UUID(uuidString: topicID),
            confidence: confidence,
            implemented: implementedNotes,
            sessionLabel: sessionLabel
        )
    }
}

@Model
final class DocumentRecord {
    @Attribute(.unique) var documentID: String = ""
    var kind: String = ""
    var payload: Data = Data()

    init(documentID: String, kind: String, payload: Data) {
        self.documentID = documentID
        self.kind = kind
        self.payload = payload
    }
}

enum DocumentKind {
    static let project = "project"
    static let track = "track"
    static let goal = "goal"
    static let challenge = "challenge"
    static let notice = "notice"
    static let extras = "extras"
    static let repository = "repository"
    static let challengeWindow = "challengeWindow"
    static let commitRange = "commitRange"
}

enum DocumentCodec {
    static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }
}
