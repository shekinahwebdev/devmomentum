import Foundation
import SwiftData
import DevMomentumCore

struct SyncBook: Equatable {
    var lastAttemptAt: Date?
    var lastSuccessAt: Date?
    var lastError: String?
    var rateLimitRemaining: Int?
    var rateLimitReset: Date?
    var consecutiveFailures: Int
    var needsReauth: Bool
    var lastInactivityNoticeDay: DateKey?
    var lastSyncNoticeDay: DateKey?
    var todayKey: DateKey?
    var todayCommits: Int?
    var todayContributions: Int?
    var todayIssues: Int?
    var todayPullRequests: Int?
    var todayReviews: Int?
    var sawPrivateRepository: Bool
    var year: ContributionCollection?

    static let empty = SyncBook(
        lastAttemptAt: nil,
        lastSuccessAt: nil,
        lastError: nil,
        rateLimitRemaining: nil,
        rateLimitReset: nil,
        consecutiveFailures: 0,
        needsReauth: false,
        lastInactivityNoticeDay: nil,
        lastSyncNoticeDay: nil,
        todayKey: nil,
        todayCommits: nil,
        todayContributions: nil,
        todayIssues: nil,
        todayPullRequests: nil,
        todayReviews: nil,
        sawPrivateRepository: false,
        year: nil
    )
}

struct PersistedState {
    var preferences: UserPreferences
    var profile: GitHubProfile?
    var sync: SyncBook
    var days: [ContributionDay]
    var activities: [ActivityEvent]
    var sessions: [StudySession]
    var projects: [EngineeringProject]
    var tracks: [LearningTrack]
    var goals: [EngineeringGoal]
    var challenges: [ChallengePlan]
    var notices: [NoticeLedgerEntry]
    var extras: AppExtras
    var repositories: [SavedRepository]
    var challengeWindows: [ChallengeCommitWindow]
    var commitRanges: [CommitRangeCache]
}

