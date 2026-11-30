import Foundation
import Testing
@testable import DevMomentumCore

struct ProjectLearningTests {
    @Test func oldProjectJSONKeepsItsProgress() throws {
        let json = """
        {"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","name":"Atlas","summary":"","category":"personal","repositories":["octo/atlas"],"start":{"raw":"2026-01-01"},"priority":"medium","weeklyActivityTarget":3,"status":"planning","milestones":[],"explicitProgress":0.25,"reminder":{"enabled":true,"inactiveAfterDays":3,"deadlineLeadDays":7,"hour":18,"minute":0},"activity":[]}
        """
        let project = try JSONDecoder().decode(EngineeringProject.self, from: Data(json.utf8))
        #expect(project.name == "Atlas")
        #expect(project.explicitProgress == 0.25)
        #expect(project.technologies.isEmpty)
        #expect(project.origin == .created)
        #expect(project.localDirectory.isEmpty)
        #expect(ProjectMath.fraction(project) == 0.25)
    }

    @Test func oldTrackJSONKeepsItsTopics() throws {
        let json = """
        {"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","name":"Python Engineering","summary":"","start":{"raw":"2026-01-01"},"weeklySessionTarget":3,"weeklyHourTarget":3,"repositories":[],"topics":[{"id":"BBBBBBBB-BBBB-CCCC-DDDD-EEEEEEEEEEEE","name":"Syntax","exercises":[]}],"milestones":[],"notes":"","reminder":{"enabled":true,"hour":18,"minute":0}}
        """
        let track = try JSONDecoder().decode(LearningTrack.self, from: Data(json.utf8))
        #expect(track.topics.count == 1)
        #expect(track.baselineHours == 0)
        #expect(track.origin == .created)
        #expect(track.topics[0].standing == .upcoming)
    }

    @Test func baselineWorkStaysOutOfTheChallengeAndTheWeeklyCount() {
        let day = DateKey(raw: "2026-12-15")!
        let project = EngineeringProject(
            name: "Sample",
            start: DateKey(raw: "2026-01-01")!,
            milestones: [
                ProjectMilestone(title: "Already done", isComplete: true, completedOn: day, isBaseline: true),
                ProjectMilestone(title: "Done this month", isComplete: true, completedOn: day)
            ],
            activity: [
                ProjectActivityLog(date: day, note: "old", isBaseline: true),
                ProjectActivityLog(date: day, note: "today")
            ]
        )
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        #expect(ProjectMath.weeklyCount(project, today: day, calendar: calendar) == 1)
        #expect(ProjectMath.fraction(project) == 1)
        let draft = ChallengeDraft(
            name: "Check",
            starts: DateKey(raw: "2026-12-01")!,
            ends: DateKey(raw: "2026-12-31")!,
            goals: [ChallengeGoal(id: "milestones", name: "Milestones", target: 2, progress: 0, unit: "milestones")],
            isActive: true
        )
        let shown = ChallengeScoring.displayedGoals(
            ChallengePlan(draft: draft, approved: true),
            evidence: ChallengeEvidence(projects: [project], today: day, calendar: calendar)
        )
        #expect(shown.first?.progress == 1)
    }

    @Test func baselineExercisesAndHoursDoNotBecomeRecordedLearning() {
        let day = DateKey(raw: "2026-12-02")!
        let topic = LearningTopic(name: "Functions", exercises: [
            LearningExercise(title: "Earlier", isComplete: true, isBaseline: true),
            LearningExercise(title: "Now", isComplete: true, completedOn: day)
        ], standing: .completed, isBaseline: true)
        let track = LearningTrack(name: "Python", start: day, topics: [topic], baselineHours: 12)
        #expect(LearningMath.goalExercises(track).count == 1)
        #expect(LearningMath.curriculumFraction(track) == 1)
        let session = StudySession(
            id: UUID(),
            trackName: "Python",
            state: .completed,
            accumulated: 3600,
            runningSince: nil,
            startedAt: Date(timeIntervalSince1970: 0),
            endedAt: Date(timeIntervalSince1970: 3600),
            learned: "loops",
            challenges: ""
        )
        #expect(LearningMath.hours([session]) == 1)
        let goal = EngineeringGoal(name: "Exercises", metric: .completedExercises, target: 2, start: day, tracking: .automatic)
        let readout = GoalEvaluation.readout(goal, evidence: GoalEvidence(
            today: day,
            calendar: .current,
            verifiedCommits: nil,
            contributionDays: [:],
            cachedYears: [],
            annualCommitContributions: nil,
            annualYear: nil,
            sessions: [],
            projects: [],
            tracks: [track]
        ))
        guard case .tracked(let current, _, _) = readout else {
            Issue.record("Exercise goal was not tracked")
            return
        }
        #expect(current == 1)
    }

