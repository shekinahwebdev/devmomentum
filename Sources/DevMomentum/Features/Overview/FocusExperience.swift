import SwiftUI
import DevMomentumCore

enum FocusDurationPreset: String, CaseIterable, Identifiable {
    case twentyFive = "25 min"
    case fortyFive = "45 min"
    case sixty = "60 min"
    case ninety = "90 min"
    case custom = "Custom"
    case openEnded = "Open-ended"

    var id: String { rawValue }

    var seconds: TimeInterval? {
        switch self {
        case .twentyFive: return 25 * 60
        case .fortyFive: return 45 * 60
        case .sixty: return 60 * 60
        case .ninety: return 90 * 60
        case .custom, .openEnded: return nil
        }
    }
}

struct FocusSessionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @State private var trackName = ""
    @State private var topicName = ""
    @State private var projectID: UUID?
    @State private var objective = ""
    @State private var preset: FocusDurationPreset = .twentyFive
    @State private var customMinutes = 30
    @State private var reflecting = false
    @State private var learned = ""
    @State private var challenges = ""
    @State private var implemented = ""
    @State private var nextStudy = ""
    @State private var confidence = 3
    @State private var topicStanding: TopicStanding?
    @State private var completedExerciseIDs: Set<UUID> = []
    @State private var discardPrompt = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            if reflecting {
                reflection
            } else if let session = model.activeSession {
                if session.state == .paused && !sessionGateDismissed {
                    pausedGate(session)
                } else {
                    timer(session)
                }
            } else {
                configuration
            }
        }
        .padding(28)
        .frame(width: 520)
        .dmScreen()
        .onAppear {
            if let session = model.activeSession {
                trackName = session.trackName
                topicName = session.topicName
                projectID = session.projectID
                objective = session.objective
                sessionGateDismissed = session.state == .running
            } else {
                sessionGateDismissed = false
            }
        }
        .confirmationDialog("Discard this session?", isPresented: $discardPrompt, titleVisibility: .visible) {
            Button("Discard session", role: .destructive) {
                model.discardSession(playFeedback: true)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The timer and any unsaved notes are removed. Completed history is unchanged.")
        }
    }

    @State private var sessionGateDismissed = false

    private var header: some View {
        HStack {
            Text(reflecting ? "Session reflection" : "Focus session")
                .font(.title2.weight(.semibold))
            Spacer()
            Button("Close") { dismiss() }
                .buttonStyle(.plain)
                .foregroundStyle(colors.textSecondary)
        }
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Choose a track, an optional topic and project, then start the persistent timer.")
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
            Picker("Learning track", selection: $trackName) {
                Text("Independent study").tag("")
                ForEach(model.tracks) { Text($0.name).tag($0.name) }
            }
            if let track = model.tracks.first(where: { $0.name == trackName }) {
                Picker("Curriculum topic", selection: $topicName) {
                    Text("No specific topic").tag("")
                    ForEach(track.topics) { Text($0.name).tag($0.name) }
                }
            }
            Picker("Project", selection: $projectID) {
                Text("No project").tag(UUID?.none)
                ForEach(model.projects.filter { $0.status != .archived }) { project in
                    Text(project.name).tag(Optional(project.id))
                }
            }
            Picker("Duration", selection: $preset) {
                ForEach(FocusDurationPreset.allCases) { Text($0.rawValue).tag($0) }
            }
            if preset == .custom {
                Stepper("Custom duration: \(customMinutes) minutes", value: $customMinutes, in: 5...240, step: 5)
            }
            LabeledField(title: "Session objective (optional)", text: $objective, axis: .vertical)
            DMPrimaryButton(title: "Start focus") { startFocus() }
        }
    }

    private func pausedGate(_ session: StudySession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("A paused session is still open for \(session.trackName).")
                .font(.subheadline)
            Text("Elapsed \(formatDuration(session.elapsed(at: Date())))")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
            HStack {
                DMPrimaryButton(title: "Resume session") {
                    model.resumeSession()
                    sessionGateDismissed = true
                }
                DMSecondaryButton(title: "Complete session") { reflecting = true }
            }
            HStack {
                DMSecondaryButton(title: "Discard session") { discardPrompt = true }
            }
            Text("Start another session only after you resume, complete, or discard this one.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
    }

    private func timer(_ session: StudySession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(session.trackName).font(.headline)
            if !session.objective.isEmpty {
                Text(session.objective).font(.subheadline).foregroundStyle(colors.textSecondary)
            }
            Text(session.topicName.isEmpty ? currentTopic(session.trackName) : session.topicName)
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
            if let projectID, let project = model.projects.first(where: { $0.id == projectID }) {
                Text("Project · \(project.name)")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
            TimelineView(.periodic(from: .now, by: session.state == .running ? 1 : 60)) { context in
                Text(formatDuration(session.elapsed(at: context.date)))
                    .font(.system(size: 56, weight: .medium, design: .rounded))
                    .monospacedDigit()
            }
            if let notice = model.focusDurationNotice {
                Text(notice)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(colors.warning)
            }
            HStack {
                if session.state == .running {
                    DMSecondaryButton(title: "Pause") { model.pauseSession() }
                } else {
                    DMSecondaryButton(title: "Resume") { model.resumeSession() }
                }
                DMPrimaryButton(title: "Complete") { reflecting = true }
                DMSecondaryButton(title: "Discard") { discardPrompt = true }
            }
            Text("Closing this sheet leaves the timer running. Complete or discard here to finish.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
    }

    private var reflection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Every field is optional. Saving does not mark a curriculum topic complete.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            LabeledField(title: "What did you learn?", text: $learned)
            LabeledField(title: "What was difficult?", text: $challenges, axis: .vertical)
            LabeledField(title: "What did you implement?", text: $implemented)
            LabeledField(title: "What should you study next?", text: $nextStudy)
            Stepper("Confidence: \(confidence)", value: $confidence, in: 1...5)
            if let session = model.activeSession, let track = model.tracks.first(where: { $0.id == session.trackID || $0.name == session.trackName }),
               let topic = track.topics.first(where: { $0.id == session.topicID || $0.name == session.topicName }) {
                Picker("Topic status after session", selection: $topicStanding) {
                    Text("Keep current status").tag(Optional<TopicStanding>.none)
                    ForEach(TopicStanding.progressOptions) { standing in
                        Text(standing.progressTitle).tag(Optional(standing))
                    }
                }
                ForEach(topic.exercises) { exercise in
                    Toggle(exercise.title, isOn: Binding(
                        get: { completedExerciseIDs.contains(exercise.id) },
                        set: { checked in
                            if checked { completedExerciseIDs.insert(exercise.id) } else { completedExerciseIDs.remove(exercise.id) }
                        }
                    ))
                }
            }
            DMPrimaryButton(title: "Save session") {
                model.completeSession(
                    reflection: SessionReflection(
                        learned: learned,
                        implemented: implemented,
                        difficulties: challenges,
                        confidence: confidence,
                        nextStudy: nextStudy,
                        completedExerciseIDs: Array(completedExerciseIDs),
                        topicStanding: topicStanding
                    )
                )
                dismiss()
            }
        }
    }

    private func startFocus() {
        let duration: TimeInterval?
        switch preset {
        case .custom: duration = TimeInterval(customMinutes * 60)
        case .openEnded: duration = nil
        default: duration = preset.seconds
        }
        let resolvedTrack = model.tracks.first { $0.name == trackName }
        if let track = resolvedTrack, let topic = track.topics.first(where: { $0.name == topicName }) ?? LearningMath.currentTopic(track) {
            model.startSession(track: track, topic: topic, projectID: projectID, objective: objective, plannedDuration: duration)
        } else {
            model.startSession(
                track: trackName.isEmpty ? independentStudyTrackName : trackName,
                topic: topicName,
                projectID: projectID,
                objective: objective,
                plannedDuration: duration,
                trackID: resolvedTrack?.id,
                topicID: nil
            )
        }
        sessionGateDismissed = true
    }

    private func currentTopic(_ name: String) -> String {
        guard let track = model.tracks.first(where: { $0.name == name }) else { return "Independent study" }
        return LearningMath.currentTopic(track)?.name ?? "No current topic"
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, seconds) }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}