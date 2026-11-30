import Foundation
import Testing
@testable import DevMomentumCore

struct DateAndGoalTests {
    @Test func gitHubDayDoesNotShiftAcrossTimeZones() {
        let key = DateKey(githubDay: "2026-12-01")
        #expect(key?.raw == "2026-12-01")
        let instant = ISO8601DateFormatter().date(from: "2026-12-01T00:30:00Z")!
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        var pago = Calendar(identifier: .gregorian)
        pago.timeZone = TimeZone(identifier: "Pacific/Pago_Pago")!
        #expect(DateKey(date: instant, calendar: utc).raw == "2026-12-01")
        #expect(DateKey(date: instant, calendar: pago).raw == "2026-11-30")
    }

    @Test func goalProgressAvoidsDivideByZeroAndCapsRemaining() {
        let empty = GoalMath.snapshot(current: 4, target: 0)
        #expect(empty.fraction == 0)
        #expect(empty.isComplete == false)
        let partial = GoalMath.snapshot(current: 3, target: 5)
        #expect(partial.remaining == 2)
        #expect(partial.fraction == 0.6)
        let done = GoalMath.snapshot(current: 8, target: 5)
        #expect(done.isComplete)
        #expect(done.remaining == 0)
        #expect(done.fraction == 1.6)
    }

    @Test func deadlineIsSevenDaysAway() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = DateKey(raw: "2026-11-30")!
        let deadline = DateKey(raw: "2026-12-07")!
        #expect(DeadlineCalculator.status(deadline: deadline, today: today, calendar: calendar) == .upcoming(days: 7))
        #expect(DeadlineCalculator.status(deadline: today, today: today, calendar: calendar) == .dueToday)
        #expect(DeadlineCalculator.status(deadline: DateKey(raw: "2026-11-28")!, today: today, calendar: calendar) == .overdue(days: 2))
    }

    @Test func todayCacheFromAnotherDayIsNotZero() {
        let today = DateKey(raw: "2026-11-30")!
        let result = TodayBoard.verify(
            recordDay: DateKey(raw: "2026-11-29"),
            commits: 0,
            contributions: 0,
            issues: 0,
            pullRequests: 0,
            reviews: 0,
            localToday: today
        )
        guard case .unavailable = result else {
            Issue.record("A stale zero was treated as today's activity")
            return
        }
    }

    @Test func menuBarDoesNotShowUnverifiedProgressAsZero() {
        #expect(MenuBarText.label(mode: .progress, verifiedCommits: nil, target: 5) == "DevMomentum · –")
        #expect(MenuBarText.label(mode: .progress, verifiedCommits: 3, target: 5) == "DevMomentum · 3/5")
        #expect(MenuBarText.label(mode: .icon, verifiedCommits: 0, target: 5) == "")
    }
}

struct StreakTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test func restDaysDoNotBreakOrExtendTheCurrentStreak() {
        let days: [DateKey: Int] = [
            DateKey(raw: "2026-11-26")!: 2,
            DateKey(raw: "2026-11-27")!: 1,
            DateKey(raw: "2026-11-28")!: 0,
            DateKey(raw: "2026-11-29")!: 0,
            DateKey(raw: "2026-11-30")!: 0
        ]
        let rest = RestPolicy(
            restWeekdays: [],
            oneOffRestDays: [DateKey(raw: "2026-11-28")!, DateKey(raw: "2026-11-29")!]
        )
        let result = StreakCalculator.calculate(
            days: days,
            today: DateKey(raw: "2026-11-30")!,
            rest: rest,
            calendar: calendar
        )
        #expect(result.current == 2)
    }

    @Test func explicitZeroBeforeTodayBreaksTheStreak() {
        let days: [DateKey: Int] = [
            DateKey(raw: "2026-11-26")!: 4,
            DateKey(raw: "2026-11-27")!: 0,
            DateKey(raw: "2026-11-30")!: 0
        ]
        let rest = RestPolicy(
            restWeekdays: [],
            oneOffRestDays: [DateKey(raw: "2026-11-28")!, DateKey(raw: "2026-11-29")!]
        )
        let result = StreakCalculator.calculate(days: days, today: DateKey(raw: "2026-11-30")!, rest: rest, calendar: calendar)
        #expect(result.current == 0)
        #expect(result.longest == 1)
    }

    @Test func missingDayIsNotTreatedAsZeroInsideTheCurrentWalk() {
        let days: [DateKey: Int] = [
            DateKey(raw: "2026-11-27")!: 2
        ]
        let result = StreakCalculator.calculate(
            days: days,
            today: DateKey(raw: "2026-11-30")!,
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: [DateKey(raw: "2026-11-28")!, DateKey(raw: "2026-11-29")!]),
            calendar: calendar
        )
        #expect(result.current == 1)
    }
}