    @Test func studyTimeDoesNotCompleteATopic() {
        var track = LearningTrack(name: "Python", start: DateKey(raw: "2026-12-01")!, topics: [
            LearningTopic(name: "Loops")
        ])
        #expect(LearningMath.curriculumFraction(track) == 0)
        track.topics[0].standing = .completed
        #expect(LearningMath.curriculumFraction(track) == 1)
        #expect(LearningMath.afterCommit(track) == track)
    }

    @Test func markdownAndJSONCurriculaStayEditable() {
        let markdown = """
        # Foundations
        - Variables
          - Names
        - Functions
        """
        let parsed = CurriculumImport.parse(markdown)
        #expect(parsed.modules.map(\.name) == ["Foundations"])
        #expect(parsed.modules[0].topics.map(\.name) == ["Variables", "Functions"])
        #expect(parsed.modules[0].topics[0].subtopics == ["Names"])
        let topics = CurriculumImport.topics(from: parsed, baseline: true)
        #expect(topics.allSatisfy { $0.standing == .completed && $0.isBaseline })

        let json = """
        {"modules":[{"name":"Data","topics":["JSON","Files"]}]}
        """
        let fromJSON = CurriculumImport.parse(json)
        #expect(fromJSON.topicCount == 2)
        #expect(fromJSON.warnings.isEmpty)

        let broken = CurriculumImport.parse("{")
        #expect(broken.topicCount == 0)
        #expect(!broken.warnings.isEmpty)
    }

    @Test func duplicateRepositoriesAndSessionsAreRefused() {
        let existing = EngineeringProject(name: "Atlas", repositories: ["octo/atlas"], start: DateKey(raw: "2026-01-01")!)
        #expect(RepositoryName.owner(of: "https://github.com/octo/atlas", in: [existing]) == "Atlas")
        #expect(RepositoryName.adding("octo/atlas", to: existing.repositories).count == 1)
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let session = StudySession(
            id: UUID(),
            trackName: "Python",
            state: .completed,
            accumulated: 1500,
            runningSince: nil,
            startedAt: day,
            endedAt: day,
            learned: "loops",
            challenges: "",
            topicName: "Loops"
        )
        #expect(SessionLedger.isDuplicate(session, among: [session], calendar: .current) == false)
        var copy = session
        copy.id = UUID()
        #expect(SessionLedger.isDuplicate(copy, among: [session], calendar: .current))
    }

    @Test func templatesStayUnfinishedAndHaveARealCurriculum() {
        let catalog = LearningTemplates.catalog(starting: DateKey(raw: "2026-12-01")!)
        #expect(catalog.map(\.name).contains("Python Engineering"))
        #expect(catalog.map(\.name).contains("DevOps"))
        let python = catalog[0]
        #expect(python.topics.count > 3)
        #expect(python.topics.allSatisfy { $0.standing == .upcoming && !$0.isBaseline })
        #expect(LearningMath.exerciseFraction(python) == 0)
        #expect(Set(python.topics.map(\.moduleName)).count > 1)
    }

    @Test func repositoryPagesFollowTheNextLink() {
        #expect(GitHubParser.nextPage(in: "<https://api.github.com/user/repos?page=2>; rel=\"next\"") == 2)
        #expect(GitHubParser.nextPage(in: "<https://api.github.com/user/repos?page=1>; rel=\"prev\"") == nil)
        let body = #"[{"id":7,"full_name":"octo/atlas","description":"App","language":"Swift","private":false,"html_url":"https://github.com/octo/atlas","created_at":"2024-01-02T00:00:00Z","updated_at":"2026-11-01T00:00:00Z","pushed_at":"2026-11-01T00:00:00Z"}]"#
        let repos = try! GitHubParser.parseRepositories(Data(body.utf8))
        #expect(repos.first?.fullName == "octo/atlas")
        #expect(repos.first?.created == "2024-01-02")
        #expect(repos.first?.isPrivate == false)
    }

    @Test func timerTransitionsDoNotCompleteOnPause() {
        let started = StudySession.start(at: Date(timeIntervalSince1970: 100), trackName: "Python")
        let paused = started.pausing(at: Date(timeIntervalSince1970: 160))
        #expect(paused.state == .paused)
        #expect(paused.endedAt == nil)
        let resumed = paused.resuming(at: Date(timeIntervalSince1970: 200))
        #expect(resumed.state == .running)
        let done = resumed.completing(at: Date(timeIntervalSince1970: 260), learned: "notes", challenges: "")
        #expect(done.state == .completed)
        #expect(done.elapsed(at: Date(timeIntervalSince1970: 260)) == 120)
    }
}
