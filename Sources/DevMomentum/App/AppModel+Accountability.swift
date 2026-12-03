import Foundation
import AppKit
import UserNotifications
import DevMomentumCore

extension AppModel {
    /// Refreshes active flags from dates. Does not create default challenges.
    func refreshChallengeStates() {
        let refreshed = challenges.map { ChallengeActivation.refreshed($0, today: localToday) }
        guard refreshed != challenges else { return }
        challenges = refreshed
        try? store?.save(challenges: challenges)
    }

    func addChallenge(_ plan: ChallengePlan) {
        challenges.append(plan)
        saveChallenges()
    }

    func createChallenge(from draft: ChallengeDraft) {
        let plan = ChallengePlan.make(from: draft)
        addChallenge(plan)
    }

    func saveProjects() {
        try? store?.save(projects: projects)
    }

    func saveTracks() {
        try? store?.save(tracks: tracks)
    }

    func saveGoals() {
        try? store?.save(goals: goals)
    }

    func saveChallenges() {
        challenges = challenges.map { ChallengeActivation.refreshed($0, today: localToday) }
        try? store?.save(challenges: challenges)
    }

    func upsert(project: EngineeringProject) {
        var copy = project
        copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !copy.name.isEmpty else { return }
        copy.weeklyActivityTarget = min(max(copy.weeklyActivityTarget, 0), 70)
        copy.reminder.inactiveAfterDays = min(max(copy.reminder.inactiveAfterDays, 1), 60)
        copy.reminder.deadlineLeadDays = min(max(copy.reminder.deadlineLeadDays, 0), 90)
        if let index = projects.firstIndex(where: { $0.id == copy.id }) {
            projects[index] = copy
        } else {
            projects.append(copy)
        }
        saveProjects()
    }

    func recordActivity(projectID: UUID, note: String, kind: ProjectWorkKind = .development, on day: DateKey? = nil, baseline: Bool = false) {
        guard let index = projects.firstIndex(where: { $0.id == projectID }) else { return }
        let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty || !baseline else { return }
        projects[index].activity.append(ProjectActivityLog(date: day ?? localToday, note: cleaned, kind: kind, isBaseline: baseline))
        saveProjects()
    }

    func archiveProject(_ id: UUID) {
        guard var project = projects.first(where: { $0.id == id }) else { return }
        project.status = .archived
        upsert(project: project)
    }

    func deleteTrack(_ id: UUID) {
        deleteTrack(id, mode: .deleteKeepSessions)
    }

    func loadRepositoryCatalog(reset: Bool) {
        guard tokenConnected, !sync.needsReauth, !repositoryLoading else {
            if sync.needsReauth {
                repositoryNote = "GitHub rejected the stored credential. Reconnect in Settings before importing repositories."
            } else if !tokenConnected {
                repositoryNote = "Connect GitHub before importing repositories. This screen does not start a new sign-in."
            }
            return
        }
        let page = reset ? 1 : (repositoryNextPage ?? 1)
        if !reset, repositoryNextPage == nil { return }
        repositoryLoading = true
        if reset {
            repositoryCatalog = []
            repositoryNote = ""
        }
        Task {
            let token = (try? credentials.loadToken()) ?? ""
            do {
                let result = try await client.listRepositories(token: token, page: page)
                repositoryCatalog.append(contentsOf: result.repositories.filter { repo in
                    !repositoryCatalog.contains { $0.id == repo.id }
                })
                repositoryNextPage = result.nextPage
                repositoryRemaining = result.remaining
                let privateCount = repositoryCatalog.filter(\.isPrivate).count
                if repositoryCatalog.isEmpty {
                    repositoryNote = "GitHub returned no repositories for this credential."
                } else if privateCount == 0 {
                    repositoryNote = "No private repositories were returned. DevMomentum did not request a broader scope. Private repositories appear only when this credential can already read them."
                } else {
                    repositoryNote = "\(privateCount) private \(privateCount == 1 ? "repository is" : "repositories are") included because this credential can already read them."
                }
                if let remaining = result.remaining, remaining < 20 {
                    repositoryNote += " GitHub reports \(remaining) requests remaining."
                }
            } catch let error as GitHubError {
                repositoryNote = error.safeSummary
            } catch {
                repositoryNote = GitHubError.network.safeSummary
            }
            repositoryLoading = false
        }
    }

