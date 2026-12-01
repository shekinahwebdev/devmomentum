import SwiftUI
import DevMomentumCore

struct LearningTrackCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    let track: LearningTrack
    var onOpen: (UUID) -> Void
    var onOpenTopic: (UUID, UUID) -> Void
    var onFocus: () -> Void
    @State private var editor: LearningTrack?
    @State private var deleteMode: TrackDeletionMode?
    @State private var confirmDelete = false

    var body: some View {
        let current = model.tracks.first { $0.id == track.id } ?? track
        let topic = LearningMath.currentTopic(current)
        let hours = LearningMath.hours(model.sessions.filter { $0.trackName == current.name && $0.state == .completed })
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: "book.closed").foregroundStyle(colors.accentText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(current.name).font(.headline).lineLimit(2)
                    Text(current.status.title).font(.caption2).foregroundStyle(colors.muted)
                }
                Spacer()
                Menu {
                    Button("Open learning track") { onOpen(current.id) }
                    Button("Continue learning") {
                        if let topic { onOpenTopic(current.id, topic.id) } else { onOpen(current.id) }
                    }
                    Button("Edit track") { editor = current }
                    Button("Set as primary focus") { model.setPrimaryFocus(trackID: current.id) }
                    Divider()
                    Button("Pause track") { model.updateTrackStatus(current.id, status: .paused) }
                    Button("Mark upcoming") { model.updateTrackStatus(current.id, status: .upcoming) }
                    Button("Archive track") { model.deleteTrack(current.id, mode: .archive) }
                    Divider()
                    Button("Delete track…", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(colors.textSecondary)
                }
                .menuStyle(.borderlessButton)
            }
            Text(topic?.name ?? "No current topic")
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
                .lineLimit(1)
            Text("\(Int((LearningMath.curriculumFraction(current) * 100).rounded()))% · \(String(format: "%.1f", hours)) h")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(colors.muted)
            DMFractionBar(fraction: LearningMath.curriculumFraction(current))
            HStack {
                DMSecondaryButton(title: "Open") { onOpen(current.id) }
                DMPrimaryButton(title: "Continue") {
                    if let topic { onOpenTopic(current.id, topic.id) } else { onOpen(current.id) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .sheet(item: $editor) { track in
            LearningTrackEditorSheet(track: track) { model.upsert(track: $0) }
        }
        .confirmationDialog("Delete \(current.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Archive instead", role: .cancel) { model.deleteTrack(current.id, mode: .archive) }
            Button("Delete track, keep sessions") { model.deleteTrack(current.id, mode: .deleteKeepSessions) }
            Button("Delete track and sessions", role: .destructive) { model.deleteTrack(current.id, mode: .deleteAll) }
        } message: {
            if let summary = model.trackDeletionSummary(current.id) {
                Text("\(summary.topicCount) topics · \(summary.sessionCount) sessions · \(summary.exerciseCount) exercises.")
            }
        }
    }
}