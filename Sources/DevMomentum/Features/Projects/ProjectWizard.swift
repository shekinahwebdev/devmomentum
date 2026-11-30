import SwiftUI
import AppKit
import UniformTypeIdentifiers
import DevMomentumCore

struct ProjectWizard: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    @State var project: EngineeringProject
    var mode: ProjectDraft.Mode
    var onSave: (EngineeringProject) -> Void
    @State private var step = 0
    @State private var technologies = ""
    @State private var repository = ""
    @State private var milestone = ""
    @State private var milestoneDone = false
    @State private var milestonePriority: ProjectPriority = .medium
    @State private var showImporter = false

    init(draft: ProjectDraft, onSave: @escaping (EngineeringProject) -> Void) {
        _project = State(initialValue: draft.project)
        self.mode = draft.mode
        self.onSave = onSave
        _technologies = State(initialValue: draft.project.technologies.joined(separator: ", "))
    }

    var body: some View {
        FlowSheet(title: title) {
            Text(stepTitle).font(.headline)
            Text("Step \(step + 1) of 4. Repositories, milestones, and the deadline can be left blank.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            switch step {
            case 0: identity
            case 1: planning
            case 2: repositories
            default: review
            }
        } footer: {
            if step > 0 { DMSecondaryButton(title: "Back") { step -= 1 } }
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            if step == 2 { DMSecondaryButton(title: "Skip") { step = 3 } }
            DMPrimaryButton(title: step == 3 ? (mode == .edit ? "Save Project" : "Create Project") : "Continue") {
                if step == 3 { save() } else { step += 1 }
            }
            .disabled(step == 0 && project.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .keyboardShortcut(.defaultAction)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result, url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }
            if let data = try? Data(contentsOf: url) { project.logoPNG = model.resizedLogo(data) }
        }
    }

    private var title: String {
        switch mode {
        case .create: return "Create New Project"
        case .existing: return "Add Existing Project"
        case .edit: return "Edit Project"
        }
    }

    private var stepTitle: String {
        switch step {
        case 0: return "Project identity"
        case 1: return "Planning"
        case 2: return "Repositories and milestones"
        default: return "Review"
        }
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 14) {
            LabeledField(title: "Project name", text: $project.name)
            LabeledField(title: "Description", text: $project.summary, axis: .vertical)
            HStack(spacing: 12) {
                ProjectLogo(project: project, size: 56)
                DMSecondaryButton(title: "Choose logo") { showImporter = true }
                DMSecondaryButton(title: "Remove logo") { project.logoPNG = nil }
            }
            Picker("Category", selection: $project.category) {
                ForEach(ProjectCategory.allCases) { Text($0.title).tag($0) }
            }
            LabeledField(title: "Technologies, separated by commas", text: $technologies)
        }
    }

    private var planning: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Status", selection: $project.status) {
                ForEach(ProjectStatus.allCases) { Text($0.title).tag($0) }
            }
            Picker("Priority", selection: $project.priority) {
                ForEach(ProjectPriority.allCases) { Text($0.title).tag($0) }
            }
            DayField(title: "Start date", day: $project.start)
            OptionalDayField(title: "Deadline", day: $project.deadline)
            Stepper("Weekly development target: \(project.weeklyActivityTarget)", value: $project.weeklyActivityTarget, in: 0...21)
            if mode == .existing {
                Text("Current progress is the percentage you record. It is not verified from GitHub. If you add milestones, the project fraction follows those milestones instead.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                Stepper("Current progress: \(Int((project.explicitProgress * 100).rounded()))%", value: $project.explicitProgress, in: 0...1, step: 0.05)
            } else if project.milestones.isEmpty {
                Stepper("Explicit progress: \(Int((project.explicitProgress * 100).rounded()))%", value: $project.explicitProgress, in: 0...1, step: 0.05)
            }
        }
    }

    private var repositories: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(mode == .existing
                 ? "Link repositories you already use, or leave this empty. DevMomentum does not clone them."
                 : "Link GitHub repositories and a local folder. DevMomentum does not clone or download source code.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            HStack {
                TextField("owner/repository or GitHub URL", text: $repository).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add") {
                    project.repositories = RepositoryName.adding(repository, to: project.repositories)
                    repository = ""
                }
            }
            ForEach(project.repositories, id: \.self) { name in
                HStack {
                    Text(name)
                    if let owner = RepositoryName.owner(of: name, in: model.projects.filter { $0.id != project.id }) {
                        Text("Already linked to \(owner)").font(.caption).foregroundStyle(colors.warning)
                    }
                    Spacer()
                    Button("Remove") { project.repositories.removeAll { $0 == name } }
                        .buttonStyle(.plain)
                        .foregroundStyle(colors.accentText)
                }
            }
            HStack {
                Text(project.localDirectory.isEmpty ? "No local folder" : project.localDirectory)
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                    .lineLimit(1)
                Spacer()
                DMSecondaryButton(title: "Choose folder") { chooseFolder() }
            }
            HStack {
                TextField("Milestone", text: $milestone).textFieldStyle(.roundedBorder)
                if mode == .existing {
                    Toggle("Already complete", isOn: $milestoneDone)
                        .toggleStyle(.checkbox)
                }
                Picker("Priority", selection: $milestonePriority) {
                    ForEach(ProjectPriority.allCases) { Text($0.title).tag($0) }
                }
                .frame(maxWidth: 140)
                DMSecondaryButton(title: "Add milestone") { addMilestone(priority: milestonePriority) }
            }
            ForEach(project.milestones) { item in
                HStack {
                    Text(item.title)
                    Text(item.priority.title).font(.caption).foregroundStyle(colors.muted)
                    if item.isBaseline { Text("Previously completed").font(.caption).foregroundStyle(colors.muted) }
                    Spacer()
                    Button("Remove") { project.milestones.removeAll { $0.id == item.id } }
                        .buttonStyle(.plain)
                        .foregroundStyle(colors.accentText)
                }
            }
            Text("A previously completed milestone is part of this project’s progress and is not added to the December or annual challenge.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 10) {
            summaryRow("Name", project.name)
            summaryRow("Status", project.status.title)
            summaryRow("Start", project.start.raw)
            summaryRow("Deadline", project.deadline?.raw ?? "None")
            summaryRow("Repositories", project.repositories.isEmpty ? "None" : project.repositories.joined(separator: ", "))
            summaryRow("Milestones", project.milestones.isEmpty ? "None" : "\(project.milestones.filter(\.isComplete).count) complete of \(project.milestones.count)")
            summaryRow("Progress", "\(Int((ProjectMath.fraction(project) * 100).rounded()))%")
            if project.origin == .existing {
                Text("The percentage and previously completed milestones are manually recorded. They are separate from verified GitHub activity.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
            Toggle("Project reminders", isOn: $project.reminder.enabled)
            Stepper("Inactivity after \(project.reminder.inactiveAfterDays) days", value: $project.reminder.inactiveAfterDays, in: 1...30)
            Stepper("Deadline lead \(project.reminder.deadlineLeadDays) days", value: $project.reminder.deadlineLeadDays, in: 0...30)
        }
    }

    private func summaryRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(colors.textSecondary).frame(width: 120, alignment: .leading)
            Text(value)
        }
        .font(.subheadline)
    }

    private func addMilestone(priority: ProjectPriority) {
        let title = milestone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let baseline = mode == .existing && milestoneDone
        project.milestones.append(ProjectMilestone(title: title, isComplete: baseline, priority: priority, isBaseline: baseline))
        milestone = ""
        milestoneDone = false
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select project folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        project.localDirectory = url.path
    }

    private func save() {
        project.name = project.name.trimmingCharacters(in: .whitespacesAndNewlines)
        project.technologies = TechnologyList.parse(technologies)
        project.repositories = project.repositories.compactMap(RepositoryName.normalized)
        onSave(project)
        dismiss()
    }
}
