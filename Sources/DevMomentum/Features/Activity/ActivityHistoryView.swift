import SwiftUI
import DevMomentumCore

struct ActivityHistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var kind: HistoryKind?
    @State private var projectID: UUID?
    @State private var trackName: String?
    @State private var query = ""
    @State private var expanded: String?

    var body: some View {
        let entries = HistoryBuilder.filtered(allEntries, query: HistoryQuery(kind: kind, projectID: projectID, trackName: trackName))
            .filter { entry in
                let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !needle.isEmpty else { return true }
                return entry.title.lowercased().contains(needle) || entry.detail.lowercased().contains(needle)
            }
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DMPageHeader(title: "Activity History", message: "GitHub rows are a sync sample. Study sessions, recorded project work, and milestones appear only when they have a day.")
                HStack {
                    TextField("Search activity", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 240)
                    Picker("Type", selection: $kind) {
                        Text("All").tag(Optional<HistoryKind>.none)
                        ForEach(HistoryKind.allCases) { item in
                            Text(item.title).tag(Optional(item))
                        }
                    }
                    Picker("Project", selection: $projectID) {
                        Text("All projects").tag(Optional<UUID>.none)
                        ForEach(model.projects) { project in
                            Text(project.name).tag(Optional(project.id))
                        }
                    }
                    Picker("Track", selection: $trackName) {
                        Text("All tracks").tag(Optional<String>.none)
                        ForEach(model.tracks) { track in
                            Text(track.name).tag(Optional(track.name))
                        }
                    }
                }
                if entries.isEmpty {
                    DMEmptyState(title: "No matching activity", message: "Record work, complete a study session, or sync GitHub. Empty filters are not filled with zeros.")
                }
                ForEach(groups(entries), id: \.title) { group in
                    Text(group.title).font(.headline)
                    ForEach(group.entries.prefix(40)) { entry in
                        Button {
                            expanded = expanded == entry.id ? nil : entry.id
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: symbol(entry.kind))
                                    .frame(width: 16)
                                    .foregroundStyle(colors.accentText)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.title).font(.subheadline.weight(.semibold)).foregroundStyle(colors.text)
                                    Text("\(entry.kind.title) · \(entry.day.raw)")
                                        .font(.caption)
                                        .foregroundStyle(colors.muted)
                                    if expanded == entry.id {
                                        Text(entry.detail)
                                            .font(.caption)
                                            .foregroundStyle(colors.textSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    if entry.kind == .commit || entry.kind == .pullRequest || entry.kind == .issue || entry.kind == .review {
                                        Text("Sampled GitHub activity")
                                            .font(.caption2)
                                            .foregroundStyle(colors.muted)
                                    }
                                }
                                Spacer()
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 980, alignment: .leading)
        }
        .background(colors.background)
    }

    private var allEntries: [HistoryEntry] {
        HistoryBuilder.entries(
            activities: model.activities,
            sessions: model.sessions,
            projects: model.projects,
            tracks: model.tracks,
            goals: model.goals,
            calendar: .current,
            maskPrivate: model.preferences.maskPrivateDetails
        )
    }

    private func groups(_ entries: [HistoryEntry]) -> [(title: String, entries: [HistoryEntry])] {
        let calendar = Calendar.current
        let today = model.localToday
        let yesterday = today.addingDays(-1, calendar: calendar)
        let week = calendar.dateInterval(of: .weekOfYear, for: Date())
        func title(_ entry: HistoryEntry) -> String {
            if entry.day == today { return "Today" }
            if let yesterday, entry.day == yesterday { return "Yesterday" }
            if let week, let date = entry.day.date(in: calendar), week.contains(date) { return "This Week" }
            return "Earlier"
        }
        let order = ["Today", "Yesterday", "This Week", "Earlier"]
        return order.compactMap { name in
            let rows = entries.filter { title($0) == name }
            return rows.isEmpty ? nil : (name, rows)
        }
    }

    private func symbol(_ kind: HistoryKind) -> String {
        switch kind {
        case .commit: return "smallcircle.filled.circle"
        case .pullRequest: return "arrow.triangle.branch"
        case .issue: return "circle"
        case .review: return "eye"
        case .study: return "book"
        case .exercise: return "checkmark.circle"
        case .milestone: return "flag"
        case .projectWork: return "hammer"
        case .goal: return "target"
        }
    }
}
