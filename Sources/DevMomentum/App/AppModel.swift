import Foundation
import os
import AppKit
import SwiftData
import UserNotifications
import ServiceManagement
import DevMomentumCore

enum Log {
    static let sync = Logger(subsystem: "com.devmomentum.DevMomentum", category: "sync")
}

enum AppDatabase {
    static func configuration(schema: Schema) throws -> ModelConfiguration {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let folder = support.appendingPathComponent("DevMomentum", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        StartupTrace.mark("database-folder")
        let destination = folder.appendingPathComponent("DevMomentum.store")
        if !FileManager.default.fileExists(atPath: destination.path) {
            let legacy = support.appendingPathComponent("default.store")
            if FileManager.default.fileExists(atPath: legacy.path), looksLikeDevMomentumStore(legacy) {
                do {
                    try copySQLite(from: legacy, to: destination)
                } catch {
                    try? FileManager.default.removeItem(at: destination)
                }
            }
        }
        return ModelConfiguration(schema: schema, url: destination)
    }

    private static func looksLikeDevMomentumStore(_ url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              data.count < 20_000_000 else { return false }
        return data.range(of: Data("ZPREFERENCERECORD".utf8)) != nil
    }

    private static func copySQLite(from source: URL, to destination: URL) throws {
        try FileManager.default.copyItem(at: source, to: destination)
        for suffix in ["-wal", "-shm"] {
            let side = URL(fileURLWithPath: source.path + suffix)
            guard FileManager.default.fileExists(atPath: side.path) else { continue }
            try FileManager.default.copyItem(at: side, to: URL(fileURLWithPath: destination.path + suffix))
        }
    }
}

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case overview
    case contributions
    case projects
    case learning
    case goals
    case analytics
    case activity
    case challenge
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .contributions: return "Contributions"
        case .projects: return "Projects"
        case .learning: return "Learning"
        case .goals: return "Goals"
        case .analytics: return "Analytics"
        case .activity: return "Activity History"
        case .challenge: return "Focus Challenge"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .contributions: return "chart.bar"
        case .projects: return "folder"
        case .learning: return "book"
        case .goals: return "flag"
        case .analytics: return "chart.xyaxis.line"
        case .activity: return "clock"
        case .challenge: return "calendar"
        case .settings: return "gearshape"
        }
    }

    var isPlanned: Bool {
        switch self {
        case .overview, .contributions, .settings, .projects, .learning, .goals, .challenge, .analytics, .activity: return false
        }
    }
}

enum ConnectError: LocalizedError {
    case empty
    case message(String)

    var errorDescription: String? {
        switch self {
        case .empty:
            return "Enter a GitHub token without spaces."
        case .message(let text):
            return text
        }
    }
}

@MainActor
@Observable
final class AppModel {
    static let shared: AppModel = {
        do {
            let schema = Schema([
                PreferenceRecord.self,
                SyncRecord.self,
                ContributionDayRecord.self,
                ActivityRecord.self,
                StudySessionRecord.self,
                DocumentRecord.self
            ])
            StartupTrace.mark("schema-ready")
            let configuration = try AppDatabase.configuration(schema: schema)
            StartupTrace.mark("configuration-ready")
            let container = try ModelContainer(for: schema, configurations: [configuration])
            StartupTrace.mark("container-ready")
            return AppModel(container: container, store: LocalStore(context: container.mainContext), launchFailure: nil)
        } catch {
            Log.sync.error("Local database failed to open")
            return AppModel(container: nil, store: nil, launchFailure: "DevMomentum couldn't open its local database.")
        }
    }()

    let launchFailure: String?
    private let container: ModelContainer?
    let store: LocalStore?
    let client: GitHubClient
    let credentials: KeychainCredentialStore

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
    var localSnapshots: [String: LocalGitSnapshot]
    var devicePhase: DevicePhase
    var tokenConnected = false
    /// False until the background Keychain read finishes. Cached data stays available either way.
    var credentialResolved = false
    var isSyncing = false
    var banner: String?
    var repositoryCatalog: [GitHubRepository] = []
    var repositoryNextPage: Int? = 1
    var repositoryLoading = false
    var repositoryNote = ""
    var repositoryRemaining: Int?
    var notificationTestMessage: String?
    var loginItemMessage: String?
    var focusDurationNotice: String?
    var section: AppSection = .overview

