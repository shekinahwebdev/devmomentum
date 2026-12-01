import SwiftUI
import DevMomentumCore

struct LogActivitySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @State private var mode: ActivityMode = .project
    @State private var kind: ProjectWorkKind = .development
    @State private var projectID: UUID?
    @State private var track = "Independent study"
    @State private var topic = ""
    @State private var note = ""
    @State private var minutes = 25
    @State private var message = ""

    enum ActivityMode: String, CaseIterable, Identifiable {
        case project, learning
        var id: String { rawValue }
        var title: String {
            switch self {
            case .project: return "Project activity"
            case .learning: return "Learning session"
            }
        }
    }

    var body: some View {
        FlowSheet(title: "Log activity") {
            Picker("Activity", selection: $mode) {
                ForEach(ActivityMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if mode == .project {
                Picker("Work type", selection: $kind) {
                    ForEach(ProjectWorkKind.allCases) { Text($0.title).tag($0) }
                }
                Picker("Project", selection: $projectID) {
                    Text("Choose a project").tag(UUID?.none)
                    ForEach(model.projects.filter { $0.status != .archived }) { project in
                        Text(project.name).tag(Optional(project.id))
                    }
                }
                LabeledField(title: "What did you do?", text: $note, axis: .vertical)
            } else {
                Picker("Learning track", selection: $track) {
                    Text("Independent study").tag("Independent study")
                    ForEach(model.tracks) { Text($0.name).tag($0.name) }
                }
                if let current = model.tracks.first(where: { $0.name == track }) {
                    Picker("Topic", selection: $topic) {
                        Text("No specific topic").tag("")
                        ForEach(current.topics) { Text($0.name).tag($0.name) }
                    }
                }
                Stepper("Duration: \(minutes) minutes", value: $minutes, in: 1...480)
                LabeledField(title: "What you learned", text: $note, axis: .vertical)
            }
            if !message.isEmpty {
                Text(message).font(.caption).foregroundStyle(colors.warning)
            }
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Save") { save() }
        }
    }

    private func save() {
        if mode == .project {
            guard let projectID else {
                message = "Choose a project for this activity."
                return
            }
            let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else {
                message = "Describe the activity before saving."
                return
            }
            model.recordActivity(projectID: projectID, note: cleaned, kind: kind)
            dismiss()
        } else {
            let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let saved = model.recordManualSession(
                track: track,
                topic: topic,
                minutes: minutes,
                learned: cleaned,
                challenges: "",
                on: model.localToday
            )
            if saved {
                dismiss()
            } else {
                message = "A session with the same track, topic, date, duration, and note is already saved."
            }
        }
    }
}

struct TodaysGoalsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @State private var editor: EngineeringGoal?

    private var todaysGoals: [EngineeringGoal] {
        model.goals.filter { goal in
            GoalCalendar.isActiveToday(goal, today: model.localToday)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Today's goals")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.textSecondary)
            }
            if todaysGoals.isEmpty {
                DMEmptyState(
                    title: "No goals for today",
                    message: "Add a goal with a start date on or before today.",
                    showsMark: true
                )
                DMPrimaryButton(title: "Create goal") {
                    editor = EngineeringGoal(name: "", metric: .custom, target: 1, start: model.localToday, tracking: .manual)
                }
            } else {
                ForEach(todaysGoals) { goal in
                    goalRow(goal)
                }
            }
        }
        .padding(28)
        .frame(width: 520)
        .dmScreen()
        .sheet(item: $editor) { goal in
            GoalEditor(goal: goal) { model.upsert(goal: $0) }
        }
    }

    private func goalRow(_ goal: EngineeringGoal) -> some View {
        let readout = model.goalReadout(goal)
        return VStack(alignment: .leading, spacing: 8) {
            Text(goal.name).font(.headline)
            Text(goal.end.map { "Due \($0.raw)" } ?? "Open deadline")
                .font(.caption)
                .foregroundStyle(colors.muted)
            switch readout {
            case .scheduled(let start):
                Text("Starts \(start.raw).")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
            case .unavailable(let message):
                Text(message)
                    .font(.caption)
                    .foregroundStyle(colors.warning)
            case .tracked(let current, let fraction, let complete):
                DMFractionBar(fraction: min(fraction, 1))
                Text("\(format(current)) of \(format(goal.target)) \(goal.unit)")
                    .font(.caption)
                    .monospacedDigit()
                if goal.tracking == .manual {
                    DMSecondaryButton(title: complete ? "Marked complete" : "Add progress") {
                        var copy = goal
                        if complete { return }
                        copy.manualProgress += 1
                        model.upsert(goal: copy)
                    }
                    .disabled(complete)
                } else {
                    Text(complete ? "Complete" : "Tracked automatically")
                        .font(.caption)
                        .foregroundStyle(complete ? colors.accentText : colors.textSecondary)
                }
            }
        }
        .padding(14)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
