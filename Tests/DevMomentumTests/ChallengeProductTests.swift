import Foundation
import SwiftData
import Testing
import DevMomentumCore
@testable import DevMomentum

@Suite struct ChallengeProductTests {
    @Test func templateLibraryDoesNotIncludeLegacyPersonalNames() {
        let names = Set(ChallengeTemplateLibrary.catalog().map(\.title))
        #expect(!names.contains("December 2026 — Engineering Focus"))
        #expect(!names.contains("2027 — The Year of Intentional Engineering"))
    }

    @Test func templateProducesRelativeDraft() throws {
        let start = try #require(DateKey(raw: "2026-06-01"))
        let template = try #require(ChallengeTemplateLibrary.catalog().first { $0.id == "30-day-coding" })
        let draft = try #require(template.makeDraft(start: start, calendar: .current))
        #expect(draft.starts == start)
        #expect(draft.ends.raw == "2026-06-30")
        #expect(draft.goals.contains { $0.id == "commits" })
    }

    @Test func legacyChallengeRoundTripPreservesFields() throws {
        let legacy = ChallengePlan.december2026()
        let data = try JSONEncoder().encode(legacy)
        let decoded = try JSONDecoder().decode(ChallengePlan.self, from: data)
        #expect(decoded.id == legacy.id)
        #expect(decoded.draft.name == legacy.draft.name)
        #expect(decoded.draft.goals.count == legacy.draft.goals.count)
        #expect(decoded.approved == legacy.approved)
    }

    @Test func lifecycleGroupsWithoutPolicyHack() throws {
        let today = try #require(DateKey(raw: "2026-06-15"))
        var activePlan = ChallengePlan(
            draft: ChallengeDraft(
                name: "Sprint",
                starts: today,
                ends: try #require(today.addingDays(5, calendar: .current)),
                goals: [],
                isActive: true,
                activation: .armBeforeStart
            ),
            approved: true
        )
        #expect(ChallengeLifecycle.phase(of: activePlan, today: today) == .active)
        activePlan.approved = false
        #expect(ChallengeLifecycle.recordStatus(of: activePlan, today: today) == .draft)
    }

    @Test func lifecycleBucketsArchiveAndComplete() throws {
        let today = try #require(DateKey(raw: "2026-06-15"))
        var plan = ChallengePlan(
            draft: ChallengeDraft(
                name: "Growth",
                starts: today,
                ends: try #require(today.addingDays(10, calendar: .current)),
                goals: [],
                isActive: true,
                activation: .armBeforeStart
            ),
            approved: true
        )
        plan.userCompletedAt = today
        #expect(ChallengeStatus.recordStatus(of: plan, today: today) == .completed)
        plan.userCompletedAt = nil
        plan.archived = true
        #expect(ChallengeStatus.recordStatus(of: plan, today: today) == .archived)
    }

    @Test func generalizedGoalRoundTrip() throws {
        let goal = ChallengeGoal(
            id: "learning-1",
            name: "Sessions",
            target: 10,
            progress: 2,
            unit: "sessions",
            kind: .learningSessions
        )
        let data = try JSONEncoder().encode(goal)
        let decoded = try JSONDecoder().decode(ChallengeGoal.self, from: data)
        #expect(decoded.kind == .learningSessions)
        #expect(ChallengeScoring.isAutomatic(decoded))
    }

    @Test func focusHoursUsePlannedDurationOnly() throws {
        let start = try #require(DateKey(raw: "2026-06-01"))
        let end = try #require(DateKey(raw: "2026-06-30"))
        let goal = ChallengeGoal(id: "focus", name: "Focus", target: 10, progress: 0, unit: "hours", kind: .focusHours)
        let plan = ChallengePlan(
            draft: ChallengeDraft(name: "Focus", starts: start, ends: end, goals: [goal], isActive: true),
            approved: true
        )
        let sessionKey = try #require(DateKey(raw: "2026-06-10"))
        let sessionDay = try #require(sessionKey.date(in: .current))
        let focusEnd = sessionDay.addingTimeInterval(3600)
        let openEnd = sessionDay.addingTimeInterval(7200)
        var focusSession = StudySession.start(at: sessionDay, trackName: "Rust")
        focusSession.state = .completed
        focusSession.runningSince = nil
        focusSession.accumulated = 3600
        focusSession.plannedDuration = 3600
        focusSession.endedAt = focusEnd
        var openSession = StudySession.start(at: sessionDay, trackName: "Rust")
        openSession.state = .completed
        openSession.runningSince = nil
        openSession.accumulated = 7200
        openSession.endedAt = openEnd
        let evidence = ChallengeEvidence(
            sessions: [focusSession, openSession],
            today: DateKey(raw: "2026-06-10")!
        )
        let shown = ChallengeScoring.displayedGoals(plan, evidence: evidence).first { $0.kind == .focusHours }
        #expect(shown?.progress == 1.0)
    }

    @Test func archivedChecklistItemKeepsHistory() throws {
        var item = ChallengeChecklistItem(id: "read", title: "Read docs", sortOrder: 0)
        let archived = ChallengeChecklistEditing.archiveItem(id: item.id, in: [item])
        #expect(archived[0].archived)
        item.archived = true
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(ChallengeChecklistItem.self, from: data)
        #expect(decoded.archived)
    }

    @Test @MainActor func freshStoreLoadsEmptyChallenges() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("DevMomentum.store")
        let schema = Schema([
            PreferenceRecord.self,
            SyncRecord.self,
            ContributionDayRecord.self,
            ActivityRecord.self,
            StudySessionRecord.self,
            DocumentRecord.self
        ])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        let store = LocalStore(context: container.mainContext)
        let loaded = try store.load()
        #expect(loaded.challenges.isEmpty)
        #expect(loaded.tracks.isEmpty)
        #expect(loaded.projects.isEmpty)
    }

    @Test func checklistHistorySurvivesItemRemoval() throws {
        let today = try #require(DateKey(raw: "2026-06-01"))
        var plan = ChallengePlan(
            draft: ChallengeDraft(
                name: "Checklist",
                starts: today,
                ends: try #require(today.addingDays(5, calendar: .current)),
                goals: [],
                checklistItems: [ChallengeChecklistItem(id: "a", title: "Read", sortOrder: 0)],
                isActive: true
            ),
            approved: true
        )
        plan.checks = [ChallengeDayCheck(date: today, itemCompletions: ["a": true, "removed": true])]
        plan.draft.checklistItems = []
        #expect(plan.checks[0].itemCompletions["removed"] == true)
    }

    @Test func activationRespectsDates() throws {
        let start = try #require(DateKey(raw: "2026-07-01"))
        let end = try #require(DateKey(raw: "2026-07-10"))
        let before = try #require(DateKey(raw: "2026-06-28"))
        let inside = try #require(DateKey(raw: "2026-07-05"))
        var plan = ChallengePlan(
            draft: ChallengeDraft(name: "Test", starts: start, ends: end, goals: [], isActive: false, activation: .onlyOnOrAfterStart),
            approved: true
        )
        #expect(ChallengeActivation.canApprove(plan, today: before) == false)
        #expect(ChallengeActivation.running(plan, today: inside))
    }
}