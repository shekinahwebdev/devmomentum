import SwiftUI
import DevMomentumCore

struct LearningHistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    var onBack: () -> Void
    @State private var trackFilter = ""
    @State private var textFilter = ""
    @State private var editing: StudySession?
    @State private var convertSession: StudySession?
    @State private var convertTrackName = ""

    private var sessions: [StudySession] {
        model.sessions.filter { $0.state == .completed }.sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
            .filter { session in
                if !trackFilter.isEmpty, session.displayTrackName != trackFilter { return false }
                if textFilter.isEmpty { return true }
                let haystack = "\(session.learned) \(session.challenges) \(session.topicName)".lowercased()
                return haystack.contains(textFilter.lowercased())
            }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button("Learning", action: onBack).buttonStyle(.plain).foregroundStyle(colors.accentText)
                DMPageHeader(title: "Study history", message: "Completed sessions. Editing or deleting recalculates learning statistics without double counting.")
                HStack {
                    Picker("Track", selection: $trackFilter) {
                        Text("All tracks").tag("")
                        ForEach(Array(Set(model.sessions.map(\.displayTrackName))).sorted(), id: \.self) { Text($0).tag($0) }
                    }
                    .frame(maxWidth: 240)
                    TextField("Search reflections", text: $textFilter).textFieldStyle(.roundedBorder)
                }
                if sessions.isEmpty {
                    DMEmptyState(title: "No matching sessions", message: "Complete a focus session or log a manual session.", showsMark: true)
                } else {
                    ForEach(sessions) { session in
                        sessionRow(session)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 980, alignment: .leading)
        }
        .sheet(item: $editing) { session in
            SessionEditorSheet(session: session) { model.updateSession($0) }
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
            Text("Creates a new track from this independent session.")
        }
    }

    private func sessionRow(_ session: StudySession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.endedAt?.formatted(date: .complete, time: .shortened) ?? "Unknown date")
                        .font(.subheadline.weight(.semibold))
                    Text("\(session.displayTrackName) · \(session.topicName.isEmpty ? "No topic" : session.topicName)")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                }
                Spacer()
                Text(formatDuration(session.elapsed(at: session.endedAt ?? session.startedAt)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(colors.muted)
            }
            if let confidence = session.confidence {
                Text("Confidence \(confidence)/5").font(.caption).foregroundStyle(colors.muted)
            }
            if !session.learned.isEmpty {
                Text(session.learned).font(.caption).foregroundStyle(colors.textSecondary)
            }
            HStack {
                DMSecondaryButton(title: "Edit") { editing = session }
                if LearningNavigation.isIndependentStudy(session, tracks: model.tracks) {
                    DMSecondaryButton(title: "Convert to track") {
                        convertTrackName = session.sessionLabel
                        convertSession = session
                    }
                }
                Button("Delete", role: .destructive) { model.deleteSession(session.id) }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.critical)
            }
        }
        .padding(14)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

struct SessionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var draft: StudySession
    @State private var learned = ""
    @State private var implemented = ""
    @State private var difficulties = ""
    @State private var nextStudy = ""
    @State private var confidence = 3
    @State private var trackName = ""
    @State private var topicName = ""

    var onSave: (StudySession) -> Void

    init(session: StudySession, onSave: @escaping (StudySession) -> Void) {
        _draft = State(initialValue: session)
        self.onSave = onSave
    }

    var body: some View {
        FlowSheet(title: "Edit session") {
            Picker("Track", selection: $trackName) {
                Text("Independent study").tag(independentStudyTrackName)
                ForEach(model.tracks) { Text($0.name).tag($0.name) }
            }
            TextField("Topic", text: $topicName).textFieldStyle(.roundedBorder)
            TextField("Session label (optional)", text: $draft.sessionLabel).textFieldStyle(.roundedBorder)
            Stepper("Confidence: \(confidence)", value: $confidence, in: 1...5)
            LabeledField(title: "What you learned", text: $learned, axis: .vertical)
            LabeledField(title: "What you implemented", text: $implemented)
            LabeledField(title: "Difficulties", text: $difficulties, axis: .vertical)
            LabeledField(title: "Next study step", text: $nextStudy)
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Save") {
                draft.trackName = trackName
                draft.topicName = topicName
                draft.trackID = model.tracks.first(where: { $0.name == trackName })?.id
                draft.learned = learned
                draft.implemented = implemented
                draft.confidence = confidence
                draft.challenges = [difficulties, implemented.isEmpty ? "" : "Implemented: \(implemented)", nextStudy.isEmpty ? "" : "Next: \(nextStudy)"]
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .joined(separator: "\n")
                onSave(draft)
                dismiss()
            }
        }
        .onAppear {
            learned = draft.learned
            implemented = draft.implemented
            difficulties = draft.challenges
            confidence = draft.confidence ?? 3
            trackName = draft.trackName
            topicName = draft.topicName
            if trackName.isEmpty { trackName = independentStudyTrackName }
        }
    }
}