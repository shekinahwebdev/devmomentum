import Foundation
import Testing
import DevMomentumCore

@Test func dailyMomentumExcludesUnverifiedCommits() {
    let snapshot = DailyMomentum.snapshot(
        DailyMomentum.Inputs(
            dailyCommitTarget: 1,
            weeklyLearningSessionTarget: 0,
            verifiedCommits: nil,
            commitsUnavailable: true,
            sessionsCompletedToday: 0,
            focusSecondsToday: 0,
            todaysGoals: [],
            workingDaysPerWeek: 5
        )
    )
    #expect(snapshot.fraction == 0)
    #expect(snapshot.percentLabel == "–")
    #expect(snapshot.tooltip.contains("Unverified"))
}

@Test func dailyMomentumAveragesConfiguredTargets() {
    let snapshot = DailyMomentum.snapshot(
        DailyMomentum.Inputs(
            dailyCommitTarget: 2,
            weeklyLearningSessionTarget: 5,
            verifiedCommits: 1,
            commitsUnavailable: false,
            sessionsCompletedToday: 1,
            focusSecondsToday: 900,
            todaysGoals: [("Ship", false, false), ("Review", true, false)],
            workingDaysPerWeek: 5
        )
    )
    #expect(snapshot.fraction > 0.4)
    #expect(snapshot.fraction < 0.9)
}

@Test func githubConnectionShowsAuthRequiredWhenReauthNeeded() {
  let status = GitHubConnection.status(
        credentialResolved: true,
        credentialPresent: true,
        isSyncing: false,
        needsReauth: true,
        rateLimitReset: nil,
        lastError: GitHubError.unauthorized.safeSummary,
        lastSuccessAt: Date().addingTimeInterval(-3600)
    )
    #expect(status == .authenticationRequired)
}

@Test func studySessionPausesAtPlannedDuration() {
    let start = Date(timeIntervalSince1970: 10_000)
    var session = StudySession.start(at: start, trackName: "Independent study")
    session.plannedDuration = 60
    session.plannedEndAt = start.addingTimeInterval(60)
    #expect(!session.durationReached(at: start.addingTimeInterval(30)))
    #expect(session.durationReached(at: start.addingTimeInterval(60)))
}