import SwiftUI
import DevMomentumCore

enum LearningSheet: Identifiable {
    case create
    case existing
    case templates
    case importCurriculum
    case logSession
    case focus

    var id: String {
        switch self {
        case .create: return "create"
        case .existing: return "existing"
        case .templates: return "templates"
        case .importCurriculum: return "import"
        case .logSession: return "log"
        case .focus: return "focus"
        }
    }
}

struct LearningView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var sheet: LearningSheet?
    @State private var selectedID: UUID?
    @State private var pendingDelete: UUID?

    var body: some View {
        Group {
            if let track = model.tracks.first(where: { $0.id == selectedID }) {
                LearningWorkspace(track: track, onBack: { selectedID = nil }, onFocus: { sheet = .focus }, onDelete: { pendingDelete = track.id })
            } else {
                home
            }
        }
        .background(colors.background)
        .sheet(item: $sheet) { item in
            switch item {
            case .create:
                LearningJourneySheet(existing: false) { model.upsert(track: $0) }
            case .existing:
                LearningJourneySheet(existing: true) { model.upsert(track: $0) }
            case .templates:
                TemplateLibrary { model.addLearningTemplate($0) }
            case .importCurriculum:
                CurriculumImportSheet { model.upsert(track: $0) }
            case .logSession:
                LogSessionSheet()
            case .focus:
                FocusSessionSheet()
            }
        }
        .confirmationDialog("Delete this learning track?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete track", role: .destructive) {
                if let pendingDelete { model.deleteTrack(pendingDelete) }
                pendingDelete = nil
                selectedID = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("The curriculum is removed from this Mac. Completed study sessions stay in the history.")
        }
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    DMPageHeader(title: "Learning", message: "Continue a journey you have already started, or build a new curriculum.")
                    Spacer()
                    VStack(alignment: .trailing, spacing: 8) {
                        Menu {
                            Button("Create New Track") { sheet = .create }
                            Button("Add Existing Learning Journey") { sheet = .existing }
                            Button("Browse Templates") { sheet = .templates }
                            Button("Import Curriculum") { sheet = .importCurriculum }
                        } label: {
                            Text("Add Learning Track")
                                .font(.body.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(colors.onAccent)
                                .background(colors.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        DMSecondaryButton(title: "Log Study Session") { sheet = .logSession }
                        DMSecondaryButton(title: model.activeSession == nil ? "Start Focus Session" : "Open Focus Session") { sheet = .focus }
                    }
                }
                summary
                continueSection
                if model.tracks.isEmpty {
                    DMEmptyState(title: "No learning tracks yet", message: "Create a track, register a subject you already study, browse a template, or paste a roadmap.", showsMark: true)
                } else {
                    sectionTitle("Active tracks")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                        ForEach(model.tracks) { trackCard($0) }
                    }
                    sectionTitle("Upcoming milestones")
                    upcoming
                    sectionTitle("Recent study sessions")
                    recent
                }
            }
            .padding(28)
            .frame(maxWidth: 1180, alignment: .leading)
        }
    }

    private var summary: some View {
        let completed = model.sessions.filter { $0.state == .completed }
        let baseline = model.tracks.reduce(0.0) { $0 + $1.baselineHours }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                DMStat(title: "Recorded hours", value: String(format: "%.1f", LearningMath.hours(completed)))
                DMStat(title: "Baseline hours", value: String(format: "%.1f", baseline))
                DMStat(title: "Sessions", value: "\(completed.count)")
                DMStat(title: "Tracks", value: "\(model.tracks.count)")
                DMStat(title: "This week", value: "\(model.sessionsCompletedThisWeek)")
            }
            Text("Recorded hours come from study sessions. Baseline hours are what you entered for work done before those sessions, and they are not added to the recorded total.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
    }

    private var continueSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Continue learning")
            if let session = model.activeSession {
                DMCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(session.trackName).font(.headline)
                        Text(session.topicName.isEmpty ? "Focus session in progress" : session.topicName)
                            .foregroundStyle(colors.textSecondary)
                        DMSecondaryButton(title: "Open focus session") { sheet = .focus }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if let track = model.tracks.first(where: { LearningMath.currentTopic($0) != nil }) ?? model.tracks.first {
                Button { selectedID = track.id } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.name).font(.headline).foregroundStyle(colors.text)
                            Text(LearningMath.currentTopic(track)?.name ?? "Open the curriculum")
                                .foregroundStyle(colors.textSecondary)
                        }
                        Spacer()
                        Text("Continue")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(colors.accentText)
                    }
                    .padding(16)
                    .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var upcoming: some View {
        let items = model.tracks.flatMap { track in track.milestones.filter { !$0.isComplete }.map { (track, $0) } }
        return VStack(alignment: .leading, spacing: 8) {
            if items.isEmpty { Text("No open milestones.").foregroundStyle(colors.muted) }
            ForEach(items.prefix(4), id: \.1.id) { track, milestone in
                Text("\(track.name) · \(milestone.title)")
                    .font(.subheadline)
            }
        }
    }

    private var recent: some View {
        let sessions = model.sessions.filter { $0.state == .completed }.sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
        return VStack(alignment: .leading, spacing: 8) {
            if sessions.isEmpty { Text("No completed sessions yet.").foregroundStyle(colors.muted) }
            ForEach(sessions.prefix(5)) { session in
                Text("\(session.endedAt?.formatted(date: .abbreviated, time: .omitted) ?? "") · \(session.trackName) · \(session.topicName.isEmpty ? "Study" : session.topicName)")
                    .font(.subheadline)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.title3.weight(.semibold))
    }

    private func trackCard(_ track: LearningTrack) -> some View {
        let topic = LearningMath.currentTopic(track)?.name ?? "No current topic"
        let hours = LearningMath.hours(model.sessions.filter { $0.trackName == track.name && $0.state == .completed })
        return Button { selectedID = track.id } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "book.closed").foregroundStyle(colors.accentText)
                    Text(track.name).font(.headline).foregroundStyle(colors.text).lineLimit(1)
                    Spacer()
                    if track.origin != .created {
                        Text(originLabel(track.origin)).font(.caption2).foregroundStyle(colors.muted)
                    }
                }
                Text(topic).font(.subheadline).foregroundStyle(colors.textSecondary).lineLimit(1)
                Text("\(Int((LearningMath.curriculumFraction(track) * 100).rounded()))% of topics · \(String(format: "%.1f", hours)) recorded h")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                    .monospacedDigit()
                DMFractionBar(fraction: LearningMath.curriculumFraction(track))
                Text(LearningMath.upcomingMilestone(track)?.title ?? "No open milestone")
                    .font(.caption2)
                    .foregroundStyle(colors.muted)
                    .lineLimit(1)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func originLabel(_ origin: LearningOrigin) -> String {
        switch origin {
        case .created: return "New"
        case .existing: return "Existing"
        case .template: return "Template"
        case .imported: return "Imported"
        }
    }
}
