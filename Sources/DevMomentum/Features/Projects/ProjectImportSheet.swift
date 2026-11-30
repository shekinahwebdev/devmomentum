import SwiftUI
import UniformTypeIdentifiers
import DevMomentumCore

struct ProjectImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    var onSave: (EngineeringProject) -> Void
    @State private var query = ""
    @State private var visibility = "All"
    @State private var language = "All"
    @State private var selected: Set<String> = []
    @State private var configuring = false
    @State private var name = ""
    @State private var summary = ""
    @State private var status: ProjectStatus = .inProgress
    @State private var progress = 0.0
    @State private var deadline: DateKey?
    @State private var weekly = 3
    @State private var completedMilestone = ""
    @State private var remainingMilestone = ""
    @State private var milestones: [ProjectMilestone] = []
    @State private var logo: Data?
    @State private var showImporter = false

    var body: some View {
        FlowSheet(title: configuring ? "Configure the product" : "Import from GitHub") {
            if configuring {
                configure
            } else {
                browser
            }
        } footer: {
            DMSecondaryButton(title: configuring ? "Back" : "Cancel") {
                if configuring { configuring = false } else { dismiss() }
            }
            Spacer()
            if configuring {
                DMPrimaryButton(title: "Create Project") { create() }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || chosen.isEmpty)
            } else {
                DMPrimaryButton(title: "Continue") {
                    name = chosen.first?.fullName.split(separator: "/").last.map(String.init) ?? ""
                    configuring = true
                }
                .disabled(chosen.isEmpty)
            }
        }
        .onAppear { model.loadRepositoryCatalog(reset: true) }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result, url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }
            if let data = try? Data(contentsOf: url) { logo = model.resizedLogo(data) }
        }
    }

    private var browser: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DevMomentum reads repositories this credential can already see. It does not request a broader scope, and it does not clone the code.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            if !model.repositoryNote.isEmpty {
                Text(model.repositoryNote).font(.caption).foregroundStyle(colors.textSecondary)
            }
            HStack {
                TextField("Search loaded repositories", text: $query).textFieldStyle(.roundedBorder)
                Picker("Visibility", selection: $visibility) {
                    Text("All").tag("All")
                    Text("Public").tag("Public")
                    Text("Private").tag("Private")
                }
                .frame(maxWidth: 140)
                Picker("Language", selection: $language) {
                    Text("All languages").tag("All")
                    ForEach(languages, id: \.self) { Text($0).tag($0) }
                }
                .frame(maxWidth: 180)
            }
            if model.repositoryLoading && model.repositoryCatalog.isEmpty {
                Text("Loading repositories…").foregroundStyle(colors.muted)
            }
            ForEach(filtered) { repo in
                repositoryRow(repo)
            }
            if filtered.isEmpty, !model.repositoryLoading {
                Text("No loaded repositories match these filters.").foregroundStyle(colors.muted)
            }
            HStack {
                if let remaining = model.repositoryRemaining {
                    Text("\(remaining) GitHub requests remaining").font(.caption).foregroundStyle(colors.muted)
                }
                Spacer()
                DMSecondaryButton(title: model.repositoryLoading ? "Loading…" : "Load more") {
                    model.loadRepositoryCatalog(reset: false)
                }
                .disabled(model.repositoryLoading || model.repositoryNextPage == nil)
            }
        }
    }

    private var configure: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("These \(chosen.count) \(chosen.count == 1 ? "repository belongs" : "repositories belong") to one product. A mobile app can keep its frontend and backend together.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            LabeledField(title: "Product name", text: $name)
            LabeledField(title: "Description", text: $summary, axis: .vertical)
            HStack {
                DMSecondaryButton(title: "Choose logo") { showImporter = true }
                if logo != nil { Text("Logo selected").font(.caption).foregroundStyle(colors.muted) }
            }
            Picker("Current status", selection: $status) {
                ForEach(ProjectStatus.allCases.filter { $0 != .archived }) { Text($0.title).tag($0) }
            }
            Stepper("Current progress: \(Int((progress * 100).rounded()))%", value: $progress, in: 0...1, step: 0.05)
            Text("This percentage is recorded by you. It is not calculated from commits. Milestones replace it once any milestone exists.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            OptionalDayField(title: "Deadline", day: $deadline)
            Stepper("Weekly development target: \(weekly)", value: $weekly, in: 0...21)
            HStack {
                TextField("Completed milestone", text: $completedMilestone).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add completed") { append($completedMilestone, done: true) }
            }
            HStack {
                TextField("Remaining milestone", text: $remainingMilestone).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add remaining") { append($remainingMilestone, done: false) }
            }
            ForEach(milestones) { item in
                Text(item.isBaseline ? "\(item.title) · previously completed" : item.title)
                    .font(.subheadline)
            }
            Text(chosen.map(\.fullName).joined(separator: ", "))
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
        }
    }

    private var languages: [String] {
        Array(Set(model.repositoryCatalog.map(\.language).filter { !$0.isEmpty })).sorted()
    }

    private var filtered: [GitHubRepository] {
        model.repositoryCatalog.filter { repo in
            if visibility == "Public", repo.isPrivate { return false }
            if visibility == "Private", !repo.isPrivate { return false }
            if language != "All", repo.language != language { return false }
            let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !needle.isEmpty else { return true }
            return repo.fullName.lowercased().contains(needle) || repo.summary.lowercased().contains(needle)
        }
    }

    private var chosen: [GitHubRepository] {
        model.repositoryCatalog.filter { selected.contains($0.fullName) }
    }

    private func repositoryRow(_ repo: GitHubRepository) -> some View {
        let owner = RepositoryName.owner(of: repo.fullName, in: model.projects)
        return HStack(alignment: .top, spacing: 10) {
            Toggle("", isOn: Binding(
                get: { selected.contains(repo.fullName) },
                set: { on in
                    if on { selected.insert(repo.fullName) } else { selected.remove(repo.fullName) }
                }
            ))
            .labelsHidden()
            .disabled(owner != nil)
            VStack(alignment: .leading, spacing: 3) {
                Text(repo.fullName).font(.headline)
                Text(repo.summary.isEmpty ? "No description from GitHub." : repo.summary)
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                    .lineLimit(2)
                Text(meta(repo))
                    .font(.caption2)
                    .foregroundStyle(colors.muted)
                if let owner {
                    Text("Already linked to \(owner). It will not be imported again.")
                        .font(.caption)
                        .foregroundStyle(colors.warning)
                }
                if let url = URL(string: repo.htmlURL) {
                    Link("GitHub", destination: url).font(.caption).foregroundStyle(colors.accentText)
                }
            }
            Spacer()
        }
        .padding(10)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func meta(_ repo: GitHubRepository) -> String {
        let language = repo.language.isEmpty ? "Language not provided" : repo.language
        let created = repo.created.isEmpty ? "created date unavailable" : "created \(repo.created)"
        let updated = repo.updated.isEmpty ? "updated date unavailable" : "updated \(repo.updated)"
        let pushed = repo.pushed.isEmpty ? "last push unavailable" : "last push \(repo.pushed)"
        return "\(repo.isPrivate ? "Private" : "Public") · \(language) · \(created) · \(updated) · \(pushed)"
    }

    private func append(_ field: Binding<String>, done: Bool) {
        let title = field.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        milestones.append(ProjectMilestone(title: title, isComplete: done, isBaseline: done))
        field.wrappedValue = ""
    }

    private func create() {
        let links = chosen.map {
            LinkedRepository(
                fullName: $0.fullName,
                summary: $0.summary,
                language: $0.language,
                isPrivate: $0.isPrivate,
                created: $0.created,
                updated: $0.updated,
                htmlURL: $0.htmlURL
            )
        }
        let project = EngineeringProject(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            summary: summary,
            logoPNG: logo,
            repositories: links.map(\.fullName),
            start: model.localToday,
            deadline: deadline,
            weeklyActivityTarget: weekly,
            status: status,
            milestones: milestones,
            explicitProgress: progress,
            origin: .imported,
            repositoryDetails: links
        )
        onSave(project)
        dismiss()
    }
}
