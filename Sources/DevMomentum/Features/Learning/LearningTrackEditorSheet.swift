import SwiftUI
import DevMomentumCore

struct LearningTrackEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    @State private var draft: LearningTrack

    var onSave: (LearningTrack) -> Void

    init(track: LearningTrack, onSave: @escaping (LearningTrack) -> Void) {
        _draft = State(initialValue: track)
        self.onSave = onSave
    }

    var body: some View {
        FlowSheet(title: "Edit learning track") {
            LabeledField(title: "Track name", text: $draft.name)
            LabeledField(title: "Description", text: $draft.summary, axis: .vertical)
            DayField(title: "Start date", day: $draft.start)
            OptionalDayField(title: "Target completion", day: $draft.targetEnd)
            Picker("Status", selection: $draft.status) {
                ForEach(LearningTrackStatus.allCases) { Text($0.title).tag($0) }
            }
            Stepper("Daily session target: \(draft.dailySessionTarget)", value: $draft.dailySessionTarget, in: 0...10)
            Stepper("Weekly sessions: \(draft.weeklySessionTarget)", value: $draft.weeklySessionTarget, in: 0...21)
            Stepper("Weekly hours: \(draft.weeklyHourTarget, format: .number.precision(.fractionLength(0...1)))", value: $draft.weeklyHourTarget, in: 0...80, step: 0.5)
            Stepper("Daily session target: \(draft.dailySessionTarget)", value: $draft.dailySessionTarget, in: 0...5)
            Stepper("Previously recorded hours: \(Int(draft.baselineHours))", value: $draft.baselineHours, in: 0...5000, step: 0.5)
            Toggle("Primary focus", isOn: $draft.isPrimaryFocus)
            if let topic = draft.topics.first(where: { $0.id == draft.currentTopicID }) {
                Text("Current topic: \(topic.name)").font(.caption).foregroundStyle(colors.muted)
            }
            associatedProjects
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Save") {
                if draft.isPrimaryFocus {
                    model.setPrimaryFocus(trackID: draft.id)
                }
                onSave(draft)
                dismiss()
            }
            .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var associatedProjects: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Associated projects").font(.subheadline.weight(.semibold))
            if model.projects.isEmpty {
                Text("No projects yet. Create one from the Projects workspace.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            } else {
                ForEach(model.projects) { project in
                    Toggle(project.name, isOn: binding(for: project.id))
                }
            }
        }
    }

    private func binding(for projectID: UUID) -> Binding<Bool> {
        Binding(
            get: { draft.associatedProjectIDs.contains(projectID) },
            set: { enabled in
                if enabled {
                    if !draft.associatedProjectIDs.contains(projectID) {
                        draft.associatedProjectIDs.append(projectID)
                    }
                } else {
                    draft.associatedProjectIDs.removeAll { $0 == projectID }
                }
            }
        )
    }
}