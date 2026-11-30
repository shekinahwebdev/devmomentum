import SwiftUI
import DevMomentumCore

struct GoalsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var editor: EngineeringGoal?
    @State private var bucket = GoalBucket.today

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    DMPageHeader(title: "Engineering Goals", message: "Automatic goals wait for a verified source. Manual goals move only when you record them.")
                    Spacer()
                    DMPrimaryButton(title: "Create Goal") {
                        editor = EngineeringGoal(name: "", metric: .custom, target: 1, start: model.localToday, tracking: .manual)
                    }
                }
                Picker("Period", selection: $bucket) {
                    ForEach(GoalBucket.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                let visible = model.goals.filter { bucket.matches($0, readout: model.goalReadout($0), today: model.localToday) }
                if visible.isEmpty {
                    DMEmptyState(title: "Nothing in \(bucket.title.lowercased())", message: model.goals.isEmpty ? "The targets from setup still drive Overview. Add a goal here when you want a date range or manual progress." : "Goals outside this period stay in the other filters.", showsMark: model.goals.isEmpty)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14)], spacing: 14) {
                    ForEach(visible) { goal in
                        goalCard(goal)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .background(colors.background)
        .sheet(item: $editor) { goal in
            GoalEditor(goal: goal) { model.upsert(goal: $0) }
        }
    }

    private func goalCard(_ goal: EngineeringGoal) -> some View {
        let readout = model.goalReadout(goal)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.name).font(.headline).lineLimit(2)
                    Text("\(goal.metric.title) · \(goal.tracking.title)")
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
                Spacer()
                Button("Edit") { editor = goal }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
            }
            readoutView(goal, readout)
            Text("\(goal.start.raw) – \(goal.end?.raw ?? "Open") · \(association(goal))")
                .font(.caption2)
                .foregroundStyle(colors.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func readoutView(_ goal: EngineeringGoal, _ readout: GoalReadout) -> some View {
        switch readout {
        case .scheduled(let start):
            Text("Starts \(start.raw). This is not a miss.")
                .foregroundStyle(colors.textSecondary)
        case .unavailable(let message):
            Text("Awaiting verified data")
                .font(.caption.weight(.semibold))
                .foregroundStyle(colors.warning)
            Text(message).font(.caption).foregroundStyle(colors.textSecondary)
        case .tracked(let current, let fraction, let isComplete):
            HStack(spacing: 14) {
                DMRing(progress: min(fraction, 1), label: "\(Int((min(fraction, 1) * 100).rounded()))%")
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(format(current)) of \(format(goal.target)) \(goal.unit)")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    Text(isComplete ? "Complete" : "\(format(max(goal.target - current, 0))) remaining")
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
            }
            if goal.tracking == .manual {
                DMSecondaryButton(title: "Add 1") {
                    var copy = goal
                    copy.manualProgress += 1
                    model.upsert(goal: copy)
                }
                .disabled(goal.start > model.localToday)
            }
        }
    }

    private func association(_ goal: EngineeringGoal) -> String {
        switch goal.association {
        case .overall: return "Overall"
        case .project(let id): return model.projects.first { $0.id == id }?.name ?? "Project"
        case .track(let id): return model.tracks.first { $0.id == id }?.name ?? "Learning track"
        }
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}

private enum GoalBucket: String, CaseIterable, Identifiable {
    case today, week, month, year, upcoming, completed
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return "Today"
        case .week: return "This Week"
        case .month: return "This Month"
        case .year: return "This Year"
        case .upcoming: return "Upcoming"
        case .completed: return "Completed"
        }
    }

    func matches(_ goal: EngineeringGoal, readout: GoalReadout, today: DateKey) -> Bool {
        if case .tracked(_, _, true) = readout { return self == .completed }
        if self == .completed { return false }
        if goal.start > today || { if case .scheduled = readout { return true }; return false }() {
            return self == .upcoming
        }
        if self == .upcoming { return false }
        let calendar = Calendar.current
        guard let start = goal.start.date(in: calendar) else { return false }
        let end = goal.end?.date(in: calendar) ?? Date.distantFuture
        let window = DateInterval(start: start, end: max(start, end))
        let focus: Calendar.Component = switch self {
        case .today: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        default: .day
        }
        guard let interval = calendar.dateInterval(of: focus, for: Date()) else { return false }
        return window.intersects(interval)
    }
}

private struct GoalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State var goal: EngineeringGoal
    var onSave: (EngineeringGoal) -> Void
    @State private var advanced = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Create goal").font(.title2.weight(.semibold))
            TextField("Name", text: $goal.name).textFieldStyle(.roundedBorder)
            Picker("Type", selection: $goal.metric) {
                ForEach(GoalMetric.allCases) { Text($0.title).tag($0) }
            }
            Stepper("Target: \(format(goal.target))", value: $goal.target, in: 0...10000, step: 1)
            TextField("Start yyyy-MM-dd", text: Binding(get: { goal.start.raw }, set: { if let key = DateKey(raw: $0) { goal.start = key } }))
                .textFieldStyle(.roundedBorder)
            TextField("End yyyy-MM-dd, optional", text: Binding(
                get: { goal.end?.raw ?? "" },
                set: { goal.end = DateKey(raw: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            DisclosureGroup("Tracking, association, and reminder", isExpanded: $advanced) {
                Picker("Tracking", selection: $goal.tracking) {
                    ForEach(GoalTracking.allCases) { Text($0.title).tag($0) }
                }
                Picker("Association", selection: association) {
                    Text("Overall").tag(GoalAssociation.overall)
                    ForEach(model.projects) { project in
                        Text(project.name).tag(GoalAssociation.project(project.id))
                    }
                    ForEach(model.tracks) { track in
                        Text(track.name).tag(GoalAssociation.track(track.id))
                    }
                }
                Toggle("Achievement reminder", isOn: $goal.reminderEnabled)
                Text("A future start stays scheduled until that day. Weekly commits use the cached GitHub week when it covers today.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                DMSecondaryButton(title: "Cancel") { dismiss() }
                DMPrimaryButton(title: "Save") {
                    goal.unit = goal.metric.defaultUnit
                    onSave(goal)
                    dismiss()
                }
                .disabled(goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
        .dmScreen()
    }

    private var association: Binding<GoalAssociation> {
        Binding(get: { goal.association }, set: { goal.association = $0 })
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
