import SwiftUI
import DevMomentumCore

struct LearningWorkspace: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    var track: LearningTrack
    var onBack: () -> Void
    var onFocus: () -> Void
    var onOpenTopic: (UUID) -> Void
    var onDelete: () -> Void
    @State private var tab = "Overview"
    @State private var topicName = ""
    @State private var moduleName = ""
    @State private var exerciseName = ""
    @State private var resourceTitle = ""
    @State private var resourceURL = ""
    @State private var resourceKind = "Documentation"
    @State private var practicalTitle = ""
    @State private var milestoneTitle = ""
    @State private var notes = ""
    @State private var editorTrack: LearningTrack?

    private let tabs = ["Overview", "Curriculum", "Exercises", "Practical Projects", "Study Sessions", "Notes", "Milestones", "Resources"]

    var body: some View {
        let current = model.tracks.first { $0.id == track.id } ?? track
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button("Learning", action: onBack).buttonStyle(.plain).foregroundStyle(colors.accentText)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(current.name).font(.system(size: 32, weight: .semibold))
                            Text(current.summary.isEmpty ? "No objective written yet." : current.summary)
                                .foregroundStyle(colors.textSecondary)
                        }
                        Spacer()
                        DMPrimaryButton(title: "Continue Learning") {
                            if let topic = LearningMath.currentTopic(current) {
                                onOpenTopic(topic.id)
                            } else {
                                onFocus()
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        DMSecondaryButton(title: "Edit track details") { editorTrack = current }
                        Text("Name, dates, status, baseline hours, and projects")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                    }
                }
                Picker("Section", selection: $tab) {
                    ForEach(tabs, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.segmented)
                switch tab {
                case "Curriculum": curriculum(current)
                case "Exercises": exercises(current)
                case "Practical Projects": practicals(current)
                case "Study Sessions": sessions(current)
                case "Notes": notes(current)
                case "Milestones": milestones(current)
                case "Resources": resources(current)
                default: overview(current)
                }
            }
            .padding(28)
            .frame(maxWidth: 980, alignment: .leading)
        }
        .onAppear { notes = current.notes }
        .sheet(item: $editorTrack) { live in
            LearningTrackEditorSheet(track: model.tracks.first { $0.id == live.id } ?? live) { model.upsert(track: $0) }
        }
    }

    private func overview(_ track: LearningTrack) -> some View {
        let liveTrack = model.tracks.first { $0.id == track.id } ?? track
        let history = model.sessions.filter { $0.trackName == liveTrack.name && $0.state == .completed }
        let exercises = LearningMath.allExercises(liveTrack)
        return VStack(alignment: .leading, spacing: 14) {
            studyGoalsCard(liveTrack)
            HStack(spacing: 14) {
                DMStat(title: "Curriculum", value: "\(Int((LearningMath.curriculumFraction(liveTrack) * 100).rounded()))%")
                DMStat(title: "Recorded hours", value: String(format: "%.1f", LearningMath.hours(history)))
                DMStat(title: "Weekly goal", value: "\(liveTrack.weeklySessionTarget) sessions · \(String(format: "%.1f", liveTrack.weeklyHourTarget)) h")
            }
            DMFractionBar(fraction: LearningMath.curriculumFraction(liveTrack))
            labeled("Current topic", LearningMath.currentTopic(liveTrack)?.name ?? "None selected")
            labeled("Baseline hours", String(format: "%.1f", liveTrack.baselineHours))
            labeled("Exercises complete", "\(exercises.filter(\.isComplete).count) of \(exercises.count)")
            labeled("Upcoming milestone", LearningMath.upcomingMilestone(track)?.title ?? "None")
            Text("Curriculum progress counts topics you mark completed. Time spent studying does not complete a topic.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            if liveTrack.baselineHours > 0 || liveTrack.topics.contains(where: \.isBaseline) {
                Text("Topics and hours marked as previous work are a baseline. They are not study sessions recorded after joining DevMomentum.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
        }
    }

    private func curriculum(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Module", text: $moduleName).textFieldStyle(.roundedBorder)
                TextField("Topic", text: $topicName).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add topic") {
                    let name = topicName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty, var copy = live(track) else { return }
                    copy.topics.append(LearningTopic(name: name, moduleName: moduleName.trimmingCharacters(in: .whitespacesAndNewlines)))
                    model.upsert(track: copy)
                    topicName = ""
                }
            }
            let modules = Dictionary(grouping: track.topics, by: { $0.moduleName.isEmpty ? "Topics" : $0.moduleName })
            ForEach(modules.keys.sorted(), id: \.self) { module in
                Text(module).font(.headline)
                ForEach(modules[module] ?? []) { topic in
                    topicRow(topic, track)
                }
            }
        }
    }

    private func topicRow(_ topic: LearningTopic, _ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(topic.name).font(.subheadline.weight(.semibold))
                if topic.isBaseline { Text("Baseline").font(.caption2).foregroundStyle(colors.muted) }
                Spacer()
                Button("Up") { move(topic, in: track, by: -1) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                Button("Down") { move(topic, in: track, by: 1) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                Button("Open") { onOpenTopic(topic.id) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                Button("Current") { setCurrent(topic, track) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
                Button("Delete") { delete(topic, track) }.buttonStyle(.plain).foregroundStyle(colors.accentText)
            }
            Picker("Standing", selection: standing(topic, track)) {
                ForEach(TopicStanding.progressOptions) { Text($0.progressTitle).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(topic.notes.isEmpty ? "No personal note." : topic.notes)
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
            HStack {
                TextField("Note", text: noteBinding(topic, track)).textFieldStyle(.roundedBorder)
            }
        }
        .padding(12)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func exercises(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Completing an exercise records that exercise. It does not mark the topic complete by itself.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            ForEach(track.topics) { topic in
                Text(topic.name).font(.headline)
                ForEach(topic.exercises) { exercise in
                    HStack {
                        Toggle(exercise.title, isOn: exerciseBinding(track, topic, exercise, baseline: false))
                        if exercise.isBaseline { Text("Baseline").font(.caption2).foregroundStyle(colors.muted) }
                        Spacer()
                        Button("Previously completed") {
                            setExercise(track, topic, exercise, complete: true, baseline: true)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(colors.accentText)
                        .disabled(exercise.isBaseline)
                    }
                }
                HStack {
                    TextField("Exercise for \(topic.name)", text: $exerciseName).textFieldStyle(.roundedBorder)
                    DMSecondaryButton(title: "Add") {
                        let title = exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !title.isEmpty, var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                        copy.topics[index].exercises.append(LearningExercise(title: title))
                        model.upsert(track: copy)
                        exerciseName = ""
                    }
                }
            }
        }
    }

    private func practicals(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Practical project", text: $practicalTitle).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add") {
                    let title = practicalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, var copy = live(track) else { return }
                    copy.practicals.append(LearningPractical(title: title))
                    model.upsert(track: copy)
                    practicalTitle = ""
                }
            }
            if track.practicals.isEmpty { Text("No practical projects yet.").foregroundStyle(colors.muted) }
            ForEach(track.practicals) { item in
                Toggle(item.isBaseline ? "\(item.title) · baseline" : item.title, isOn: Binding(
                    get: { model.tracks.first { $0.id == track.id }?.practicals.first { $0.id == item.id }?.isComplete ?? false },
                    set: { value in
                        guard var copy = live(track), let index = copy.practicals.firstIndex(where: { $0.id == item.id }) else { return }
                        copy.practicals[index].isComplete = value
                        model.upsert(track: copy)
                    }
                ))
            }
        }
    }

    private func sessions(_ track: LearningTrack) -> some View {
        let history = model.sessions.filter { $0.trackName == track.name && $0.state == .completed }
        return VStack(alignment: .leading, spacing: 8) {
            if history.isEmpty { Text("No completed sessions for this track.").foregroundStyle(colors.muted) }
            ForEach(history.sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }) { session in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(session.endedAt?.formatted(date: .abbreviated, time: .omitted) ?? "") · \(formatDuration(session.elapsed(at: session.endedAt ?? session.startedAt))) · \(session.topicName.isEmpty ? "No topic" : session.topicName)")
                        .font(.subheadline.weight(.semibold))
                    Text(session.learned.isEmpty ? "No note" : session.learned).font(.caption).foregroundStyle(colors.textSecondary)
                    if !session.challenges.isEmpty { Text(session.challenges).font(.caption).foregroundStyle(colors.muted) }
                }
            }
        }
    }

    private func notes(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: $notes).frame(minHeight: 160).overlay(RoundedRectangle(cornerRadius: 8).stroke(colors.border))
            DMSecondaryButton(title: "Save notes") {
                guard var copy = live(track) else { return }
                copy.notes = notes
                model.upsert(track: copy)
            }
        }
    }

    private func milestones(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Milestone", text: $milestoneTitle).textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add") {
                    let title = milestoneTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, var copy = live(track) else { return }
                    copy.milestones.append(LearningMilestone(title: title))
                    model.upsert(track: copy)
                    milestoneTitle = ""
                }
            }
            ForEach(track.milestones) { milestone in
                Toggle(milestone.isBaseline ? "\(milestone.title) · baseline" : milestone.title, isOn: Binding(
                    get: { model.tracks.first { $0.id == track.id }?.milestones.first { $0.id == milestone.id }?.isComplete ?? false },
                    set: { value in
                        guard var copy = live(track), let index = copy.milestones.firstIndex(where: { $0.id == milestone.id }) else { return }
                        copy.milestones[index].isComplete = value
                        model.upsert(track: copy)
                    }
                ))
            }
        }
    }

    private func resources(_ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Title", text: $resourceTitle).textFieldStyle(.roundedBorder)
                TextField("Link", text: $resourceURL).textFieldStyle(.roundedBorder)
                Picker("Kind", selection: $resourceKind) {
                    ForEach(["Documentation", "Course", "Article", "Video"], id: \.self) { Text($0).tag($0) }
                }
                .frame(maxWidth: 150)
                DMSecondaryButton(title: "Save") {
                    let title = resourceTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, var copy = live(track) else { return }
                    copy.resources.append(LearningResource(title: title, url: resourceURL, kind: resourceKind))
                    model.upsert(track: copy)
                    resourceTitle = ""
                    resourceURL = ""
                }
            }
            ForEach(track.resources) { resource in
                HStack {
                    VStack(alignment: .leading) {
                        Text(resource.title).font(.subheadline.weight(.semibold))
                        Text(resource.kind).font(.caption).foregroundStyle(colors.muted)
                    }
                    Spacer()
                    if let url = URL(string: resource.url), !resource.url.isEmpty {
                        Link("Open", destination: url).foregroundStyle(colors.accentText)
                    }
                    Button("Delete") {
                        guard var copy = live(track) else { return }
                        copy.resources.removeAll { $0.id == resource.id }
                        model.upsert(track: copy)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(colors.accentText)
                }
            }
            DMSecondaryButton(title: "Delete track", action: onDelete)
        }
    }

    private func studyGoalsCard(_ track: LearningTrack) -> some View {
        DMCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Weekly study goals").font(.headline)
                Text("Goals for reminders and progress on the Learning home screen. Changing these does not add recorded study time.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                Stepper("Sessions per week: \(track.weeklySessionTarget)", value: weeklySessionsBinding(track), in: 0...21)
                Stepper(
                    "Hours per week: \(track.weeklyHourTarget, format: .number.precision(.fractionLength(0...1)))",
                    value: weeklyHoursBinding(track),
                    in: 0...80,
                    step: 0.5
                )
                Stepper("Sessions per day (optional): \(track.dailySessionTarget)", value: dailySessionsBinding(track), in: 0...5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func weeklySessionsBinding(_ track: LearningTrack) -> Binding<Int> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.weeklySessionTarget ?? track.weeklySessionTarget },
            set: { value in
                guard var copy = live(track) else { return }
                copy.weeklySessionTarget = value
                model.upsert(track: copy)
            }
        )
    }

    private func weeklyHoursBinding(_ track: LearningTrack) -> Binding<Double> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.weeklyHourTarget ?? track.weeklyHourTarget },
            set: { value in
                guard var copy = live(track) else { return }
                copy.weeklyHourTarget = value
                model.upsert(track: copy)
            }
        )
    }

    private func dailySessionsBinding(_ track: LearningTrack) -> Binding<Int> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.dailySessionTarget ?? track.dailySessionTarget },
            set: { value in
                guard var copy = live(track) else { return }
                copy.dailySessionTarget = value
                model.upsert(track: copy)
            }
        )
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(colors.textSecondary).frame(width: 160, alignment: .leading)
            Text(value)
        }
        .font(.subheadline)
    }

    private func live(_ track: LearningTrack) -> LearningTrack? {
        model.tracks.first { $0.id == track.id }
    }

    private func standing(_ topic: LearningTopic, _ track: LearningTrack) -> Binding<TopicStanding> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.standing ?? .upcoming },
            set: { value in
                guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                copy.topics[index].standing = value
                if value == .completed { copy.topics[index].isBaseline = copy.topics[index].isBaseline }
                if value == .current { copy.currentTopicID = topic.id }
                model.upsert(track: copy)
            }
        )
    }

    private func noteBinding(_ topic: LearningTopic, _ track: LearningTrack) -> Binding<String> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.notes ?? "" },
            set: { value in
                guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                copy.topics[index].notes = value
                model.upsert(track: copy)
            }
        )
    }

    private func setCurrent(_ topic: LearningTopic, _ track: LearningTrack) {
        guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
        copy.currentTopicID = topic.id
        if copy.topics[index].standing != .completed { copy.topics[index].standing = .current }
        model.upsert(track: copy)
    }

    private func delete(_ topic: LearningTopic, _ track: LearningTrack) {
        guard var copy = live(track) else { return }
        copy.topics.removeAll { $0.id == topic.id }
        if copy.currentTopicID == topic.id { copy.currentTopicID = nil }
        model.upsert(track: copy)
    }

    private func move(_ topic: LearningTopic, in track: LearningTrack, by offset: Int) {
        guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
        let next = index + offset
        guard copy.topics.indices.contains(next) else { return }
        copy.topics.swapAt(index, next)
        model.upsert(track: copy)
    }

    private func exerciseBinding(_ track: LearningTrack, _ topic: LearningTopic, _ exercise: LearningExercise, baseline: Bool) -> Binding<Bool> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.exercises.first { $0.id == exercise.id }?.isComplete ?? false },
            set: { setExercise(track, topic, exercise, complete: $0, baseline: false) }
        )
    }

    private func setExercise(_ track: LearningTrack, _ topic: LearningTopic, _ exercise: LearningExercise, complete: Bool, baseline: Bool) {
        guard var copy = live(track),
              let topicIndex = copy.topics.firstIndex(where: { $0.id == topic.id }),
              let exerciseIndex = copy.topics[topicIndex].exercises.firstIndex(where: { $0.id == exercise.id }) else { return }
        copy.topics[topicIndex].exercises[exerciseIndex].isComplete = complete
        copy.topics[topicIndex].exercises[exerciseIndex].isBaseline = complete && baseline
        copy.topics[topicIndex].exercises[exerciseIndex].completedOn = complete && !baseline ? model.localToday : nil
        model.upsert(track: copy)
    }
}
