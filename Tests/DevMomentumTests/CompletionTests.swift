import Foundation
import Testing
@testable import DevMomentumCore

struct DeviceFlowTests {
    @Test func deviceCodeParsesWithoutKeepingASecret() throws {
        let json = """
        {"device_code":"device-1","user_code":"ABCD-EFGH","verification_uri":"https://github.com/login/device","expires_in":900,"interval":5}
        """
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let authorization = try DeviceFlow.parseAuthorization(Data(json.utf8), now: now)
        #expect(authorization.userCode == "ABCD-EFGH")
        #expect(authorization.interval == 5)
        #expect(authorization.expiresAt == now.addingTimeInterval(900))
        #expect(!DeviceFlow.safePollMessage(.rejectedClient).contains("gho_"))
    }

    @Test func pollHandlesPendingSlowDownExpiryDenialAndApproval() {
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"authorization_pending"}"#.utf8), currentInterval: 5) == .pending)
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"slow_down","interval":10}"#.utf8), currentInterval: 5) == .slowDown(interval: 10))
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"slow_down"}"#.utf8), currentInterval: 5) == .slowDown(interval: 10))
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"expired_token"}"#.utf8), currentInterval: 5) == .expired)
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"access_denied"}"#.utf8), currentInterval: 5) == .denied)
        #expect(DeviceFlow.parsePoll(Data(#"{"error":"device_flow_disabled"}"#.utf8), currentInterval: 5) == .deviceFlowDisabled)
        let approved = DeviceFlow.parsePoll(Data(#"{"access_token":"gho_example","token_type":"bearer"}"#.utf8), currentInterval: 5)
        guard case .approved(let token) = approved else {
            Issue.record("Approval was not recognized")
            return
        }
        #expect(token == "gho_example")
        #expect(!DeviceFlow.safePollMessage(.failed).contains("gho_"))
    }

    @Test func privateScopeIsOptIn() {
        #expect(OAuthScope.requested(includePrivate: false) == "read:user")
        #expect(OAuthScope.requested(includePrivate: true).contains("repo"))
    }

    @Test func credentialFailuresStayDistinctAndRedacted() {
        let tokenBody = Data(#"{"message":"bad credentials ghp_secretToken"}"#.utf8)
        let unauthorized = GitHubFailure.classify(statusCode: 401, headers: [:], body: tokenBody)
        #expect(unauthorized == .unauthorized)
        #expect(!unauthorized!.safeSummary.contains("ghp_"))
        let scope = GitHubFailure.classify(statusCode: 403, headers: [:], body: Data(#"{"message":"resource not accessible by integration"}"#.utf8))
        #expect(scope == .insufficientPermissions)
        let org = GitHubFailure.classify(statusCode: 403, headers: [:], body: Data(#"{"message":"Resource protected by organization SAML enforcement"}"#.utf8))
        #expect(org == .organizationRestricted)
    }

    @Test func legacyDecemberSuggestionCanBeReplacedBeforeApproval() {
        var legacy = ChallengePlan.december2026()
        legacy.draft.goals = [
            ChallengeGoal(id: "active-days", name: "Active engineering days", target: 26, progress: 0, unit: "days"),
            ChallengeGoal(id: "python-sessions", name: "Python learning sessions", target: 20, progress: 0, unit: "sessions"),
            ChallengeGoal(id: "coding-hours", name: "Independent coding", target: 20, progress: 0, unit: "hours"),
            ChallengeGoal(id: "articles", name: "Technical articles", target: 2, progress: 0, unit: "articles"),
            ChallengeGoal(id: "milestones", name: "Personal project milestones", target: 2, progress: 0, unit: "milestones"),
            ChallengeGoal(id: "reviews", name: "Weekly progress reviews", target: 4, progress: 0, unit: "reviews"),
            ChallengeGoal(id: "rest-days", name: "Planned rest days", target: 5, progress: 0, unit: "days")
        ]
        let updated = ChallengeMigration.updatingUnstartedDecember(legacy)
        #expect(updated.draft.goals.map(\.target) == [26, 50, 20, 25, 5, 2, 2, 4, 5])
        var approved = updated
        approved.approved = true
        approved.draft.goals[1].target = 10
        #expect(ChallengeMigration.updatingUnstartedDecember(approved).draft.goals[1].target == 10)
    }

    @Test func localGitOutputDoesNotInventUnpushedCommits() {
        let log = LocalGitParser.logLine("2026-11-30T18:00:00Z\u{1f}Record the session")
        #expect(log.subject == "Record the session")
        #expect(log.date != nil)
        #expect(LocalGitParser.unpushedCount("3") == 3)
        #expect(LocalGitParser.unpushedCount("") == nil)
        #expect(LocalGitParser.branch("HEAD") == "Detached HEAD")
    }

    @Test func historyFilterKeepsProjectAndTrackSeparate() {
        let project = UUID()
        let entries = [
            HistoryEntry(id: "1", occurredAt: Date(), day: DateKey(raw: "2026-12-02")!, kind: .projectWork, title: "App", detail: "Note", projectID: project),
            HistoryEntry(id: "2", occurredAt: Date(), day: DateKey(raw: "2026-12-02")!, kind: .study, title: "Python", detail: "Notes", trackName: "Python Engineering")
        ]
        let filtered = HistoryBuilder.filtered(entries, query: HistoryQuery(projectID: project))
        #expect(filtered.map(\.id) == ["1"])
    }

    @Test func challengeUsesEachSourceOnceAndKeepsUnverifiedCommitsOut() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var plan = ChallengePlan.december2026()
        plan.draft.goals[1].progress = 9
        let pythonDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 15)))
        let lastDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 15)))
        let before = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 15)))
        let sessionID = UUID()
        let python = finishedSession(id: sessionID, name: "Python Engineering", minutes: 30, ended: pythonDay)
        let duplicate = python
        let machineLearning = finishedSession(name: "Machine Learning", minutes: 60, ended: pythonDay)
        let closing = finishedSession(name: "Python Engineering", minutes: 30, ended: lastDay)
        let tooEarly = finishedSession(name: "Python Engineering", minutes: 90, ended: before)
        let milestoneID = UUID()
        let project = EngineeringProject(name: "App", start: DateKey(raw: "2026-12-01")!, milestones: [
            ProjectMilestone(id: milestoneID, title: "Ship", isComplete: true, completedOn: DateKey(raw: "2026-12-02")),
            ProjectMilestone(id: milestoneID, title: "Ship again", isComplete: true, completedOn: DateKey(raw: "2026-12-02")),
            ProjectMilestone(title: "Undated", isComplete: true),
            ProjectMilestone(title: "Earlier", isComplete: true, completedOn: DateKey(raw: "2026-11-30"))
        ])
        let evidence = ChallengeEvidence(
            sessions: [python, duplicate, machineLearning, closing, tooEarly],
            projects: [project],
            calendar: calendar
        )
        let goals = ChallengeScoring.displayedGoals(plan, evidence: evidence)
        #expect(goals.first { $0.id == "python-sessions" }?.progress == 2)
        #expect(goals.first { $0.id == "coding-hours" }?.progress == 1)
        #expect(goals.first { $0.id == "ml-hours" }?.progress == 1)
        #expect(goals.first { $0.id == "milestones" }?.progress == 1)
        #expect(goals.first { $0.id == "commits" }?.progress == 9)
        let counted = ChallengeScoring.countedGoals(plan, evidence: evidence)
        #expect(counted.contains { $0.id == "commits" } == false)
        let verified = ChallengeEvidence(verifiedCommits: 4, verifiedThrough: DateKey(raw: "2026-12-02"), calendar: calendar)
        let commitGoal = ChallengeScoring.displayedGoals(plan, evidence: verified).first { $0.id == "commits" }
        #expect(commitGoal?.progress == 4)
        #expect(ChallengeScoring.countsTowardTotal(commitGoal!, evidence: verified))
    }

    @Test func weekMonthAndFinishedGoalsUseTheirOwnDates() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 1
        let week = [
            DateKey(raw: "2026-11-29")!: 1,
            DateKey(raw: "2026-12-05")!: 2,
            DateKey(raw: "2026-12-06")!: 4
        ]
        #expect(ContributionMath.activeDays(inWeekOf: DateKey(raw: "2026-12-02")!, days: week, calendar: calendar) == 2)
        let ended = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12)))
        let session = finishedSession(name: "Python Engineering", minutes: 25, ended: ended)
        let goal = EngineeringGoal(
            name: "December sessions",
            metric: .learningSessions,
            target: 2,
            manualProgress: 5,
            start: DateKey(raw: "2026-12-01")!,
            end: DateKey(raw: "2026-12-31"),
            tracking: .automatic
        )
        let readout = GoalEvaluation.readout(goal, evidence: GoalEvidence(
            today: DateKey(raw: "2027-01-05")!,
            calendar: calendar,
            verifiedCommits: nil,
            contributionDays: [:],
            cachedYears: [],
            annualCommitContributions: nil,
            annualYear: nil,
            sessions: [session, session],
            projects: []
        ))
        guard case .tracked(let current, _, _) = readout else {
            Issue.record("A finished automatic goal dropped its sessions")
            return
        }
        #expect(current == 1)
    }

    private func finishedSession(id: UUID = UUID(), name: String, minutes: Int, ended: Date) -> StudySession {
        StudySession(
            id: id,
            trackName: name,
            state: .completed,
            accumulated: TimeInterval(minutes * 60),
            runningSince: nil,
            startedAt: ended,
            endedAt: ended,
            learned: "",
            challenges: ""
        )
    }

    @Test func weeklyCommitsUseTheCachedWeekAndAnnualDaysCountOnce() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 1
        let goal = EngineeringGoal(
            name: "This week",
            metric: .weeklyCommits,
            target: 5,
            start: DateKey(raw: "2026-01-01")!,
            tracking: .automatic
        )
        let missing = GoalEvaluation.readout(goal, evidence: GoalEvidence(
            today: DateKey(raw: "2026-12-02")!,
            calendar: calendar,
            verifiedCommits: 3,
            contributionDays: [:],
            cachedYears: [2026],
            annualCommitContributions: 10,
            annualYear: 2026,
            sessions: [],
            projects: []
        ))
        guard case .unavailable = missing else {
            Issue.record("A missing weekly commit cache became a number")
            return
        }
        let cached = GoalEvaluation.readout(goal, evidence: GoalEvidence(
            today: DateKey(raw: "2026-12-02")!,
            calendar: calendar,
            verifiedCommits: nil,
            contributionDays: [:],
            cachedYears: [2026],
            annualCommitContributions: nil,
            annualYear: nil,
            sessions: [],
            projects: [],
            verifiedWeekCommits: 4,
            weekFrom: DateKey(raw: "2026-11-29"),
            weekThrough: DateKey(raw: "2026-12-02")
        ))
        guard case .tracked(let current, _, _) = cached else {
            Issue.record("Cached weekly commits were ignored")
            return
        }
        #expect(current == 4)
        var plan = ChallengePlan.year2027()
        plan.draft.starts = DateKey(raw: "2026-12-01")!
        plan.draft.ends = DateKey(raw: "2026-12-31")!
        let day = DateKey(raw: "2026-12-02")!
        let session = finishedSession(name: "Python Engineering", minutes: 20, ended: day.date(in: calendar) ?? Date())
        let evidence = ChallengeEvidence(
            sessions: [session],
            projects: [EngineeringProject(name: "App", start: day, activity: [ProjectActivityLog(date: day, note: "Ship")])],
            contributionDays: [day: 2, DateKey(raw: "2026-12-03")!: 1],
            today: DateKey(raw: "2026-12-04")!,
            calendar: calendar
        )
        #expect(ChallengeScoring.displayedGoals(plan, evidence: evidence).first { $0.id == "active-days" }?.progress == 2)
    }

    @Test func oldExerciseWithoutACompletionDayStillDecodes() throws {
        let json = #"{"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","title":"Syntax","isComplete":true}"#
        let exercise = try JSONDecoder().decode(LearningExercise.self, from: Data(json.utf8))
        #expect(exercise.isComplete)
        #expect(exercise.completedOn == nil)
    }

    @Test func oldLearningTopicWithoutSubtopicsStillDecodes() throws {
        let json = #"{"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","name":"Syntax","exercises":[]}"#
        let topic = try JSONDecoder().decode(LearningTopic.self, from: Data(json.utf8))
        #expect(topic.name == "Syntax")
        #expect(topic.subtopics.isEmpty)
    }
}