    func upsert(track: LearningTrack) {
        var copy = track
        copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !copy.name.isEmpty else { return }
        copy.weeklySessionTarget = min(max(copy.weeklySessionTarget, 0), 70)
        copy.weeklyHourTarget = min(max(copy.weeklyHourTarget, 0), 80)
        if let index = tracks.firstIndex(where: { $0.id == copy.id }) {
            let previous = tracks[index].name
            tracks[index] = copy
            if previous != copy.name {
                for sessionIndex in sessions.indices where sessions[sessionIndex].trackName == previous {
                    sessions[sessionIndex].trackName = copy.name
                    try? store?.save(session: sessions[sessionIndex])
                }
            }
        } else {
            tracks.append(copy)
        }
        saveTracks()
    }

    func addLearningTemplate(_ name: String) {
        guard !tracks.contains(where: { $0.name == name }) else { return }
        guard let template = LearningTemplates.catalog(starting: localToday).first(where: { $0.name == name }) else { return }
        tracks.append(template)
        saveTracks()
    }

    func upsert(goal: EngineeringGoal) {
        var copy = goal
        copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !copy.name.isEmpty else { return }
        copy.target = min(max(copy.target, 0), 100_000)
        copy.manualProgress = max(0, copy.manualProgress)
        if copy.tracking == .automatic && !copy.metric.supportsAutomaticGitHub && copy.metric != .learningSessions && copy.metric != .learningHours && copy.metric != .projectMilestones {
            copy.tracking = .manual
        }
        if let index = goals.firstIndex(where: { $0.id == copy.id }) {
            goals[index] = copy
        } else {
            goals.append(copy)
        }
        saveGoals()
    }

    func goalReadout(_ goal: EngineeringGoal) -> GoalReadout {
        let commits: Int?
        if case .verified(let value, _, _, _, _) = todayVerification {
            commits = value
        } else {
            commits = nil
        }
        let years = Set(days.compactMap(\.date.year))
        return GoalEvaluation.readout(goal, evidence: GoalEvidence(
            today: localToday,
            calendar: .current,
            verifiedCommits: commits,
            contributionDays: dayCounts,
            cachedYears: years,
            annualCommitContributions: sync.year?.commitContributions,
            annualYear: sync.year == nil ? nil : Calendar.current.component(.year, from: Date()),
            sessions: sessions,
            projects: projects,
            tracks: tracks,
            verifiedWeekCommits: commitRanges.first { $0.key == "week" }?.commits,
            weekFrom: commitRanges.first { $0.key == "week" }?.from,
            weekThrough: commitRanges.first { $0.key == "week" }?.through
        ))
    }

    func approveChallenge(_ id: UUID) {
        guard let index = challenges.firstIndex(where: { $0.id == id }) else { return }
        guard let approved = ChallengeActivation.applyingApproval(challenges[index], today: localToday) else { return }
        challenges[index] = approved
        saveChallenges()
    }

    func updateChallenge(_ plan: ChallengePlan) {
        guard let index = challenges.firstIndex(where: { $0.id == plan.id }) else { return }
        challenges[index] = plan
        saveChallenges()
    }

    func archiveChallenge(_ id: UUID) {
        guard let index = challenges.firstIndex(where: { $0.id == id }) else { return }
        challenges[index].archived = true
        challenges[index].draft.isActive = false
        saveChallenges()
    }

    func restoreChallenge(_ id: UUID) {
        guard let index = challenges.firstIndex(where: { $0.id == id }) else { return }
        challenges[index].archived = false
        challenges[index] = ChallengeActivation.refreshed(challenges[index], today: localToday)
        saveChallenges()
    }

    func markChallengeCompleted(_ id: UUID) {
        guard let index = challenges.firstIndex(where: { $0.id == id }) else { return }
        challenges[index].userCompletedAt = localToday
        challenges[index].draft.isActive = false
        saveChallenges()
    }

    func duplicateChallenge(_ id: UUID) {
        guard let plan = challenges.first(where: { $0.id == id }) else { return }
        var copy = plan
        copy.id = UUID()
        copy.approved = false
        copy.archived = false
        copy.userCompletedAt = nil
        copy.checks = []
        copy.draft.isActive = false
        copy.draft.name = plan.draft.name + " (copy)"
        addChallenge(copy)
    }