struct NotificationAndScheduleTests {
    @Test func inactivityRequiresAFreshVerifiedZero() throws {
        let context = try reminderContext(hour: 18, minute: 0)
        let decision = NotificationPolicy.dailyReminder(
            now: context.now,
            calendar: context.calendar,
            reminderHour: 18,
            reminderMinute: 0,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            today: context.today,
            verifiedCommits: 0,
            verifiedContributions: 0,
            lastSuccess: context.now.addingTimeInterval(-10 * 60),
            freshness: 3 * 60 * 60,
            notificationsEnabled: true,
            alreadySentInactivity: nil,
            alreadySentSyncUnavailable: nil
        )
        guard case .deliverInactivity(let message) = decision else {
            Issue.record("Expected an inactivity reminder")
            return
        }
        #expect(message.contains("No GitHub-counted commits"))
        #expect(!SecretRedaction.containsCredentialLikeText(message))
    }

    @Test func staleSyncDoesNotBecomeAZeroCommitClaim() throws {
        let context = try reminderContext(hour: 18, minute: 0)
        let decision = NotificationPolicy.dailyReminder(
            now: context.now,
            calendar: context.calendar,
            reminderHour: 18,
            reminderMinute: 0,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            today: context.today,
            verifiedCommits: 0,
            verifiedContributions: 0,
            lastSuccess: context.now.addingTimeInterval(-5 * 60 * 60),
            freshness: 3 * 60 * 60,
            notificationsEnabled: true,
            alreadySentInactivity: nil,
            alreadySentSyncUnavailable: nil
        )
        guard case .deliverSyncUnavailable(let message) = decision else {
            Issue.record("Expected a synchronization notice")
            return
        }
        #expect(message.contains("not a record of zero commits"))
    }

    @Test func duplicateReminderIsSuppressed() throws {
        let context = try reminderContext(hour: 18, minute: 5)
        let decision = NotificationPolicy.dailyReminder(
            now: context.now,
            calendar: context.calendar,
            reminderHour: 18,
            reminderMinute: 0,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            today: context.today,
            verifiedCommits: 0,
            verifiedContributions: 0,
            lastSuccess: context.now.addingTimeInterval(-60),
            freshness: 3 * 60 * 60,
            notificationsEnabled: true,
            alreadySentInactivity: context.today,
            alreadySentSyncUnavailable: nil
        )
        guard case .suppress = decision else {
            Issue.record("A second reminder was allowed")
            return
        }
    }

    @Test func activitySuppressesTheInactivityReminder() throws {
        let context = try reminderContext(hour: 18, minute: 0)
        let decision = NotificationPolicy.dailyReminder(
            now: context.now,
            calendar: context.calendar,
            reminderHour: 18,
            reminderMinute: 0,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            today: context.today,
            verifiedCommits: 0,
            verifiedContributions: 2,
            lastSuccess: context.now.addingTimeInterval(-60),
            freshness: 3 * 60 * 60,
            notificationsEnabled: true,
            alreadySentInactivity: nil,
            alreadySentSyncUnavailable: nil
        )
        guard case .deliverInactivity(let message) = decision else {
            Issue.record("A pull request or other contribution closed the commit target")
            return
        }
        #expect(message.contains("No GitHub-counted commits"))
        #expect(message.contains("do not close the commit target"))
    }