    @ObservationIgnored private var syncGeneration = UUID()
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var didLaunch = false
    @ObservationIgnored private var wakeObserver: NSObjectProtocol?
    @ObservationIgnored var deviceTask: Task<Void, Never>?

    init(container: ModelContainer?, store: LocalStore?, launchFailure: String?) {
        self.container = container
        self.store = store
        self.launchFailure = launchFailure
        self.client = GitHubClient()
        self.credentials = KeychainCredentialStore()
        self.preferences = .default
        self.sync = .empty
        self.days = []
        self.activities = []
        self.sessions = []
        self.projects = []
        self.tracks = []
        self.goals = []
        self.challenges = []
        self.notices = []
        self.extras = .empty
        self.repositories = []
        self.challengeWindows = []
        self.commitRanges = []
        self.localSnapshots = [:]
        self.devicePhase = .idle
        StartupTrace.mark("model-fields-ready")
        reload()
        StartupTrace.mark("initial-load")
        refreshChallengeStates()
        StartupTrace.mark("templates-ready")
    }

    var localToday: DateKey { DateKey(date: Date(), calendar: .current) }

    var todayVerification: TodayVerification {
        TodayBoard.verify(
            recordDay: sync.todayKey,
            commits: sync.todayCommits,
            contributions: sync.todayContributions,
            issues: sync.todayIssues,
            pullRequests: sync.todayPullRequests,
            reviews: sync.todayReviews,
            localToday: localToday
        )
    }

    var dayCounts: [DateKey: Int] {
        days.reduce(into: [:]) { $0[$1.date] = $1.count }
    }

    var streaks: StreakResult {
        StreakCalculator.calculate(days: dayCounts, today: localToday, rest: preferences.restPolicy, calendar: .current)
    }

    var yearStats: YearStats {
        ContributionMath.yearStats(days: days, year: Calendar.current.component(.year, from: Date()), calendar: .current)
    }

    var weeklyActiveDays: Int {
        ContributionMath.activeDays(inWeekOf: localToday, days: dayCounts, calendar: .current)
    }

    var activeSession: StudySession? {
        sessions.first { $0.state != .completed }
    }

