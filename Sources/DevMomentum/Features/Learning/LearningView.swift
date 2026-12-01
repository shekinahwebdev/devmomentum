import SwiftUI
import DevMomentumCore

private enum LearningRoute: Equatable {
    case home
    case track(UUID)
    case topic(trackID: UUID, topicID: UUID)
    case history
}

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
    @State private var route = LearningRoute.home
    @State private var editingSession: StudySession?

    var body: some View {
        Group {
            switch route {
            case .home:
                ScrollView {
                    LearningHomeView(
                        onOpenTopic: { trackID, topicID in route = .topic(trackID: trackID, topicID: topicID) },
                        onOpenTrack: { route = .track($0) },
                        onOpenHistory: { route = .history },
                        onFocus: { sheet = .focus },
                        onCreateTrack: { sheet = .create },
                        onAddExistingJourney: { sheet = .existing },
                        onBrowseTemplates: { sheet = .templates },
                        onImportCurriculum: { sheet = .importCurriculum },
                        onLogSession: { sheet = .logSession },
                        onEditSession: { editingSession = $0 }
                    )
                    .padding(28)
                    .frame(maxWidth: 1180, alignment: .leading)
                }
            case .track(let id):
                if let track = model.tracks.first(where: { $0.id == id }) {
                    LearningWorkspace(
                        track: track,
                        onBack: { route = .home },
                        onFocus: { sheet = .focus },
                        onOpenTopic: { topicID in route = .topic(trackID: id, topicID: topicID) },
                        onDelete: { model.deleteTrack(id, mode: .archive); route = .home }
                    )
                } else {
                    DMEmptyState(title: "Track not found", message: "It may have been archived or deleted.", showsMark: true)
                }
            case .topic(let trackID, let topicID):
                TopicStudyWorkspace(
                    trackID: trackID,
                    topicID: topicID,
                    onBack: { route = .home },
                    onSelectTopic: { t, topic in route = .topic(trackID: t, topicID: topic) },
                    onFocus: { sheet = .focus }
                )
            case .history:
                LearningHistoryView(onBack: { route = .home })
            }
        }
        .background(colors.background)
        .sheet(item: $editingSession) { session in
            SessionEditorSheet(session: session) { model.updateSession($0) }
        }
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
    }
}