    @Test func quietHoursAndEarlyTimesSuppressReminders() throws {
        #expect(NotificationPolicy.isQuiet(hour: 22, minute: 0, startHour: 21, endHour: 8))
        #expect(NotificationPolicy.isQuiet(hour: 7, minute: 30, startHour: 21, endHour: 8))
        #expect(!NotificationPolicy.isQuiet(hour: 18, minute: 0, startHour: 21, endHour: 8))
        let early = try reminderContext(hour: 17, minute: 59)
        let decision = NotificationPolicy.dailyReminder(
            now: early.now,
            calendar: early.calendar,
            reminderHour: 18,
            reminderMinute: 0,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [early.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            today: early.today,
            verifiedCommits: 0,
            verifiedContributions: 0,
            lastSuccess: early.now,
            freshness: 60 * 60,
            notificationsEnabled: true,
            alreadySentInactivity: nil,
            alreadySentSyncUnavailable: nil
        )
        guard case .suppress = decision else {
            Issue.record("Reminder fired before its time")
            return
        }
    }

    @Test func syncScheduleWaitsForRateLimitAndBackoff() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let reset = now.addingTimeInterval(120)
        #expect(SyncSchedule.nextSync(now: now, lastSuccess: nil, lastAttempt: nil, consecutiveFailures: 0, interval: 1800, rateLimitReset: reset) == reset)
        #expect(!SyncSchedule.allowsRequest(now: now, rateLimitReset: reset))
        let failedAt = now.addingTimeInterval(-30)
        let retry = SyncSchedule.nextSync(now: now, lastSuccess: nil, lastAttempt: failedAt, consecutiveFailures: 1, interval: 1800, rateLimitReset: nil)
        #expect(retry == failedAt.addingTimeInterval(60))
        let success = now.addingTimeInterval(-600)
        let next = SyncSchedule.nextSync(now: now, lastSuccess: success, lastAttempt: success, consecutiveFailures: 0, interval: 1800, rateLimitReset: nil)
        #expect(next == success.addingTimeInterval(1800))
    }

    private func reminderContext(hour: Int, minute: Int) throws -> (now: Date, calendar: Calendar, today: DateKey, weekday: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: 2026, month: 11, day: 30, hour: hour, minute: minute)
        let now = try #require(calendar.date(from: components))
        return (now, calendar, DateKey(date: now, calendar: calendar), calendar.component(.weekday, from: now))
    }
}

struct ChallengeSessionTests {
    @Test func decemberTemplateIsEditableAndInactive() {
        var draft = ChallengeTemplates.december2026()
        #expect(draft.isActive == false)
        #expect(draft.name == "December 2026 — Engineering Focus")
        #expect(draft.goals.map(\.target) == [26, 50, 20, 25, 5, 2, 2, 4, 5])
        let calendar = Calendar(identifier: .gregorian)
        let before = ChallengeMath.progress(of: draft, on: DateKey(raw: "2026-12-01")!, calendar: calendar)
        #expect(before.fraction == 0)
        let python = draft.goals.firstIndex { $0.id == "python-sessions" }!
        draft.goals[python].progress = 5
        draft.goals[python].target = 10
        let after = ChallengeMath.progress(of: draft, on: DateKey(raw: "2026-12-10")!, calendar: calendar)
        #expect(after.goalFractions["python-sessions"] == 0.5)
        let year = ChallengeTemplates.year2027()
        #expect(year.isActive == false)
    }

    @Test func studySessionSurvivesARestart() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let running = StudySession.start(at: start, trackName: "Python Engineering")
        let encoded = try StudySessionCodec.encode(running)
        let restored = try StudySessionCodec.decode(encoded)
        #expect(restored.elapsed(at: start.addingTimeInterval(90)) == 90)
        let paused = restored.pausing(at: start.addingTimeInterval(90))
        let pausedData = try StudySessionCodec.encode(paused)
        let pausedAgain = try StudySessionCodec.decode(pausedData)
        #expect(pausedAgain.elapsed(at: start.addingTimeInterval(500)) == 90)
        let done = pausedAgain.completing(at: start.addingTimeInterval(500), learned: "Protocols", challenges: "Concurrency")
        #expect(done.state == .completed)
        #expect(done.elapsed(at: start.addingTimeInterval(900)) == 90)
    }

    @Test func decemberCanBeArmedBeforeItStartsAnd2027Cannot() {
        let today = DateKey(raw: "2026-11-30")!
        let december = ChallengePlan.december2026()
        #expect(ChallengeActivation.canApprove(december, today: today))
        let armed = ChallengeActivation.applyingApproval(december, today: today)
        #expect(armed?.approved == true)
        #expect(armed?.draft.isActive == false)
        let during = ChallengeActivation.refreshed(armed!, today: DateKey(raw: "2026-12-02")!)
        #expect(during.draft.isActive)
        var year = ChallengePlan.year2027()
        #expect(!ChallengeActivation.canApprove(year, today: today))
        #expect(ChallengeActivation.applyingApproval(year, today: today) == nil)
        year.draft.goals[0].target = 400
        let pace = ChallengeScoring.pace(goal: year.draft.goals[0], plan: year, today: today, calendar: Calendar(identifier: .gregorian))
        #expect(pace.expected == 0)
        #expect(pace.actual == 0)
    }

    @Test func checklistFeedsActiveDaysWithoutUsingCommits() {
        var plan = ChallengePlan.december2026()
        plan.checks = [ChallengeDayCheck(date: DateKey(raw: "2026-12-02")!, didEngineering: true)]
        let goals = ChallengeScoring.displayedGoals(plan)
        #expect(goals.first { $0.id == "active-days" }?.progress == 1)
        #expect(goals.first { $0.id == "python-sessions" }?.progress == 0)
    }
}

