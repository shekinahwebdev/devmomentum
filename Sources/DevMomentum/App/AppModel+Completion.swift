import Foundation
import AppKit
import DevMomentumCore

enum DevicePhase: Equatable {
    case idle
    case waiting(code: String, page: URL, status: String)
    case failed(String)
}

extension AppModel {
    var weeklyReviewIsDue: Bool {
        let friday = Calendar.current.component(.weekday, from: Date()) == 6
        guard friday else { return false }
        return challenges.contains { plan in
            ChallengeActivation.running(plan, today: localToday)
                && plan.reviews.contains { $0.kind == .weekly && !$0.isComplete }
        }
    }

    var pendingGoalCount: Int {
        goals.filter { goal in
            if case .tracked(_, _, let complete) = goalReadout(goal) {
                return !complete && goal.start <= localToday
            }
            return false
        }.count
    }

    var activeChallengeFraction: Double? {
        guard let plan = challenges.first(where: { ChallengeActivation.running($0, today: localToday) }) else { return nil }
        let shown = ChallengeScoring.countedGoals(plan, evidence: challengeEvidence(for: plan))
        let draft = ChallengeDraft(name: plan.draft.name, starts: plan.draft.starts, ends: plan.draft.ends, goals: shown, isActive: true, activation: plan.draft.activation)
        return ChallengeMath.progress(of: draft, on: localToday, calendar: .current).fraction
    }

    func saveExtras() {
        try? store?.save(extras: extras)
    }

    func deleteProject(_ id: UUID) {
        projects.removeAll { $0.id == id }
        saveProjects()
    }

    @discardableResult
    func recordManualSession(track: String, topic: String = "", minutes: Int, learned: String, challenges: String, on day: DateKey) -> Bool {
        let when = day.date(in: .current) ?? Date()
        let session = StudySession(
            id: UUID(),
            trackName: track.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Independent study" : track,
            state: .completed,
            accumulated: TimeInterval(max(1, minutes) * 60),
            runningSince: nil,
            startedAt: when,
            endedAt: when,
            learned: learned,
            challenges: challenges,
            topicName: topic.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        guard !SessionLedger.isDuplicate(session, among: sessions, calendar: .current) else { return false }
        sessions.insert(session, at: 0)
        try? store?.save(session: session)
        return true
    }

    func beginDeviceFlow(includePrivate: Bool) {
        let clientID = extras.oauthClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientID.isEmpty, !clientID.contains(" ") else {
            devicePhase = .failed("Enter the OAuth app’s client ID. DevMomentum does not include a client secret.")
            return
        }
        deviceTask?.cancel()
        devicePhase = .waiting(code: "Requesting…", page: URL(string: "https://github.com/login/device")!, status: "Contacting GitHub.")
        let scope = OAuthScope.requested(includePrivate: includePrivate)
        deviceTask = Task { await runDeviceFlow(clientID: clientID, scope: scope) }
    }

    func cancelDeviceFlow() {
        deviceTask?.cancel()
        deviceTask = nil
        devicePhase = .idle
    }

    func addRepository(path: String) {
        let cleaned = URL(fileURLWithPath: path).standardizedFileURL.path
        guard !repositories.contains(where: { $0.path == cleaned }) else { return }
        repositories.append(SavedRepository(path: cleaned))
        try? store?.save(repositories: repositories)
        scanRepositories()
    }

    func removeRepository(path: String) {
        repositories.removeAll { $0.path == path }
        localSnapshots[path] = nil
        try? store?.save(repositories: repositories)
    }

    func linkRepository(path: String, projectID: UUID?, trackID: UUID?) {
        guard let index = repositories.firstIndex(where: { $0.path == path }) else { return }
        repositories[index].projectID = projectID
        repositories[index].trackID = trackID
        try? store?.save(repositories: repositories)
    }

    func scanRepositories() {
        for repository in repositories {
            switch Self.inspectRepository(at: repository.path) {
            case .success(let snapshot):
                localSnapshots[repository.path] = snapshot
            case .failure:
                localSnapshots[repository.path] = nil
            }
        }
    }

    func exportPayload() throws -> Data {
        let bundle = ExportBundle(
            preferences: preferences,
            projects: projects,
            tracks: tracks,
            goals: goals,
            challenges: challenges,
            sessions: sessions,
            repositories: repositories.map(\.path)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(bundle)
    }

    static func inspectRepository(at path: String) -> Result<LocalGitSnapshot, GitInspectionError> {
        guard FileManager.default.fileExists(atPath: path) else { return .failure(.missing) }
        guard let inside = git(["rev-parse", "--is-inside-work-tree"], path), inside.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
            return .failure(.notARepository)
        }
        let branch = LocalGitParser.branch(git(["rev-parse", "--abbrev-ref", "HEAD"], path) ?? "")
        let log = LocalGitParser.logLine(git(["log", "-1", "--format=%cI%x1f%s"], path) ?? "")
        let unpushed = LocalGitParser.unpushedCount(git(["rev-list", "--count", "@{upstream}..HEAD"], path) ?? "")
        return .success(LocalGitSnapshot(branch: branch, committedAt: log.date, subject: log.subject, unpushed: unpushed))
    }

    private static func git(_ arguments: [String], _ path: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", path] + arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        return String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
    }

    private func runDeviceFlow(clientID: String, scope: String) async {
        do {
            let authorization = try await client.requestDeviceCode(clientID: clientID, scope: scope, now: Date())
            devicePhase = .waiting(code: authorization.userCode, page: authorization.verificationURI, status: "Enter this code on GitHub.")
            var interval = authorization.interval
            while !Task.isCancelled, Date() < authorization.expiresAt {
                try await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { return }
                let poll = try await client.pollDevice(clientID: clientID, deviceCode: authorization.deviceCode, currentInterval: interval)
                switch poll {
                case .pending:
                    devicePhase = .waiting(code: authorization.userCode, page: authorization.verificationURI, status: DeviceFlow.safePollMessage(poll))
                case .slowDown(let next):
                    interval = next
                    devicePhase = .waiting(code: authorization.userCode, page: authorization.verificationURI, status: DeviceFlow.safePollMessage(poll))
                case .approved(let token):
                    try await connect(token: token)
                    extras.authMethod = "oauth"
                    saveExtras()
                    devicePhase = .idle
                    return
                case .expired, .denied, .rejectedClient, .deviceFlowDisabled, .failed:
                    devicePhase = .failed(DeviceFlow.safePollMessage(poll))
                    return
                }
            }
            if !Task.isCancelled {
                devicePhase = .failed(DeviceFlow.safePollMessage(.expired))
            }
        } catch let error as GitHubError {
            devicePhase = .failed(error.safeSummary)
        } catch let error as ConnectError {
            devicePhase = .failed(error.localizedDescription)
        } catch is CancellationError {
            devicePhase = .idle
        } catch {
            devicePhase = .failed(GitHubError.network.safeSummary)
        }
    }
}

enum GitInspectionError: Error {
    case missing
    case notARepository
}

private struct ExportBundle: Encodable {
    var preferences: UserPreferences
    var projects: [EngineeringProject]
    var tracks: [LearningTrack]
    var goals: [EngineeringGoal]
    var challenges: [ChallengePlan]
    var sessions: [StudySession]
    var repositories: [String]
}
