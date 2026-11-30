import SwiftUI
import DevMomentumCore

struct ProjectWorkspace: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    var project: EngineeringProject
    var onBack: () -> Void
    var onEdit: () -> Void
    var onDelete: () -> Void
    @State private var tab = "Overview"
    @State private var note = ""
    @State private var kind: ProjectWorkKind = .development
    @State private var newMilestone = ""
    @State private var repository = ""

    var body: some View {
        let current = model.projects.first { $0.id == project.id } ?? project
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Button("Projects", action: onBack)
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
                header(current)
                Picker("Section", selection: $tab) {
                    ForEach(["Overview", "Milestones", "Repositories", "Activity", "Settings"], id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.segmented)
                switch tab {
                case "Milestones": milestones(current)
                case "Repositories": repositories(current)
                case "Activity": activity(current)
                case "Settings": settings(current)
                default: overview(current)
                }
            }
            .padding(28)
            .frame(maxWidth: 980, alignment: .leading)
        }
    }

    private func header(_ project: EngineeringProject) -> some View {
        HStack(alignment: .top, spacing: 16) {
            ProjectLogo(project: project, size: 72)
            VStack(alignment: .leading, spacing: 6) {
                Text(project.name).font(.system(size: 32, weight: .semibold))
                Text(project.summary.isEmpty ? "No description yet." : project.summary)
                    .foregroundStyle(colors.textSecondary)
                Text("\(project.status.title) · \(project.priority.title) · Started \(project.start.raw)")
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
            }
            Spacer()
            DMSecondaryButton(title: "Edit", action: onEdit)
        }
    }

    private func overview(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                DMStat(title: "Progress", value: "\(Int((ProjectMath.fraction(project) * 100).rounded()))%")
                DMStat(title: "Stage", value: project.status.title)
                DMStat(title: "This week", value: "\(ProjectMath.weeklyCount(project, today: model.localToday, calendar: .current))/\(project.weeklyActivityTarget)")
            }
            DMFractionBar(fraction: ProjectMath.fraction(project))
            Text(project.milestones.isEmpty
                 ? "Progress is the percentage you recorded. It is not verified from GitHub."
                 : "Progress is the share of milestones marked complete. Commits do not change it.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            labeled("Deadline", project.deadline?.raw ?? "None")
            labeled("Next milestone", ProjectMath.nextMilestone(project)?.title ?? "None")
            Text("Recent activity").font(.headline)
            if project.activity.isEmpty {
                Text("No development work has been recorded.").foregroundStyle(colors.muted)
            } else {
                ForEach(project.activity.sorted { $0.date > $1.date }.prefix(5)) { log in
                    Text("\(log.date.raw) · \(log.kind.title) · \(log.isBaseline ? "Baseline. " : "")\(log.note)")
                        .font(.subheadline)
                }
            }
            record(project)
        }
    }

    private func milestones(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("New milestone", text: $newMilestone).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add") {
                    let title = newMilestone.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, var copy = live(project) else { return }
                    copy.milestones.append(ProjectMilestone(title: title))
                    model.upsert(project: copy)
                    newMilestone = ""
                }
                .disabled(project.status == .archived)
            }
            group("Completed", project.milestones.filter(\.isComplete), project)
            group("In progress", project.milestones.filter { !$0.isComplete && $0.due != nil && $0.due! <= model.localToday }, project)
            group("Upcoming", project.milestones.filter { !$0.isComplete && ($0.due == nil || $0.due! > model.localToday) }, project)
        }
    }

    private func group(_ title: String, _ items: [ProjectMilestone], _ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            if items.isEmpty { Text("None").font(.caption).foregroundStyle(colors.muted) }
            ForEach(items) { milestone in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(milestone.title).font(.subheadline.weight(.semibold))
                        Text(milestoneCaption(milestone)).font(.caption).foregroundStyle(colors.muted)
                    }
                    Spacer()
                    Button("Up") { move(milestone, in: project, by: -1) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                    Button("Down") { move(milestone, in: project, by: 1) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                    Button("Delete") {
                        guard var copy = live(project) else { return }
                        copy.milestones.removeAll { $0.id == milestone.id }
                        model.upsert(project: copy)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
                    Toggle("Complete", isOn: Binding(
                        get: { model.projects.first { $0.id == project.id }?.milestones.first { $0.id == milestone.id }?.isComplete ?? false },
                        set: { value in
                            guard var copy = live(project), let index = copy.milestones.firstIndex(where: { $0.id == milestone.id }) else { return }
                            copy.milestones[index].isComplete = value
                            if value && !copy.milestones[index].isBaseline {
                                copy.milestones[index].completedOn = model.localToday
                            }
                            if !value {
                                copy.milestones[index].completedOn = nil
                                copy.milestones[index].isBaseline = false
                            }
                            model.upsert(project: copy)
                        }
                    ))
                    .labelsHidden()
                }
                .padding(12)
                .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private func repositories(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("owner/repository", text: $repository).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Link") {
                    guard var copy = live(project) else { return }
                    copy.repositories = RepositoryName.adding(repository, to: copy.repositories)
                    model.upsert(project: copy)
                    repository = ""
                }
            }
            if project.repositories.isEmpty {
                Text("No GitHub repositories are linked. A project can exist without one.").foregroundStyle(colors.muted)
            }
            ForEach(project.repositories, id: \.self) { name in
                let detail = project.repositoryDetails.first { $0.fullName == name }
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.headline)
                    Text(detail?.summary.isEmpty == false ? detail!.summary : "No stored description.")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                    Text(detail.map { "\($0.visibilityLabel) · \($0.language.isEmpty ? "Language not stored" : $0.language) · updated \($0.updated.isEmpty ? "unknown" : $0.updated)" } ?? "Metadata was not imported. Linking a name does not verify activity.")
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                    if let url = URL(string: detail?.htmlURL.isEmpty == false ? detail!.htmlURL : "https://github.com/\(name)") {
                        Link("Open on GitHub", destination: url).font(.caption).foregroundStyle(colors.accentText)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            let local = model.repositories.filter { $0.projectID == project.id }
            Text(project.localDirectory.isEmpty && local.isEmpty ? "No local folder." : "Local folder: \(project.localDirectory.isEmpty ? local.map(\.path).joined(separator: ", ") : project.localDirectory)")
                .font(.caption)
                .foregroundStyle(colors.muted)
            ForEach(local) { repository in
                if let snapshot = model.localSnapshots[repository.path] {
                    Text("\(snapshot.branch) · \(snapshot.subject)")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                    Text(snapshot.unpushed.map { "\($0) unpushed commits" } ?? "No upstream, so unpushed commits are unknown.")
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                }
            }
            sample(project)
        }
    }

    private func activity(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("GitHub events below come from the latest sync sample. Recorded work is what you enter here. They are not added together.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            record(project)
            ForEach(project.activity.sorted { $0.date > $1.date }) { log in
                Text("\(log.date.raw) · \(log.kind.title) · \(log.isBaseline ? "Baseline. " : "")\(log.note.isEmpty ? "Recorded work" : log.note)")
                    .font(.subheadline)
            }
            sample(project)
        }
    }

    private func settings(_ project: EngineeringProject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(project.reminder.enabled && project.status != .completed && project.status != .archived
                 ? "Inactivity reminder after \(project.reminder.inactiveAfterDays) days. Deadline reminder \(project.reminder.deadlineLeadDays) days before \(String(format: "%02d:%02d", project.reminder.hour, project.reminder.minute))."
                 : "Reminders are off for this status.")
                .foregroundStyle(colors.textSecondary)
            DMSecondaryButton(title: "Edit project", action: onEdit)
            DMSecondaryButton(title: "Change logo", action: onEdit)
            if project.status != .archived {
                DMSecondaryButton(title: "Archive project") { model.archiveProject(project.id) }
            }
            DMSecondaryButton(title: "Delete project", action: onDelete)
        }
    }

    private func record(_ project: EngineeringProject) -> some View {
        HStack {
            TextField("What did you work on?", text: $note).textFieldStyle(.roundedBorder)
            Picker("Kind", selection: $kind) {
                ForEach(ProjectWorkKind.allCases) { Text($0.title).tag($0) }
            }
            .frame(maxWidth: 160)
            DMSecondaryButton(title: "Record") {
                model.recordActivity(projectID: project.id, note: note, kind: kind)
                note = ""
            }
            .disabled(project.status == .archived || note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func sample(_ project: EngineeringProject) -> some View {
        let names = Set(project.repositories)
        let matches = model.activities.filter { names.contains($0.repositoryName) }
        return VStack(alignment: .leading, spacing: 4) {
            Text("Latest verified GitHub sample").font(.caption.weight(.semibold)).foregroundStyle(colors.muted)
            if matches.isEmpty {
                Text("No matching events in the latest sync sample. That is not this project’s progress.").font(.caption).foregroundStyle(colors.muted)
            } else {
                ForEach(matches.prefix(4)) { event in
                    Text("\(ActivityPrivacy.repositoryLabel(event, maskPrivate: model.preferences.maskPrivateDetails)) · \(ActivityPrivacy.detailLabel(event, maskPrivate: model.preferences.maskPrivateDetails))")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                }
            }
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(colors.textSecondary)
            Text(value)
        }
        .font(.subheadline)
    }

    private func milestoneCaption(_ milestone: ProjectMilestone) -> String {
        if milestone.isBaseline { return "Previously completed. Not counted in a challenge." }
        if milestone.isComplete { return "Completed \(milestone.completedOn?.raw ?? "on an unknown day")" }
        if let due = milestone.due { return "Due \(due.raw) · \(milestone.priority.title)" }
        return "\(milestone.priority.title) priority"
    }

    private func live(_ project: EngineeringProject) -> EngineeringProject? {
        model.projects.first { $0.id == project.id }
    }

    private func move(_ milestone: ProjectMilestone, in project: EngineeringProject, by offset: Int) {
        guard var copy = live(project),
              let index = copy.milestones.firstIndex(where: { $0.id == milestone.id }) else { return }
        let next = index + offset
        guard copy.milestones.indices.contains(next) else { return }
        copy.milestones.swapAt(index, next)
        model.upsert(project: copy)
    }
}