struct Phase2LogicTests {
    @Test func streakCrossesTheYearBoundaryWhenBothDaysExist() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let days: [DateKey: Int] = [
            DateKey(raw: "2025-12-31")!: 2,
            DateKey(raw: "2026-01-01")!: 1
        ]
        let result = StreakCalculator.calculate(
            days: days,
            today: DateKey(raw: "2026-01-02")!,
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            calendar: calendar
        )
        #expect(result.current == 2)
        #expect(result.missingEarlierDay == DateKey(raw: "2025-12-30"))
        #expect(result.longest == 2)
    }

    @Test func mergingASnapshotKeepsAnUnsentPreviousYear() throws {
        let older = ContributionDay(date: DateKey(raw: "2025-12-31")!, count: 4, level: .fourthQuartile, colorHex: "")
        let current = ContributionDay(date: DateKey(raw: "2026-01-02")!, count: 1, level: .firstQuartile, colorHex: "")
        let merged = ContributionCache.merging(existing: [older, current], snapshotYearDays: [
            ContributionDay(date: DateKey(raw: "2026-01-02")!, count: 3, level: .secondQuartile, colorHex: "")
        ], previousYearDays: nil)
        #expect(merged.first { $0.date.raw == "2025-12-31" }?.count == 4)
        #expect(merged.first { $0.date.raw == "2026-01-02" }?.count == 3)
    }

    @Test func heatmapDoesNotDrawAMissingDayAsZero() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 1
        let grid = HeatmapBuilder.grid(
            days: [ContributionDay(date: DateKey(raw: "2026-01-01")!, count: 2, level: .firstQuartile, colorHex: "")],
            year: 2026,
            through: DateKey(raw: "2026-01-03")!,
            calendar: calendar
        )
        #expect(grid.cells.first { $0.date.raw == "2026-01-01" }?.count == 2)
        #expect(grid.cells.first { $0.date.raw == "2026-01-02" }?.intensity == HeatmapIntensity.missing)
        #expect(grid.cells.first { $0.date.raw == "2026-01-03" }?.intensity == HeatmapIntensity.missing)
    }

    @Test func projectProgressUsesMilestonesOnly() {
        var project = EngineeringProject(name: "ResourceGuard", start: DateKey(raw: "2026-12-01")!, milestones: [
            ProjectMilestone(title: "One", isComplete: true),
            ProjectMilestone(title: "Two")
        ])
        project.explicitProgress = 1
        #expect(ProjectMath.fraction(project) == 0.5)
        #expect(RepositoryName.adding("octocat/DevMomentum", to: ["octocat/DevMomentum"]).count == 1)
    }

    @Test func aCommitDoesNotCompleteLearning() {
        let start = DateKey(raw: "2026-12-01")!
        let track = LearningTemplates.catalog(starting: start)[0]
        let after = LearningMath.afterCommit(track)
        #expect(after == track)
        #expect(LearningMath.exerciseFraction(after) == 0)
    }

    @Test func futureGoalStaysScheduledAndUnverifiedCommitsStayUnavailable() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let goal = EngineeringGoal(
            name: "January commits",
            metric: .dailyCommits,
            target: 1,
            start: DateKey(raw: "2027-01-01")!,
            tracking: .automatic
        )
        let early = GoalEvaluation.readout(goal, evidence: evidence(today: DateKey(raw: "2026-11-30")!, commits: nil, calendar: calendar))
        guard case .scheduled = early else {
            Issue.record("Future goal was treated as active")
            return
        }
        let today = EngineeringGoal(name: "Today", metric: .dailyCommits, target: 2, start: DateKey(raw: "2026-11-30")!, tracking: .automatic)
        let unread = GoalEvaluation.readout(today, evidence: evidence(today: DateKey(raw: "2026-11-30")!, commits: nil, calendar: calendar))
        guard case .unavailable = unread else {
            Issue.record("Missing commit data became a number")
            return
        }
        let partial = GoalEvaluation.readout(today, evidence: evidence(today: DateKey(raw: "2026-11-30")!, commits: 1, calendar: calendar))
        guard case .tracked(let current, _, let complete) = partial else {
            Issue.record("Verified commits were ignored")
            return
        }
        #expect(current == 1)
        #expect(!complete)
    }

    @Test func contributionDoesNotSuppressTheCommitReminderAndSnoozeBlocksIt() throws {
        let context = try reminderContext()
        let situation = ReminderSituation(
            now: context.now,
            calendar: context.calendar,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            reminderHour: 18,
            reminderMinute: 0,
            commitRemindersEnabled: true,
            commitTarget: 2,
            verifiedCommits: 0,
            verifiedContributions: 4,
            lastSuccess: context.now.addingTimeInterval(-60),
            freshness: 3 * 60 * 60
        )
        let notices = ReminderPlanner.dueNotices(situation)
        #expect(notices.contains { $0.kind == .commitTarget && $0.message.contains("do not close this commit target") })
        var snoozed = situation
        snoozed.ledger = [NoticeLedgerEntry(key: "commit.\(context.today.raw)", sent: true, snoozedUntil: context.now.addingTimeInterval(3600))]
        #expect(!ReminderPlanner.dueNotices(snoozed).contains { $0.kind == .commitTarget })
        var sent = situation
        sent.ledger = [NoticeLedgerEntry(key: "commit.\(context.today.raw)", sent: true)]
        #expect(!ReminderPlanner.dueNotices(sent).contains { $0.kind == .commitTarget })
    }

    @Test func projectInactivityUsesRecordedActivityAndIgnoresAFailedSync() throws {
        let context = try reminderContext()
        let project = EngineeringProject(
            name: "ResourceGuard",
            start: DateKey(raw: "2026-11-20")!,
            deadline: DateKey(raw: "2026-12-07")!,
            status: .inProgress,
            activity: [ProjectActivityLog(date: DateKey(raw: "2026-11-25")!, note: "Schema")]
        )
        let situation = ReminderSituation(
            now: context.now,
            calendar: context.calendar,
            quietStartHour: 21,
            quietEndHour: 8,
            workingWeekdays: [context.weekday],
            rest: RestPolicy(restWeekdays: [], oneOffRestDays: []),
            reminderHour: 18,
            reminderMinute: 0,
            commitRemindersEnabled: true,
            commitTarget: 1,
            verifiedCommits: nil,
            verifiedContributions: nil,
            lastSuccess: nil,
            freshness: 60,
            projects: [project]
        )
        let notices = ReminderPlanner.dueNotices(situation)
        #expect(notices.contains { $0.kind == .syncUnavailable })
        #expect(notices.contains { $0.kind == .projectInactive && $0.message.contains("ResourceGuard") })
        #expect(notices.contains { $0.kind == .deadline && $0.message.contains("7 days") })
        #expect(!notices.contains { $0.kind == .commitTarget })
    }

    private func evidence(today: DateKey, commits: Int?, calendar: Calendar) -> GoalEvidence {
        GoalEvidence(
            today: today,
            calendar: calendar,
            verifiedCommits: commits,
            contributionDays: [:],
            cachedYears: [],
            annualCommitContributions: nil,
            annualYear: nil,
            sessions: [],
            projects: []
        )
    }

    private func reminderContext() throws -> (now: Date, calendar: Calendar, today: DateKey, weekday: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: 2026, month: 11, day: 30, hour: 18, minute: 0)
        let now = try #require(calendar.date(from: components))
        return (now, calendar, DateKey(date: now, calendar: calendar), calendar.component(.weekday, from: now))
    }
}