    /// Removes only the challenge record. Sessions, GitHub activity, focus work, and projects are untouched.
    func permanentlyDeleteChallenge(_ id: UUID) {
        challenges.removeAll { $0.id == id }
        challengeWindows.removeAll { $0.challengeID == id }
        try? store?.save(challenges: challenges)
        try? store?.save(challengeWindows: challengeWindows)
    }

    func loadYear(_ year: Int) {
        guard tokenConnected else { return }
        Task { await fetchYear(year) }
    }

    func snooze(key: String, hours: Int = 1) {
        let until = Date().addingTimeInterval(TimeInterval(hours * 3600))
        if let index = notices.firstIndex(where: { $0.key == key }) {
            notices[index] = ReminderPlanner.snoozing(notices[index], until: until)
        } else {
            notices.append(NoticeLedgerEntry(key: key, sent: true, snoozedUntil: until))
        }
        try? store?.save(notices: notices)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["devmomentum.notice.\(key)"])
    }

    func goalNotices() -> [GoalReadoutNotice] {
        goals.map { goal in
            let readout = goalReadout(goal)
            let complete: Bool
            let scheduled: Bool
            switch readout {
            case .tracked(_, _, let isComplete):
                complete = isComplete
                scheduled = false
            case .scheduled:
                complete = false
                scheduled = true
            case .unavailable:
                complete = false
                scheduled = false
            }
            return GoalReadoutNotice(id: goal.id, name: goal.name, reminderEnabled: goal.reminderEnabled, isComplete: complete, isScheduled: scheduled)
        }
    }

    /// At most one running challenge supplies checklist reminders per evaluation.
    func activeChallengeReminderState() -> ChallengeReminderState? {
        let candidates = challenges.filter { plan in
            guard !plan.archived else { return false }
            guard plan.userCompletedAt == nil else { return false }
            guard plan.reminderEnabled else { return false }
            guard ChallengeActivation.running(plan, today: localToday) else { return false }
            guard localToday >= plan.draft.starts, localToday <= plan.draft.ends else { return false }
            return true
        }
        .sorted { $0.draft.starts < $1.draft.starts }
        guard let plan = candidates.first else { return nil }
        let check = plan.checks.first { $0.date == localToday }
        let open = check?.didEngineering != true && check?.isRest != true
        let rest = check?.isRest == true || isRestToday
        return ChallengeReminderState(
            id: plan.id,
            name: plan.draft.name,
            reminderEnabled: plan.reminderEnabled,
            isRunning: true,
            checklistOpen: open,
            isRestDay: rest
        )
    }

    func upcomingProjectDeadline() -> (name: String, status: DeadlineStatus)? {
        let open = projects.filter { $0.status != .completed && $0.status != .archived }
        let ranked = open.compactMap { project -> (String, DeadlineStatus, Int)? in
            guard let deadline = project.deadline,
                  let status = DeadlineCalculator.status(deadline: deadline, today: localToday, calendar: .current) else { return nil }
            let rank: Int
            switch status {
            case .overdue(let days): rank = -days
            case .dueToday: rank = 0
            case .upcoming(let days): rank = days
            }
            return (project.name, status, rank)
        }
        guard let nearest = ranked.min(by: { $0.2 < $1.2 }) else { return nil }
        return (nearest.0, nearest.1)
    }

    func resizedLogo(_ data: Data) -> Data? {
        guard let image = NSImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, 128 / longest)
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        let rendered = NSImage(size: size)
        rendered.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: size))
        rendered.unlockFocus()
        guard let tiff = rendered.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return png.count < 200_000 ? png : nil
    }

    private func fetchYear(_ year: Int) async {
        guard let token = try? credentials.loadToken(), !token.isEmpty else { return }
        do {
            let collection = try await client.fetchYear(token: token, year: year, calendar: .current)
            let merged = ContributionCache.merging(existing: days, snapshotYearDays: collection.days, previousYearDays: nil)
            days = merged
            try? store?.save(days: merged)
            banner = nil
        } catch let error as GitHubError {
            banner = error.safeSummary
        } catch {
            banner = GitHubError.network.safeSummary
        }
    }
}