@MainActor
final class LocalStore {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func load() throws -> PersistedState {
        let preferences = try preferenceRecord()
        StartupTrace.mark("load-preferences")
        let sync = try syncRecord()
        StartupTrace.mark("load-sync")
        let dayRows = try context.fetch(FetchDescriptor<ContributionDayRecord>())
        StartupTrace.mark("load-days-fetch \(dayRows.count)")
        let activityRows = try context.fetch(FetchDescriptor<ActivityRecord>(
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse)]
        ))
        StartupTrace.mark("load-activities-fetch \(activityRows.count)")
        let sessionRows = try context.fetch(FetchDescriptor<StudySessionRecord>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        ))
        StartupTrace.mark("load-sessions-fetch \(sessionRows.count)")
        let loadedDays = dayRows.compactMap(day(from:))
        let loadedActivities = activityRows.compactMap(activity(from:))
        let loadedSessions = sessionRows.compactMap { $0.session() }
        StartupTrace.mark("load-mapped-rows")
        return PersistedState(
            preferences: map(preferences),
            profile: profile(from: preferences),
            sync: map(sync),
            days: loadedDays,
            activities: loadedActivities,
            sessions: loadedSessions,
            projects: documents(EngineeringProject.self, kind: DocumentKind.project),
            tracks: documents(LearningTrack.self, kind: DocumentKind.track),
            goals: documents(EngineeringGoal.self, kind: DocumentKind.goal),
            challenges: documents(ChallengePlan.self, kind: DocumentKind.challenge),
            notices: documents(NoticeLedgerEntry.self, kind: DocumentKind.notice),
            extras: documents(AppExtras.self, kind: DocumentKind.extras).first ?? .empty,
            repositories: documents(SavedRepository.self, kind: DocumentKind.repository),
            challengeWindows: documents(ChallengeCommitWindow.self, kind: DocumentKind.challengeWindow),
            commitRanges: documents(CommitRangeCache.self, kind: DocumentKind.commitRange)
        )
    }

    func save(preferences: UserPreferences) throws {
        let record = try preferenceRecord()
        record.dailyCommitTarget = preferences.dailyCommitTarget
        record.weeklyActiveDaysTarget = preferences.weeklyActiveDaysTarget
        record.monthlyContributionTarget = preferences.monthlyContributionTarget
        record.annualCommitTarget = preferences.annualCommitTarget
        record.weeklyLearningSessionTarget = preferences.weeklyLearningSessionTarget
        record.workingWeekdays = preferences.workingWeekdays
        record.restWeekdays = preferences.restWeekdays
        record.oneOffRestDays = preferences.oneOffRestDays
        record.reminderHour = preferences.reminderHour
        record.reminderMinute = preferences.reminderMinute
        record.quietStartHour = preferences.quietStartHour
        record.quietEndHour = preferences.quietEndHour
        record.inactivityRemindersEnabled = preferences.inactivityRemindersEnabled
        record.maskPrivateDetails = preferences.maskPrivateDetails
        record.syncIntervalMinutes = preferences.syncIntervalMinutes
        record.menuBarModeRaw = preferences.menuBarMode.rawValue
        record.onboardingCompleted = preferences.onboardingCompleted
        record.launchAtLoginRequested = preferences.launchAtLoginRequested
        record.notificationSoundsEnabled = preferences.sounds.notificationSoundsEnabled
        record.inAppSoundsEnabled = preferences.sounds.inAppSoundsEnabled
        record.inAppVolume = preferences.sounds.inAppVolume
        record.focusCompletionSoundRaw = preferences.sounds.focusCompletion.rawValue
        record.reminderSoundRaw = preferences.sounds.reminder.rawValue
        record.achievementSoundRaw = preferences.sounds.achievement.rawValue
        try context.save()
    }

    func save(profile: GitHubProfile) throws {
        let record = try preferenceRecord()
        record.githubLogin = profile.login
        record.githubName = profile.name ?? ""
        record.avatarURL = profile.avatarURL?.absoluteString ?? ""
        try context.save()
    }

    func saveFailure(book: SyncBook) throws {
        let record = try syncRecord()
        apply(book, to: record, includeTotals: false)
        try context.save()
    }

    func saveSnapshot(_ snapshot: GitHubSnapshot, at now: Date, calendar: Calendar, book: SyncBook) throws {
        let record = try syncRecord()
        var updated = book
        updated.lastAttemptAt = now
        updated.lastSuccessAt = now
        updated.lastError = nil
        updated.consecutiveFailures = 0
        updated.needsReauth = false
        updated.rateLimitRemaining = snapshot.rateLimit?.remaining
        updated.rateLimitReset = snapshot.rateLimit?.resetAt
        updated.todayKey = DateKey(date: now, calendar: calendar)
        updated.todayCommits = snapshot.today.commitContributions
        updated.todayContributions = snapshot.today.totalContributions
        updated.todayIssues = snapshot.today.issueContributions
        updated.todayPullRequests = snapshot.today.pullRequestContributions
        updated.todayReviews = snapshot.today.reviewContributions
        updated.sawPrivateRepository = snapshot.sawPrivateRepository
        updated.year = snapshot.year
        apply(updated, to: record, includeTotals: true)
        record.year = calendar.component(.year, from: now)

        let preference = try preferenceRecord()
        preference.githubLogin = snapshot.profile.login
        preference.githubName = snapshot.profile.name ?? ""
        preference.avatarURL = snapshot.profile.avatarURL?.absoluteString ?? ""

        let existingDays = (try context.fetch(FetchDescriptor<ContributionDayRecord>())).compactMap(day(from:))
        let merged = ContributionCache.merging(
            existing: existingDays,
            snapshotYearDays: snapshot.year.days,
            previousYearDays: snapshot.previousYear?.days
        )
        try replaceDays(merged)
        for row in try context.fetch(FetchDescriptor<ActivityRecord>()) {
            context.delete(row)
        }
        for event in snapshot.activities {
            context.insert(ActivityRecord(
                eventID: event.id,
                occurredAt: event.occurredAt,
                kind: event.kind.rawValue,
                repositoryName: event.repositoryName,
                isPrivate: event.isPrivate,
                isRestricted: event.isRestricted,
                detail: event.detail ?? "",
                detailSource: event.detailSource.rawValue,
                commitCount: event.commitCount
            ))
        }
        try context.save()
    }

    func saveNotice(inactivity: DateKey?, syncUnavailable: DateKey?) throws {
        let record = try syncRecord()
        if let inactivity { record.lastInactivityNoticeDay = inactivity.raw }
        if let syncUnavailable { record.lastSyncNoticeDay = syncUnavailable.raw }
        try context.save()
    }

    func clearGitHubData() throws {
        for row in try context.fetch(FetchDescriptor<ContributionDayRecord>()) { context.delete(row) }
        for row in try context.fetch(FetchDescriptor<ActivityRecord>()) { context.delete(row) }
        let record = try syncRecord()
        record.hasToday = false
        record.hasYear = false
        record.todayKey = ""
        record.lastSuccessAt = nil
        record.lastError = ""
        record.sawPrivateRepository = false
        record.totalContributions = 0
        record.commitContributions = 0
        record.issueContributions = 0
        record.pullRequestContributions = 0
        record.reviewContributions = 0
        record.repositoryContributions = 0
        record.restrictedCount = 0
        record.hasAnyRestricted = false
        for row in try context.fetch(FetchDescriptor<DocumentRecord>()) where row.kind == DocumentKind.challengeWindow || row.kind == DocumentKind.commitRange {
            context.delete(row)
        }
        try context.save()
    }

    func save(days: [ContributionDay]) throws {
        try replaceDays(days)
        try context.save()
    }

    func save(projects: [EngineeringProject]) throws {
        try replace(projects, kind: DocumentKind.project) { $0.id.uuidString }
    }

    func save(tracks: [LearningTrack]) throws {
        try replace(tracks, kind: DocumentKind.track) { $0.id.uuidString }
    }

    func save(goals: [EngineeringGoal]) throws {
        try replace(goals, kind: DocumentKind.goal) { $0.id.uuidString }
    }

    func save(challenges: [ChallengePlan]) throws {
        try replace(challenges, kind: DocumentKind.challenge) { $0.id.uuidString }
    }

    func save(notices: [NoticeLedgerEntry]) throws {
        try replace(notices, kind: DocumentKind.notice) { $0.key }
    }

    func save(extras: AppExtras) throws {
        try replace([extras], kind: DocumentKind.extras) { _ in "main" }
    }

    func save(repositories: [SavedRepository]) throws {
        try replace(repositories, kind: DocumentKind.repository) { $0.path }
    }

    func save(challengeWindows: [ChallengeCommitWindow]) throws {
        try replace(challengeWindows, kind: DocumentKind.challengeWindow) { $0.challengeID.uuidString }
    }

    func save(commitRanges: [CommitRangeCache]) throws {
        try replace(commitRanges, kind: DocumentKind.commitRange) { $0.key }
    }

    func save(session: StudySession) throws {
        let id = session.id
        let descriptor = FetchDescriptor<StudySessionRecord>(predicate: #Predicate { $0.sessionID == id })
        if let existing = try context.fetch(descriptor).first {
            existing.trackName = session.trackName
            existing.stateRaw = session.state.rawValue
            existing.accumulated = session.accumulated
            existing.runningSince = session.runningSince
            existing.endedAt = session.endedAt
            existing.learned = session.learned
            existing.challenges = session.challenges
            existing.topicName = session.topicName
            existing.projectID = session.projectID?.uuidString ?? ""
            existing.objective = session.objective
            existing.plannedDuration = session.plannedDuration
            existing.plannedEndAt = session.plannedEndAt
            existing.trackID = session.trackID?.uuidString ?? ""
            existing.topicID = session.topicID?.uuidString ?? ""
            existing.confidence = session.confidence
            existing.implementedNotes = session.implemented
            existing.sessionLabel = session.sessionLabel
        } else {
            context.insert(StudySessionRecord(session: session))
        }
        try context.save()
    }

    func deleteSession(id: UUID) throws {
        let descriptor = FetchDescriptor<StudySessionRecord>(predicate: #Predicate { $0.sessionID == id })
        for row in try context.fetch(descriptor) {
            context.delete(row)
        }
        try context.save()
    }

    private func replaceDays(_ days: [ContributionDay]) throws {
        for row in try context.fetch(FetchDescriptor<ContributionDayRecord>()) {
            context.delete(row)
        }
        for day in days {
            context.insert(ContributionDayRecord(
                dateKey: day.date.raw,
                count: day.count,
                level: day.level.rawValue,
                colorHex: day.colorHex
            ))
        }
    }

    private func documents<T: Decodable>(_ type: T.Type, kind: String) -> [T] {
        let rows = (try? context.fetch(FetchDescriptor<DocumentRecord>())) ?? []
        return rows.filter { $0.kind == kind }.compactMap { DocumentCodec.decode(type, from: $0.payload) }
    }

    private func replace<T: Encodable>(_ values: [T], kind: String, id: (T) -> String) throws {
        for row in try context.fetch(FetchDescriptor<DocumentRecord>()) where row.kind == kind {
            context.delete(row)
        }
        for value in values {
            let payload = try DocumentCodec.encode(value)
            context.insert(DocumentRecord(documentID: "\(kind):\(id(value))", kind: kind, payload: payload))
        }
        try context.save()
    }

    private func preferenceRecord() throws -> PreferenceRecord {
        let id = "main"
        let descriptor = FetchDescriptor<PreferenceRecord>(predicate: #Predicate { $0.singleton == id })
        if let existing = try context.fetch(descriptor).first { return existing }
        let created = PreferenceRecord()
        context.insert(created)
        try context.save()
        return created
    }

    private func syncRecord() throws -> SyncRecord {
        let id = "main"
        let descriptor = FetchDescriptor<SyncRecord>(predicate: #Predicate { $0.singleton == id })
        if let existing = try context.fetch(descriptor).first { return existing }
        let created = SyncRecord()
        context.insert(created)
        try context.save()
        return created
    }

    private func map(_ record: PreferenceRecord) -> UserPreferences {
        UserPreferences(
            dailyCommitTarget: record.dailyCommitTarget,
            weeklyActiveDaysTarget: record.weeklyActiveDaysTarget,
            monthlyContributionTarget: record.monthlyContributionTarget,
            annualCommitTarget: record.annualCommitTarget,
            weeklyLearningSessionTarget: record.weeklyLearningSessionTarget,
            workingWeekdays: record.workingWeekdays,
            restWeekdays: record.restWeekdays,
            oneOffRestDays: record.oneOffRestDays,
            reminderHour: record.reminderHour,
            reminderMinute: record.reminderMinute,
            quietStartHour: record.quietStartHour,
            quietEndHour: record.quietEndHour,
            inactivityRemindersEnabled: record.inactivityRemindersEnabled,
            maskPrivateDetails: record.maskPrivateDetails,
            syncIntervalMinutes: max(15, record.syncIntervalMinutes),
            menuBarMode: MenuBarMode(rawValue: record.menuBarModeRaw) ?? .progress,
            onboardingCompleted: record.onboardingCompleted,
            launchAtLoginRequested: record.launchAtLoginRequested,
            sounds: SoundPreferences(
                notificationSoundsEnabled: record.notificationSoundsEnabled,
                inAppSoundsEnabled: record.inAppSoundsEnabled,
                inAppVolume: record.inAppVolume,
                focusCompletion: SoundAsset(rawValue: record.focusCompletionSoundRaw) ?? .focusComplete,
                reminder: SoundAsset(rawValue: record.reminderSoundRaw) ?? .reminder,
                achievement: SoundAsset(rawValue: record.achievementSoundRaw) ?? .achievement
            )
        )
    }

    private func profile(from record: PreferenceRecord) -> GitHubProfile? {
        guard !record.githubLogin.isEmpty else { return nil }
        return GitHubProfile(
            login: record.githubLogin,
            name: record.githubName.isEmpty ? nil : record.githubName,
            avatarURL: URL(string: record.avatarURL)
        )
    }

    private func map(_ record: SyncRecord) -> SyncBook {
        let year: ContributionCollection? = record.hasYear ? ContributionCollection(
            totalContributions: record.totalContributions,
            commitContributions: record.commitContributions,
            issueContributions: record.issueContributions,
            pullRequestContributions: record.pullRequestContributions,
            reviewContributions: record.reviewContributions,
            repositoryContributions: record.repositoryContributions,
            restrictedCount: record.restrictedCount,
            hasAnyRestrictedContributions: record.hasAnyRestricted,
            days: []
        ) : nil
        return SyncBook(
            lastAttemptAt: record.lastAttemptAt,
            lastSuccessAt: record.lastSuccessAt,
            lastError: record.lastError.isEmpty ? nil : record.lastError,
            rateLimitRemaining: record.rateLimitRemaining,
            rateLimitReset: record.rateLimitReset,
            consecutiveFailures: record.consecutiveFailures,
            needsReauth: record.needsReauth,
            lastInactivityNoticeDay: DateKey(raw: record.lastInactivityNoticeDay),
            lastSyncNoticeDay: DateKey(raw: record.lastSyncNoticeDay),
            todayKey: record.hasToday ? DateKey(raw: record.todayKey) : nil,
            todayCommits: record.hasToday ? record.todayCommits : nil,
            todayContributions: record.hasToday ? record.todayContributions : nil,
            todayIssues: record.hasToday ? record.todayIssues : nil,
            todayPullRequests: record.hasToday ? record.todayPullRequests : nil,
            todayReviews: record.hasToday ? record.todayReviews : nil,
            sawPrivateRepository: record.sawPrivateRepository,
            year: year
        )
    }

    private func apply(_ book: SyncBook, to record: SyncRecord, includeTotals: Bool) {
        record.lastAttemptAt = book.lastAttemptAt
        record.lastSuccessAt = book.lastSuccessAt
        record.lastError = book.lastError ?? ""
        record.rateLimitRemaining = book.rateLimitRemaining
        record.rateLimitReset = book.rateLimitReset
        record.consecutiveFailures = book.consecutiveFailures
        record.needsReauth = book.needsReauth
        record.lastInactivityNoticeDay = book.lastInactivityNoticeDay?.raw ?? record.lastInactivityNoticeDay
        record.lastSyncNoticeDay = book.lastSyncNoticeDay?.raw ?? record.lastSyncNoticeDay
        record.sawPrivateRepository = book.sawPrivateRepository
        if let today = book.todayKey, let commits = book.todayCommits, let contributions = book.todayContributions {
            record.hasToday = true
            record.todayKey = today.raw
            record.todayCommits = commits
            record.todayContributions = contributions
            record.todayIssues = book.todayIssues ?? 0
            record.todayPullRequests = book.todayPullRequests ?? 0
            record.todayReviews = book.todayReviews ?? 0
        }
        if includeTotals, let year = book.year {
            record.hasYear = true
            record.totalContributions = year.totalContributions
            record.commitContributions = year.commitContributions
            record.issueContributions = year.issueContributions
            record.pullRequestContributions = year.pullRequestContributions
            record.reviewContributions = year.reviewContributions
            record.repositoryContributions = year.repositoryContributions
            record.restrictedCount = year.restrictedCount
            record.hasAnyRestricted = year.hasAnyRestrictedContributions
        }
    }

    private func day(from record: ContributionDayRecord) -> ContributionDay? {
        guard let key = DateKey(raw: record.dateKey) else { return nil }
        return ContributionDay(
            date: key,
            count: record.count,
            level: ContributionLevel(rawValue: record.level) ?? .none,
            colorHex: record.colorHex
        )
    }

    private func activity(from record: ActivityRecord) -> ActivityEvent? {
        guard let kind = ActivityKind(rawValue: record.kind) else { return nil }
        return ActivityEvent(
            id: record.eventID,
            occurredAt: record.occurredAt,
            kind: kind,
            repositoryName: record.repositoryName,
            isPrivate: record.isPrivate,
            isRestricted: record.isRestricted,
            detail: record.detail.isEmpty ? nil : record.detail,
            detailSource: DetailSource(rawValue: record.detailSource) ?? .unavailable,
            commitCount: record.commitCount
        )
    }
}
