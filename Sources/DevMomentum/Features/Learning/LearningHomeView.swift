import SwiftUI
import DevMomentumCore

struct LearningHomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var convertSession: StudySession?
    @State private var convertTrackName = ""
    @State private var editTrack: LearningTrack?
    var onOpenTopic: (UUID, UUID) -> Void
    var onOpenTrack: (UUID) -> Void
    var onOpenHistory: () -> Void
    var onFocus: () -> Void
    var onCreateTrack: () -> Void
    var onAddExistingJourney: () -> Void
    var onBrowseTemplates: () -> Void
    var onImportCurriculum: () -> Void
    var onLogSession: () -> Void
    var onEditSession: (StudySession) -> Void

    private var grouping: (primary: LearningTrack?, active: [LearningTrack], upcoming: [LearningTrack]) {
        LearningNavigation.visibleTracks(model.tracks, primaryID: model.primaryLearningTrack?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            if let primary = grouping.primary {
                primarySection(primary)
            } else {
                choosePrimarySection
            }
            continueSection
            revisionSection
            if !grouping.active.isEmpty {
                sectionHeader("Other active tracks")
                trackGrid(grouping.active)
            }
            if !grouping.upcoming.isEmpty {
                sectionHeader("Upcoming tracks")
                trackGrid(grouping.upcoming)
            }
            sectionHeader("Recent learning activity")
            recentActivity
            independentSection
        }
        .sheet(item: $editTrack) { track in
            LearningTrackEditorSheet(track: track) { model.upsert(track: $0) }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            DMPageHeader(
                title: "Learning",
                message: "Your engineering learning workspace. Pick up the next topic, not another menu."
            )
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                DMPrimaryButton(title: continueTitle, action: primaryContinue)
                Menu("Add learning content") {
                    Button("Create new track…") { onCreateTrack() }
                    Button("Add existing journey…") { onAddExistingJourney() }
                    Button("Browse templates…") { onBrowseTemplates() }
                    Button("Import curriculum…") { onImportCurriculum() }
                    Divider()
                    Button("Log completed session…") { onLogSession() }
                }
                .menuStyle(.borderlessButton)
                DMSecondaryButton(title: "Study history", action: onOpenHistory)
            }
        }
    }

    private var continueTitle: String {
        if model.activeSession != nil { return "Open focus session" }
        return "Continue learning"
    }

    private func primaryContinue() {
        if model.activeSession != nil {
            onFocus()
            return
        }
        if let primary = grouping.primary, let topic = LearningMath.currentTopic(primary) {
            onOpenTopic(primary.id, topic.id)
            return
        }
        if let first = model.tracks.first(where: { $0.status != .archived }) {
            onOpenTrack(first.id)
        }
    }

    private func primarySection(_ track: LearningTrack) -> some View {
        let topic = LearningMath.currentTopic(track)
        let next = topic.flatMap { LearningCurriculum.nextTopic(after: $0.id, in: track) }
        let pending = topic.map { LearningCurriculum.pendingExercises(in: track, topic: $0).count } ?? 0
        let hours = LearningMath.hours(model.sessions.filter { $0.trackName == track.name && $0.state == .completed })
        return VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Primary learning track")
            DMCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(track.name).font(.title3.weight(.semibold))
                        Spacer()
                        Text(track.isPrimaryFocus ? "Primary focus" : track.status.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(colors.accentText)
                    }
                    labeledRow("Today's topic", topic?.name ?? "Not selected")
                    if let topic {
                        labeledRow("Pending exercises", "\(pending) · \(topic.standing.progressTitle)")
                    }
                    labeledRow("Next topic", next?.name ?? "—")
                    labeledRow("Study target", "\(track.weeklySessionTarget) sessions · \(String(format: "%.1f", track.weeklyHourTarget)) h / week")
                    labeledRow("Progress", "\(Int((LearningMath.curriculumFraction(track) * 100).rounded()))% topics · \(String(format: "%.1f", hours)) h recorded")
                    DMFractionBar(fraction: LearningMath.curriculumFraction(track))
                    HStack {
                        DMPrimaryButton(title: "Continue learning") {
                            if let topic { onOpenTopic(track.id, topic.id) } else { onOpenTrack(track.id) }
                        }
                        DMSecondaryButton(title: "Manage track") { onOpenTrack(track.id) }
                        DMSecondaryButton(title: "Edit targets & details") {
                            editTrack = model.tracks.first { $0.id == track.id } ?? track
                        }
                    }
                }
            }
        }
    }

    private var choosePrimarySection: some View {
        let candidates = model.tracks.filter { $0.status != .archived && $0.status != .completed }
        return VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Start here")
            DMCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Choose one primary learning track. Other tracks stay in the list below until you activate or archive them.")
                        .font(.subheadline)
                        .foregroundStyle(colors.textSecondary)
                    if candidates.isEmpty {
                        Text("No learning tracks yet. Create one from the menu above or remove old tracks you no longer need.")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                        DMPrimaryButton(title: "Create learning track", action: onCreateTrack)
                    } else {
                        Text("To recreate a track: open its card menu → Delete track (or Archive), then create or import a fresh curriculum.")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                        ForEach(candidates.prefix(8)) { track in
                            HStack {
                                Text(track.name).font(.subheadline.weight(.semibold))
                                Spacer()
                                DMSecondaryButton(title: "Set as primary") {
                                    model.setPrimaryFocus(trackID: track.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var continueSection: some View {
        Group {
            if let session = model.activeSession {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("Continue learning")
                DMCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(session.displayTrackName).font(.headline)
                        Text(session.topicName.isEmpty ? "Focus session in progress" : session.topicName)
                            .foregroundStyle(colors.textSecondary)
                        Text("Resolve this session before starting another one.")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                        HStack {
                            DMPrimaryButton(title: "Open focus session", action: onFocus)
                            if session.state == .paused {
                                Button("Discard session", role: .destructive) {
                                    model.discardSession(playFeedback: true)
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(colors.critical)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                }
            }
        }
    }

    private var revisionSection: some View {
        let queue = LearningCurriculum.revisionQueue(in: model.tracks)
        return Group {
            if !queue.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("Revision queue")
                    ForEach(queue, id: \.1.id) { track, topic in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(topic.name).font(.subheadline.weight(.semibold))
                                Text(track.name).font(.caption).foregroundStyle(colors.muted)
                            }
                            Spacer()
                            DMSecondaryButton(title: "Review topic") { onOpenTopic(track.id, topic.id) }
                        }
                        .padding(12)
                        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    private func trackGrid(_ tracks: [LearningTrack]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
            ForEach(tracks) { LearningTrackCard(track: $0, onOpen: onOpenTrack, onOpenTopic: onOpenTopic, onFocus: onFocus) }
        }
    }

    private var recentActivity: some View {
        let sessions = model.sessions.filter { $0.state == .completed }.sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
        return VStack(alignment: .leading, spacing: 8) {
            if sessions.isEmpty {
                Text("No completed sessions yet.").foregroundStyle(colors.muted)
            } else {
                ForEach(sessions.prefix(6)) { session in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(session.endedAt?.formatted(date: .abbreviated, time: .omitted) ?? "") · \(session.displayTrackName)")
                                .font(.subheadline.weight(.semibold))
                            Text(session.topicName.isEmpty ? "Study" : session.topicName)
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                        }
                        Spacer()
                        Text(formatDuration(session.elapsed(at: session.endedAt ?? session.startedAt)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(colors.muted)
                    }
                }
                DMSecondaryButton(title: "Open full history", action: onOpenHistory)
            }
        }
    }

    private var independentSection: some View {
        let independent = model.independentStudySessions.filter { $0.state == .completed || $0.state == .paused || $0.state == .running }
        return Group {
            if !independent.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("Independent study")
                    Text("Independent study never creates a learning track automatically. Rename, associate, or convert sessions here or in Study history.")
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                    ForEach(independent.prefix(6)) { session in
                        independentRow(session)
                    }
                }
            }
        }
        .alert("Convert to learning track", isPresented: Binding(
            get: { convertSession != nil },
            set: { if !$0 { convertSession = nil } }
        )) {
            TextField("Track name", text: $convertTrackName)
            Button("Create track") {
                if let session = convertSession {
                    model.convertIndependentSessionToTrack(session.id, trackName: convertTrackName)
                    convertSession = nil
                    convertTrackName = ""
                }
            }
            Button("Cancel", role: .cancel) {
                convertSession = nil
                convertTrackName = ""
            }
        } message: {
            Text("Creates a new track and associates this session. Your curriculum stays empty until you add modules.")
        }
    }

    private func independentRow(_ session: StudySession) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.sessionLabel.isEmpty ? session.displayTrackName : session.sessionLabel)
                    .font(.subheadline.weight(.semibold))
                Text(session.objective.isEmpty ? session.state.rawValue.capitalized : session.objective)
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                    .lineLimit(2)
            }
            Spacer()
            Menu {
                if session.state == .paused || session.state == .running {
                    Button("Resume focus session") { onFocus() }
                    Button("Discard session", role: .destructive) { model.discardSession(playFeedback: true) }
                }
                if session.state == .completed {
                    Button("Edit session") { onEditSession(session) }
                }
                Button("Convert to learning track…") {
                    convertTrackName = session.sessionLabel.isEmpty ? "" : session.sessionLabel
                    convertSession = session
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(colors.textSecondary)
            }
            .menuStyle(.borderlessButton)
        }
        .padding(12)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(.title3.weight(.semibold))
    }

    private func labeledRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(colors.textSecondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold))
        }
        .font(.subheadline)
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        return String(format: "%d:%02d", total / 3600 > 0 ? total / 3600 : total / 60, total % 60)
    }
}