    var sessionsCompletedToday: Int {
        sessions.filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            return DateKey(date: ended, calendar: .current) == localToday
        }.count
    }

    var sessionsCompletedThisWeek: Int {
        guard let interval = Calendar.current.dateInterval(of: .weekOfYear, for: Date()) else { return 0 }
        return sessions.filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            return interval.contains(ended)
        }.count
    }

    var menuBarLabel: String {
        let commits: Int?
        if case .verified(let value, _, _, _, _) = todayVerification {
            commits = value
        } else {
            commits = nil
        }
        return MenuBarText.label(mode: preferences.menuBarMode, verifiedCommits: commits, target: preferences.dailyCommitTarget)
    }

    var greeting: String {
        Greeting.text(name: profile?.name ?? profile?.login, at: Date(), calendar: .current)
    }

    var githubConnectionStatus: GitHubConnectionStatus {
        GitHubConnection.status(
            credentialResolved: credentialResolved,
            credentialPresent: tokenConnected,
            isSyncing: isSyncing,
            needsReauth: sync.needsReauth,
            rateLimitReset: sync.rateLimitReset,
            lastError: sync.lastError,
            lastSuccessAt: sync.lastSuccessAt
        )
    }

    var connectionStatus: String {
        githubConnectionStatus.title
    }

    var dailyMomentum: DailyMomentumSnapshot {
        let commits: Int?
        let commitsUnavailable: Bool
        switch todayVerification {
        case .verified(let value, _, _, _, _):
            commits = value
            commitsUnavailable = false
        case .unavailable:
            commits = nil
            commitsUnavailable = true
        }
        let todays = goals.filter { goal in
            GoalCalendar.isActiveToday(goal, today: localToday)
        }.map { goal -> (String, Bool, Bool) in
            switch goalReadout(goal) {
            case .tracked(_, _, let complete):
                return (goal.name, complete, false)
            case .scheduled:
                return (goal.name, false, true)
            case .unavailable:
                return (goal.name, false, false)
            }
        }
        return DailyMomentum.snapshot(
            DailyMomentum.Inputs(
                dailyCommitTarget: preferences.dailyCommitTarget,
                weeklyLearningSessionTarget: preferences.weeklyLearningSessionTarget,
                verifiedCommits: commits,
                commitsUnavailable: commitsUnavailable,
                sessionsCompletedToday: sessionsCompletedToday,
                focusSecondsToday: focusSecondsToday,
                todaysGoals: todays,
                workingDaysPerWeek: max(1, preferences.workingWeekdays.count)
            )
        )
    }

    private var focusSecondsToday: TimeInterval {
        let today = sessions.filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            return DateKey(date: ended, calendar: .current) == localToday
        }
        var seconds = today.reduce(0) { $0 + $1.elapsed(at: Date()) }
        if let active = activeSession { seconds += active.elapsed(at: Date()) }
        return seconds
    }

    var lastSyncText: String {
        guard let success = sync.lastSuccessAt else { return "No successful sync yet" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Last successful sync \(formatter.localizedString(for: success, relativeTo: Date()))"
    }

    var privateExplanation: String {
        guard let year = sync.year else {
            return "Private activity is described after a successful sync. Until then, DevMomentum will not show it as zero."
        }
        return PrivateContributionCopy.explanation(
            restrictedCount: year.restrictedCount,
            hasRestricted: year.hasAnyRestrictedContributions,
            sawPrivateRepository: sync.sawPrivateRepository
        )
    }

    var isRestToday: Bool {
        preferences.restPolicy.isRest(localToday, calendar: .current)
    }

    func onLaunch() {
        guard !didLaunch else { return }
        didLaunch = true
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.nudge()
            }
        }
        startLoop()
        let keychain = credentials
        // SecItemCopyMatching stays off the main thread. A new ad-hoc signature can make
        // the Keychain authorization wait several seconds. Skipping the prompt would risk
        // treating a present token as missing, so the wait is left intact.
        Task.detached {
            let connected = (try? keychain.loadToken()) != nil
            await MainActor.run {
                StartupTrace.mark("keychain-ready")
                self.credentialResolved = true
                self.tokenConnected = connected
                if connected, !self.sync.needsReauth, self.syncIsDue, SyncSchedule.allowsRequest(now: Date(), rateLimitReset: self.sync.rateLimitReset) {
                    self.refresh()
                } else {
                    Task { await self.evaluateReminders() }
                }
            }
        }
    }

    func nudge() {
        startLoop()
        if tokenConnected, !sync.needsReauth, syncIsDue, SyncSchedule.allowsRequest(now: Date(), rateLimitReset: sync.rateLimitReset) {
            refresh()
        } else {
            Task { await evaluateReminders() }
        }
    }

    func refresh() {
        guard store != nil else { return }
        guard tokenConnected else {
            banner = "Connect a GitHub token before refreshing."
            return
        }
        guard SyncSchedule.allowsRequest(now: Date(), rateLimitReset: sync.rateLimitReset) else {
            banner = GitHubError.rateLimited(resetAt: sync.rateLimitReset, remaining: sync.rateLimitRemaining).safeSummary
            return
        }
        let generation = UUID()
        syncGeneration = generation
        syncTask?.cancel()
        syncTask = Task { @MainActor in
            await self.syncBody(generation: generation)
            await self.evaluateReminders()
        }
    }

    func connect(token: String) async throws {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else {
            throw ConnectError.empty
        }
        guard let store else { throw ConnectError.message(launchFailure ?? "The local database is unavailable.") }
        let profile: GitHubProfile
        do {
            profile = try await client.authenticatedUser(token: trimmed)
        } catch let error as GitHubError {
            throw ConnectError.message(error.safeSummary)
        } catch {
            throw ConnectError.message(GitHubError.network.safeSummary)
        }
        do {
            try credentials.saveToken(trimmed)
        } catch {
            throw ConnectError.message("GitHub accepted the token, but the Keychain could not store it. Open the signed DevMomentum app and try again.")
        }
        tokenConnected = true
        sync.needsReauth = false
        self.profile = profile
        try? store.save(profile: profile)
        let generation = UUID()
        syncGeneration = generation
        await syncBody(generation: generation)
    }

    func disconnect(clearCache: Bool) {
        try? credentials.deleteToken()
        tokenConnected = false
        extras.authMethod = "none"
        saveExtras()
        if clearCache {
            try? store?.clearGitHubData()
        }
        reload()
        banner = clearCache ? "GitHub was disconnected and the cached contribution data was removed." : "GitHub was disconnected. Cached contribution data is still on this Mac."
    }

    func clearCachedGitHubData() {
        try? store?.clearGitHubData()
        reload()
        banner = "Cached GitHub data was removed from this Mac."
    }

    func updatePreferences(_ body: (inout UserPreferences) -> Void) {
        body(&preferences)
        preferences.dailyCommitTarget = min(max(preferences.dailyCommitTarget, 0), 100)
        preferences.weeklyActiveDaysTarget = min(max(preferences.weeklyActiveDaysTarget, 0), 7)
        preferences.monthlyContributionTarget = min(max(preferences.monthlyContributionTarget, 0), 10_000)
        preferences.annualCommitTarget = min(max(preferences.annualCommitTarget, 0), 100_000)
        preferences.weeklyLearningSessionTarget = min(max(preferences.weeklyLearningSessionTarget, 0), 100)
        preferences.syncIntervalMinutes = min(max(preferences.syncIntervalMinutes, 15), 24 * 60)
        preferences.reminderHour = min(max(preferences.reminderHour, 0), 23)
        preferences.reminderMinute = min(max(preferences.reminderMinute, 0), 59)
        try? store?.save(preferences: preferences)
        startLoop()
    }

    func finishOnboarding() {
        updatePreferences { $0.onboardingCompleted = true }
    }

    func replayOnboarding() {
        updatePreferences { $0.onboardingCompleted = false }
    }

    func toggleRestToday() {
        let key = localToday.raw
        updatePreferences { preferences in
            if preferences.oneOffRestDays.contains(key) {
                preferences.oneOffRestDays.removeAll { $0 == key }
            } else {
                preferences.oneOffRestDays.append(key)
            }
        }
    }

    func requestNotifications() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    func sendTestNotification() async {
        let center = UNUserNotificationCenter.current()
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            settings = await center.notificationSettings()
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            notificationTestMessage = "macOS has not allowed notifications, so the test was not sent."
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "DevMomentum"
        content.body = "This is a test notification. Scheduled reminders still follow quiet hours, working days, rest days, and snooze."
        content.sound = NotificationSoundPlayer.shared.notificationSound(for: .reminder, preferences: preferences.sounds) ?? .default
        content.categoryIdentifier = "devmomentum.notice"
        let request = UNNotificationRequest(identifier: "devmomentum.test", content: content, trigger: nil)
        do {
            try await center.add(request)
            notificationTestMessage = "macOS accepted the test notification."
        } catch {
            notificationTestMessage = "macOS did not accept the test notification."
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
            updatePreferences { $0.launchAtLoginRequested = enabled }
            switch SMAppService.mainApp.status {
            case .enabled:
                loginItemMessage = "macOS will open DevMomentum at login."
            case .requiresApproval:
                loginItemMessage = "macOS needs approval in System Settings before DevMomentum can open at login."
            default:
                loginItemMessage = enabled ? "macOS did not register DevMomentum for login startup." : "DevMomentum will not open at login."
            }
        } catch {
            loginItemMessage = "macOS could not change login startup. Use the signed DevMomentum app bundle, ideally from a stable folder, and try again."
        }
    }

    func discardSession(playFeedback: Bool = false) {
        guard let current = activeSession else { return }
        sessions.removeAll { $0.id == current.id }
        try? store?.deleteSession(id: current.id)
        focusDurationNotice = nil
        if playFeedback {
            NotificationSoundPlayer.shared.playInApp(.reminder, preferences: preferences.sounds)
        }
    }

    func pauseSession() {
        guard let current = activeSession else { return }
        replace(current.pausing(at: Date()))
    }

    func resumeSession() {
        guard let current = activeSession else { return }
        replace(current.resuming(at: Date()))
    }

    func maintainFocusSession() {
        guard let current = activeSession, current.state == .running else { return }
        guard current.durationReached(at: Date()) else { return }
        replace(current.pausing(at: Date()))
        focusDurationNotice = "Planned duration reached. The timer is paused."
        NotificationSoundPlayer.shared.playInApp(preferences.sounds.focusCompletion, preferences: preferences.sounds)
    }

    func replace(_ session: StudySession) {
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)
        try? store?.save(session: session)
    }

    func reload() {
        guard let store, let state = try? store.load() else { return }
        preferences = state.preferences
        profile = state.profile
        sync = state.sync
        days = state.days
        activities = state.activities
        sessions = state.sessions
        projects = state.projects
        tracks = state.tracks
        goals = state.goals
        challenges = state.challenges.map { ChallengeActivation.refreshed($0, today: localToday) }
        notices = state.notices
        extras = state.extras
        repositories = state.repositories
        challengeWindows = state.challengeWindows
        commitRanges = state.commitRanges
    }

    func challengeEvidence(for plan: ChallengePlan) -> ChallengeEvidence {
        let through = min(localToday, plan.draft.ends)
        let window = challengeWindows
            .filter { $0.challengeID == plan.id && $0.from == plan.draft.starts && $0.through >= plan.draft.starts && $0.through <= through }
            .max { $0.through < $1.through }
        return ChallengeEvidence(
            sessions: sessions,
            tracks: tracks,
            projects: projects,
            verifiedCommits: window?.commitContributions,
            verifiedThrough: window?.through,
            contributionDays: dayCounts,
            today: localToday,
            calendar: .current
        )
    }

    private var syncIsDue: Bool {
        SyncSchedule.nextSync(
            now: Date(),
            lastSuccess: sync.lastSuccessAt,
            lastAttempt: sync.lastAttemptAt,
            consecutiveFailures: sync.consecutiveFailures,
            interval: preferences.syncInterval,
            rateLimitReset: sync.rateLimitReset,
            needsReauth: sync.needsReauth
        ) <= Date()
    }

    private func startLoop() {
        loop?.cancel()
        loop = Task { @MainActor in
            while !Task.isCancelled {
                let delay = self.secondsUntilNextWake()
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self.maintainFocusSession()
                if self.tokenConnected,
                   !self.sync.needsReauth,
                   self.syncIsDue,
                   SyncSchedule.allowsRequest(now: Date(), rateLimitReset: self.sync.rateLimitReset) {
                    let generation = UUID()
                    self.syncGeneration = generation
                    await self.syncBody(generation: generation)
                }
                await self.evaluateReminders()
            }
        }
    }

    private func secondsUntilNextWake() -> Double {
        let now = Date()
        let syncAt = SyncSchedule.nextSync(
            now: now,
            lastSuccess: sync.lastSuccessAt,
            lastAttempt: sync.lastAttemptAt,
            consecutiveFailures: sync.consecutiveFailures,
            interval: preferences.syncInterval,
            rateLimitReset: sync.rateLimitReset,
            needsReauth: sync.needsReauth
        )
        let delta = min(syncAt, nextReminderDate(from: now)).timeIntervalSince(now)
        if delta < 5 { return 30 }
        return min(delta, 6 * 60 * 60)
    }

    private func nextReminderDate(from now: Date) -> Date {
        let calendar = Calendar.current
        var clocks = [(preferences.reminderHour, preferences.reminderMinute)]
        clocks += projects.filter(\.reminder.enabled).map { ($0.reminder.hour, $0.reminder.minute) }
        clocks += tracks.filter(\.reminder.enabled).map { ($0.reminder.hour, $0.reminder.minute) }
        let candidates = clocks.map { hour, minute in
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = hour
            components.minute = minute
            let today = calendar.date(from: components) ?? now
            if today > now { return today }
            return calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(3600)
        }
        return candidates.min() ?? now.addingTimeInterval(3600)
    }

    private func refreshChallengeCommitWindows(token: String) async {
        guard let store else { return }
        var updated = challengeWindows
        for plan in challenges where plan.approved && localToday >= plan.draft.starts {
            let through = min(localToday, plan.draft.ends)
            guard through >= plan.draft.starts else { continue }
            do {
                let commits = try await client.fetchCommitContributions(
                    token: token,
                    from: plan.draft.starts,
                    through: through,
                    calendar: .current
                )
                let window = ChallengeCommitWindow(
                    challengeID: plan.id,
                    from: plan.draft.starts,
                    through: through,
                    commitContributions: commits,
                    verifiedAt: Date()
                )
                updated.removeAll { $0.challengeID == plan.id }
                updated.append(window)
            } catch {
                Log.sync.info("Challenge commit window was not refreshed")
            }
        }
        challengeWindows = updated
        try? store.save(challengeWindows: updated)
        await refreshWeekCommitCache(token: token)
    }

    private func refreshWeekCommitCache(token: String) async {
        guard let store else { return }
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: Date()) else { return }
        let from = DateKey(date: interval.start, calendar: calendar)
        let last = DateKey(date: interval.end.addingTimeInterval(-1), calendar: calendar)
        let through = min(localToday, last)
        if let cached = commitRanges.first(where: { $0.key == "week" }), cached.from == from, cached.through == through {
            return
        }
        do {
            let commits = try await client.fetchCommitContributions(token: token, from: from, through: through, calendar: calendar)
            var updated = commitRanges.filter { $0.key != "week" }
            updated.append(CommitRangeCache(key: "week", from: from, through: through, commits: commits))
            commitRanges = updated
            try? store.save(commitRanges: updated)
        } catch {
            Log.sync.info("Weekly commit total was not refreshed")
        }
    }

    private func syncBody(generation: UUID) async {
        guard let store else { return }
        guard generation == syncGeneration else { return }
        guard let token = try? credentials.loadToken(), !token.isEmpty else {
            tokenConnected = false
            return
        }
        isSyncing = true
        defer {
            if generation == syncGeneration { isSyncing = false }
        }
        sync.lastAttemptAt = Date()
        try? store.saveFailure(book: sync)
        do {
            let snapshot = try await client.fetchSnapshot(token: token, now: Date(), calendar: .current)
            guard generation == syncGeneration, !Task.isCancelled else { return }
            sync.needsReauth = false
            try store.saveSnapshot(snapshot, at: Date(), calendar: .current, book: sync)
            reload()
            await refreshChallengeCommitWindows(token: token)
            banner = nil
            Log.sync.info("Sync succeeded")
        } catch let error as GitHubError where error == .cancelled {
            return
        } catch is CancellationError {
            return
        } catch let error as GitHubError {
            guard generation == syncGeneration else { return }
            sync.consecutiveFailures += 1
            sync.lastError = error.safeSummary
            if error == .unauthorized {
                sync.needsReauth = true
            }
            if case .rateLimited(let reset, let remaining) = error {
                if let reset { sync.rateLimitReset = reset }
                if let remaining { sync.rateLimitRemaining = remaining }
            }
            banner = error.safeSummary
            try? store.saveFailure(book: sync)
            Log.sync.error("Sync failed")
        } catch {
            guard generation == syncGeneration else { return }
            sync.consecutiveFailures += 1
            sync.lastError = GitHubError.network.safeSummary
            banner = sync.lastError
            try? store.saveFailure(book: sync)
            Log.sync.error("Sync failed")
        }
    }

    func evaluateReminders() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        guard allowed else { return }
        let commits: Int?
        let contributions: Int?
        if case .verified(let commitCount, let contributionCount, _, _, _) = todayVerification {
            commits = commitCount
            contributions = contributionCount
        } else {
            commits = nil
            contributions = nil
        }
        let situation = ReminderSituation(
            now: Date(),
            calendar: .current,
            quietStartHour: preferences.quietStartHour,
            quietEndHour: preferences.quietEndHour,
            workingWeekdays: Set(preferences.workingWeekdays),
            rest: preferences.restPolicy,
            reminderHour: preferences.reminderHour,
            reminderMinute: preferences.reminderMinute,
            commitRemindersEnabled: preferences.inactivityRemindersEnabled,
            commitTarget: preferences.dailyCommitTarget,
            verifiedCommits: commits,
            verifiedContributions: contributions,
            lastSuccess: sync.lastSuccessAt,
            freshness: max(preferences.syncInterval * 2, 3 * 60 * 60),
            projects: projects,
            tracks: tracks,
            sessions: sessions,
            goals: goalNotices(),
            challenge: activeChallengeReminderState(),
            ledger: notices,
            weeklyReviewDue: weeklyReviewIsDue
        )
        for notice in ReminderPlanner.dueNotices(situation) {
            await deliver(notice)
        }
    }

    private func deliver(_ notice: DueNotice) async {
        let content = UNMutableNotificationContent()
        content.title = "DevMomentum"
        content.body = notice.message
        content.sound = NotificationSoundPlayer.shared.notificationSound(for: notice, preferences: preferences.sounds)
        content.categoryIdentifier = "devmomentum.notice"
        content.userInfo = ["key": notice.key]
        let identifier = "devmomentum.notice.\(notice.key)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        do {
            try await center.add(request)
            notices.removeAll { $0.key == notice.key }
            notices.append(NoticeLedgerEntry(key: notice.key, sent: true))
            try? store?.save(notices: notices)
            if notice.kind == .commitTarget {
                sync.lastInactivityNoticeDay = localToday
                try? store?.saveNotice(inactivity: localToday, syncUnavailable: nil)
            }
            if notice.kind == .syncUnavailable {
                sync.lastSyncNoticeDay = localToday
                try? store?.saveNotice(inactivity: nil, syncUnavailable: localToday)
            }
        } catch {
            Log.sync.error("Notification could not be scheduled")
        }
    }
}
