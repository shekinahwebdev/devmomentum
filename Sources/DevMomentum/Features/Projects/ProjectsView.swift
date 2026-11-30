import SwiftUI
import AppKit
import DevMomentumCore

struct ProjectDraft: Identifiable {
    enum Mode { case create, existing, edit }
    var id = UUID()
    var mode: Mode
    var project: EngineeringProject
}

struct ProjectsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var draft: ProjectDraft?
    @State private var showImport = false
    @State private var query = ""
    @State private var statusFilter: ProjectStatus?
    @State private var categoryFilter: ProjectCategory?
    @State private var useList = false
    @State private var selectedID: UUID?
    @State private var pendingDelete: UUID?

    var body: some View {
        Group {
            if let project = model.projects.first(where: { $0.id == selectedID }) {
                ProjectWorkspace(project: project, onBack: { selectedID = nil }, onEdit: { draft = ProjectDraft(mode: .edit, project: project) }, onDelete: { pendingDelete = project.id })
            } else {
                portfolio
            }
        }
        .background(colors.background)
        .sheet(item: $draft) { item in
            ProjectWizard(draft: item) { project in
                let directory = project.localDirectory
                model.upsert(project: project)
                if !directory.isEmpty {
                    model.addRepository(path: directory)
                    let path = URL(fileURLWithPath: directory).standardizedFileURL.path
                    model.linkRepository(path: path, projectID: project.id, trackID: nil)
                }
            }
        }
        .sheet(isPresented: $showImport) {
            ProjectImportSheet { project in
                model.upsert(project: project)
            }
        }
        .confirmationDialog("Delete this project?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete project", role: .destructive) {
                if let pendingDelete { model.deleteProject(pendingDelete) }
                pendingDelete = nil
                selectedID = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("The project, its milestones, and its recorded activity are removed from this Mac. Linked GitHub repositories are not deleted.")
        }
    }

    private var portfolio: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    DMPageHeader(title: "Projects", message: "Track products you are starting, repositories you already have, and work that is already underway.")
                    Spacer()
                    Menu {
                        Button("Create New Project") { draft = ProjectDraft(mode: .create, project: EngineeringProject(name: "", start: model.localToday, origin: .created)) }
                        Button("Import from GitHub") { showImport = true }
                        Button("Add Existing Project") { draft = ProjectDraft(mode: .existing, project: EngineeringProject(name: "", start: model.localToday, status: .inProgress, origin: .existing)) }
                    } label: {
                        Text("Add Project")
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(colors.onAccent)
                            .background(colors.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                summary
                filters
                if filtered.isEmpty {
                    DMEmptyState(
                        title: model.projects.isEmpty ? "Bring a product into the workspace." : "No projects match these filters.",
                        message: model.projects.isEmpty ? "Create a new project, import GitHub repositories, or register work that is already in progress." : "Clear the search or filters to see the rest of the portfolio.",
                        showsMark: model.projects.isEmpty
                    )
                } else if useList {
                    VStack(spacing: 10) { ForEach(filtered) { projectCard($0) } }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                        ForEach(filtered) { projectCard($0) }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 1180, alignment: .leading)
        }
    }

    private var summary: some View {
        HStack(spacing: 18) {
            DMStat(title: "Active", value: "\(model.projects.filter { $0.status == .inProgress }.count)")
            DMStat(title: "Completed", value: "\(model.projects.filter { $0.status == .completed }.count)")
            DMStat(title: "Upcoming deadlines", value: "\(upcomingDeadlines)")
            DMStat(title: "Milestones done", value: "\(model.projects.flatMap(\.milestones).filter(\.isComplete).count)")
        }
    }

    private var filters: some View {
        HStack(spacing: 10) {
            TextField("Search projects", text: $query)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
            Picker("Status", selection: $statusFilter) {
                Text("All statuses").tag(Optional<ProjectStatus>.none)
                ForEach(ProjectStatus.allCases) { Text($0.title).tag(Optional($0)) }
            }
            .frame(maxWidth: 180)
            Picker("Category", selection: $categoryFilter) {
                Text("All categories").tag(Optional<ProjectCategory>.none)
                ForEach(ProjectCategory.allCases) { Text($0.title).tag(Optional($0)) }
            }
            .frame(maxWidth: 200)
            Spacer()
            Picker("Layout", selection: $useList) {
                Text("Grid").tag(false)
                Text("List").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(width: 140)
        }
    }

    private var filtered: [EngineeringProject] {
        model.projects.filter { project in
            if let statusFilter, project.status != statusFilter { return false }
            if let categoryFilter, project.category != categoryFilter { return false }
            let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !needle.isEmpty else { return true }
            return project.name.lowercased().contains(needle)
                || project.summary.lowercased().contains(needle)
                || project.technologies.joined(separator: " ").lowercased().contains(needle)
        }
    }

    private var upcomingDeadlines: Int {
        model.projects.filter { project in
            guard let deadline = project.deadline else { return false }
            return deadline >= model.localToday && project.status != .completed && project.status != .archived
        }.count
    }

    private func projectCard(_ project: EngineeringProject) -> some View {
        Button { selectedID = project.id } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    ProjectLogo(project: project, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(project.name).font(.headline).foregroundStyle(colors.text).lineLimit(1)
                        Text(project.summary.isEmpty ? project.category.title : project.summary)
                            .font(.caption)
                            .foregroundStyle(colors.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(project.status.title).font(.caption.weight(.semibold)).foregroundStyle(colors.accentText)
                        if project.origin != .created {
                            Text(project.origin == .imported ? "Imported" : "Existing")
                                .font(.caption2)
                                .foregroundStyle(colors.muted)
                        }
                    }
                }
                DMFractionBar(fraction: ProjectMath.fraction(project))
                HStack {
                    Text("\(Int((ProjectMath.fraction(project) * 100).rounded()))%")
                    Text(deadlineLabel(project))
                    Spacer()
                    Text("\(ProjectMath.weeklyCount(project, today: model.localToday, calendar: .current))/\(project.weeklyActivityTarget) this week")
                }
                .font(.caption)
                .foregroundStyle(colors.muted)
                .monospacedDigit()
                if !project.technologies.isEmpty {
                    Text(project.technologies.joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(colors.textSecondary)
                        .lineLimit(1)
                }
                if !project.repositories.isEmpty {
                    Text(project.repositories.joined(separator: "  "))
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                        .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(project.name), \(project.status.title)")
    }

    private func deadlineLabel(_ project: EngineeringProject) -> String {
        guard let deadline = project.deadline else { return "No deadline" }
        switch DeadlineCalculator.status(deadline: deadline, today: model.localToday, calendar: .current) {
        case .upcoming(let days): return days == 1 ? "Due tomorrow" : "Due in \(days) days"
        case .dueToday: return "Due today"
        case .overdue(let days): return "\(days) days overdue"
        case nil: return deadline.raw
        }
    }
}

struct ProjectLogo: View {
    @Environment(\.dmColors) private var colors
    var project: EngineeringProject
    var size: CGFloat

    var body: some View {
        Group {
            if let data = project.logoPNG, let image = NSImage(data: data) {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Text(String(project.name.prefix(1)).uppercased())
                    .font(.headline)
                    .foregroundStyle(colors.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(colors.elevated)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size > 50 ? 16 : 10, style: .continuous))
        .accessibilityLabel(project.logoPNG == nil ? "No logo" : "Project logo")
    }
}
