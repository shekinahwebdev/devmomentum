import SwiftUI
import AppKit
import DevMomentumCore

struct OverviewView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var notesPresented = false
    @State private var learned = ""
    @State private var challenges = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let banner = model.banner {
                        DMBanner(tone: .warning, text: banner)
                    }
                    hero
                    pulse
                    heatmap
                    challenge
                    projects
                    learning
                    activity
                }
                .padding(28)
                .frame(maxWidth: 1180, alignment: .leading)
            }
        }
        .background(colors.background)
        .sheet(isPresented: $notesPresented) {
            notesSheet
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(salutation)
                    .font(.system(size: 34, weight: .semibold))
                Text(motivation)
                    .font(.title3)
                    .foregroundStyle(colors.textSecondary)
                Text(Date.now.formatted(date: .complete, time: .omitted))
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
            }
            Spacer()
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(model.tokenConnected ? "GitHub" : "Not connected")
                        .font(.caption.weight(.semibold))
                    Text(model.lastSyncText)
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                        .multilineTextAlignment(.trailing)
                }
                Button { model.refresh() } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 32, height: 32)
                        .background(colors.elevated, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(model.isSyncing || !model.tokenConnected)
                .help("Refresh GitHub")
                headerAvatar
            }
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 28) {
            ZStack {
                Circle().stroke(colors.elevated, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: momentumFraction)
                    .stroke(colors.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text(momentumLabel)
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("today")
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
            }
            .frame(width: 148, height: 148)
            VStack(alignment: .leading, spacing: 14) {
                Text("Today’s momentum")
                    .font(.title3.weight(.semibold))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                    pulseLine("Commits", commitLine)
                    pulseLine("Learning", "\(model.sessionsCompletedToday) today · \(model.sessionsCompletedThisWeek) this week")
                    pulseLine("Focus", focusText)
                    pulseLine("Goals", goalLine)
                }
                HStack(spacing: 8) {
                    action("Start focus", "play.fill") { startFocus() }
                    action("Log activity", "square.and.pencil") { model.section = .projects }
                    action("Today’s goals", "flag") { model.section = .goals }
                }
                if let session = model.activeSession {
                    HStack {
                        Text(session.trackName).font(.subheadline.weight(.semibold))
                        Text(format(session.elapsed(at: Date()))).monospacedDigit().foregroundStyle(colors.accentText)
                        Spacer()
                        Button(session.state == .running ? "Pause" : "Resume") {
                            session.state == .running ? model.pauseSession() : model.resumeSession()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(colors.accentText)
                        Button("Notes") { notesPresented = true }
                            .buttonStyle(.plain)
                            .foregroundStyle(colors.textSecondary)
                    }
                    .font(.subheadline)
                    .padding(10)
                    .background(colors.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(22)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var pulse: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Engineering pulse")
                .font(.headline)
            HStack(spacing: 12) {
                stat("Streak", "\(model.streaks.current)", "flame", "Current streak. Today stays open until it has a contribution. Rest days stay neutral.")
                stat("Longest", "\(model.streaks.longest)", "trophy", "Longest streak in the cached contribution days. Rest days stay neutral.")
                stat("Commits", model.sync.year.map { "\($0.commitContributions)" } ?? "–", "point.3.connected.trianglepath.dotted", "GitHub-counted commits for this calendar year.")
                stat("Active days", model.sync.year == nil ? "–" : "\(model.yearStats.activeDays)", "calendar", "Days with at least one GitHub contribution this year.")
                stat("This week", "\(model.weeklyActiveDays)/\(model.preferences.weeklyActiveDaysTarget)", "chart.bar", "Active contribution days in the current calendar week.")
            }
        }
    }

    private var heatmap: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Contributions")
                        .font(.headline)
                    Text(contributionCaption)
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                        .monospacedDigit()
                }
                Spacer()
                Button("Open") { model.section = .contributions }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
            }
            HeatmapView(compact: true)
        }
        .padding(18)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var challenge: some View {
        let running = model.challenges.first { ChallengeActivation.running($0, today: model.localToday) }
        return VStack(alignment: .leading, spacing: 8) {
            if let plan = running {
                let evidence = model.challengeEvidence(for: plan)
                let goals = ChallengeScoring.countedGoals(plan, evidence: evidence)
                let progress = ChallengeMath.progress(of: ChallengeDraft(name: plan.draft.name, starts: plan.draft.starts, ends: plan.draft.ends, goals: goals, isActive: true, activation: plan.draft.activation), on: model.localToday, calendar: .current)
                Text(plan.draft.name).font(.title3.weight(.semibold))
                Text("\(daysRemaining(plan)) days remaining")
                    .foregroundStyle(colors.textSecondary)
                DMFractionBar(fraction: progress.fraction)
                Text("\(progress.completedCount) targets complete · \(progress.remainingCount) remaining")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            } else {
                Text("December Engineering Focus")
                    .font(.title3.weight(.semibold))
                Text("31 days of intentional growth.")
                    .foregroundStyle(colors.textSecondary)
                Text("No challenge is active. Targets stay at the suggestion until you start one.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                Button("Review the challenge") { model.section = .challenge }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [colors.accent.opacity(0.18), colors.secondaryBackground], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
    }

    private var projects: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Active projects", "View all") { model.section = .projects }
            let visible = model.projects.filter { $0.status != .archived }
            if visible.isEmpty {
                Text("No projects yet. Progress is milestones or the fraction you set, not commit counts.")
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(visible.prefix(4)) { project in
                        projectCard(project)
                    }
                }
            }
        }
    }

    private var learning: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Learning", "Open") { model.section = .learning }
            if model.tracks.isEmpty {
                Text("No learning tracks yet.")
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(model.tracks.prefix(4)) { track in
                        learningCard(track)
                    }
                }
            }
        }
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Recent activity", "History") { model.section = .activity }
            Text("Latest sync sample. This is not the full history.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            if model.activities.isEmpty {
                Text(model.sync.lastSuccessAt == nil ? "Sync GitHub to see a sample." : "The last sync did not include activity details.")
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
            } else {
                ForEach(model.activities.prefix(6)) { event in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: icon(event.kind))
                            .frame(width: 16)
                            .foregroundStyle(colors.accentText)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ActivityPrivacy.repositoryLabel(event, maskPrivate: model.preferences.maskPrivateDetails))
                                .font(.subheadline.weight(.semibold))
                            Text(ActivityPrivacy.detailLabel(event, maskPrivate: model.preferences.maskPrivateDetails))
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(event.occurredAt.formatted(.relative(presentation: .named)))
                                .font(.caption2)
                                .foregroundStyle(colors.muted)
                            Text(activityName(event.kind))
                                .font(.caption2)
                                .foregroundStyle(colors.muted)
                        }
                    }
                }
            }
        }
    }

    private var notesSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Focus notes").font(.title3.weight(.semibold))
            TextField("What you learned", text: $learned)
            TextField("What was difficult", text: $challenges)
            HStack {
                Button("Close") { notesPresented = false }
                Spacer()
                Button("Complete session") {
                    model.completeSession(learned: learned, challenges: challenges)
                    learned = ""
                    challenges = ""
                    notesPresented = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }

    private var headerAvatar: some View {
        Group {
            if let url = model.profile?.avatarURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Circle().fill(colors.elevated)
                }
            } else {
                Circle().fill(colors.elevated)
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(Circle())
    }

    private var contributionCaption: String {
        let year = Calendar.current.component(.year, from: Date())
        let total = model.sync.year?.totalContributions ?? 0
        return "\(year) · \(total) total · \(model.yearStats.activeDays) active days"
    }

    private var salutation: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning."
        case 12..<17: return "Good afternoon."
        default: return "Good evening."
        }
    }

    private var motivation: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Make today count."
        case 12..<17: return "Keep the thread going."
        default: return "Close the day with intention."
        }
    }

    private var momentumFraction: Double {
        let tracked = model.goals.compactMap { goal -> Bool? in
            if case .tracked(_, _, let complete) = model.goalReadout(goal) { return complete }
            return nil
        }
        if !tracked.isEmpty {
            return Double(tracked.filter { $0 }.count) / Double(tracked.count)
        }
        if case .verified(let commits, _, _, _, _) = model.todayVerification, model.preferences.dailyCommitTarget > 0 {
            return min(Double(commits) / Double(model.preferences.dailyCommitTarget), 1)
        }
        return 0
    }

    private var momentumLabel: String {
        let percent = Int((momentumFraction * 100).rounded())
        return "\(percent)%"
    }

    private var commitLine: String {
        switch model.todayVerification {
        case .verified(let commits, _, _, _, _):
            return "\(commits) of \(model.preferences.dailyCommitTarget)"
        case .unavailable:
            return "Not verified"
        }
    }

    private var goalLine: String {
        let tracked = model.goals.compactMap { goal -> Bool? in
            if case .tracked(_, _, let complete) = model.goalReadout(goal), goal.start <= model.localToday { return complete }
            return nil
        }
        let done = tracked.filter { $0 }.count
        return "\(done) done · \(tracked.count - done) open"
    }

    private var focusText: String {
        let today = model.sessions.filter { session in
            guard session.state == .completed, let ended = session.endedAt else { return false }
            return DateKey(date: ended, calendar: .current) == model.localToday
        }
        var seconds = today.reduce(0) { $0 + $1.elapsed(at: Date()) }
        if let active = model.activeSession { seconds += active.elapsed(at: Date()) }
        return format(seconds)
    }

    private func startFocus() {
        guard model.activeSession == nil else { return }
        model.startSession(track: model.tracks.first?.name ?? "Independent study")
    }

    private func daysRemaining(_ plan: ChallengePlan) -> Int {
        let calendar = Calendar.current
        guard let end = plan.draft.ends.date(in: calendar) else { return 0 }
        return max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: end).day ?? 0)
    }

    private func projectCard(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                projectLogo(project)
                Text(project.name).font(.headline).lineLimit(1)
                Spacer()
                Text(project.status.title).font(.caption).foregroundStyle(colors.muted)
            }
            DMFractionBar(fraction: ProjectMath.fraction(project))
            Text(deadlineText(project))
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
            Text(lastActivity(project))
                .font(.caption2)
                .foregroundStyle(colors.muted)
        }
        .padding(14)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func learningCard(_ track: LearningTrack) -> some View {
        let sessions = model.sessions.filter { $0.trackName == track.name && $0.state == .completed }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "book.closed")
                    .foregroundStyle(colors.accentText)
                Text(track.name).font(.headline).lineLimit(1)
            }
            Text(currentTopic(track))
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
            Text("\(sessions.count) sessions · \(formatHours(LearningMath.hours(sessions)))")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(colors.muted)
            DMFractionBar(fraction: track.weeklyHourTarget > 0 ? min(LearningMath.hours(sessionsThisWeek(track)) / track.weeklyHourTarget, 1) : 0)
            Button("Continue") { model.startSession(track: track.name) }
                .buttonStyle(.plain)
                .foregroundStyle(colors.accentText)
                .disabled(model.activeSession != nil)
        }
        .padding(14)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func sessionsThisWeek(_ track: LearningTrack) -> [StudySession] {
        guard let interval = Calendar.current.dateInterval(of: .weekOfYear, for: Date()) else { return [] }
        return model.sessions.filter { session in
            guard session.trackName == track.name, session.state == .completed, let ended = session.endedAt else { return false }
            return interval.contains(ended)
        }
    }

    private func currentTopic(_ track: LearningTrack) -> String {
        track.topics.first { topic in
            topic.exercises.contains { !$0.isComplete }
        }?.name ?? track.topics.last?.name ?? "No topics yet"
    }

    private func projectLogo(_ project: EngineeringProject) -> some View {
        Group {
            if let data = project.logoPNG, let image = NSImage(data: data) {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "square.dashed")
                    .foregroundStyle(colors.muted)
            }
        }
        .frame(width: 28, height: 28)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func deadlineText(_ project: EngineeringProject) -> String {
        guard let deadline = project.deadline else { return "No deadline" }
        switch DeadlineCalculator.status(deadline: deadline, today: model.localToday, calendar: .current) {
        case .upcoming(let days): return days == 1 ? "Deadline tomorrow" : "Deadline in \(days) days"
        case .dueToday: return "Deadline today"
        case .overdue(let days): return "Deadline was \(days) days ago"
        case nil: return deadline.raw
        }
    }

    private func lastActivity(_ project: EngineeringProject) -> String {
        guard let latest = project.activity.map(\.date).max() else { return "No recorded activity" }
        return "Last activity \(latest.raw)"
    }

    private func sectionTitle(_ title: String, _ link: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.headline)
            Spacer()
            Button(link, action: action)
                .buttonStyle(.plain)
                .foregroundStyle(colors.accentText)
        }
    }

    private func stat(_ title: String, _ value: String, _ symbol: String, _ help: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(colors.accentText)
            Text(value)
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .help(help)
    }

    private func pulseLine(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(colors.muted)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
    }

    private func action(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(colors.elevated, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func activityName(_ kind: ActivityKind) -> String {
        switch kind {
        case .commits: return "Commit"
        case .pullRequest: return "Pull request"
        case .issue: return "Issue"
        case .review: return "Review"
        }
    }

    private func icon(_ kind: ActivityKind) -> String {
        switch kind {
        case .commits: return "smallcircle.filled.circle"
        case .pullRequest: return "arrow.triangle.branch"
        case .issue: return "circle"
        case .review: return "eye"
        }
    }

    private func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    private func formatHours(_ value: Double) -> String {
        String(format: "%.1f h", value)
    }
}
