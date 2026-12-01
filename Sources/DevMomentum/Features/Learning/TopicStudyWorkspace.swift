import SwiftUI
import AppKit
import DevMomentumCore

struct TopicStudyWorkspace: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    let trackID: UUID
    let topicID: UUID
    var onBack: () -> Void
    var onSelectTopic: (UUID, UUID) -> Void
    var onFocus: () -> Void
    @State private var resourceTitle = ""
    @State private var resourceURL = ""
    @State private var resourceKind = "Documentation"

    private var track: LearningTrack? {
        model.tracks.first { $0.id == trackID }
    }

    private var topic: LearningTopic? {
        track.flatMap { LearningCurriculum.topic(with: topicID, in: $0) }
    }

    var body: some View {
        if let track, let topic {
            HStack(alignment: .top, spacing: 0) {
                sidebar(track)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        breadcrumbs(track, topic)
                        header(track, topic)
                        objectives(topic, track)
                        resources(topic, track)
                        exercises(topic, track)
                        notes(topic, track)
                        focusRow(track, topic)
                        navigationRow(track, topic)
                    }
                    .padding(28)
                    .frame(maxWidth: 900, alignment: .leading)
                }
            }
        } else {
            DMEmptyState(title: "Topic not found", message: "This topic may have been removed.", showsMark: true)
        }
    }

    private func sidebar(_ track: LearningTrack) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(track.name).font(.caption.weight(.semibold)).foregroundStyle(colors.muted)
                ForEach(LearningCurriculum.modules(in: track)) { module in
                    Text(module.name).font(.caption.weight(.semibold)).padding(.top, 6)
                    ForEach(module.topics) { item in
                        Button {
                            if item.id != topicID {
                                onSelectTopic(track.id, item.id)
                            }
                        } label: {
                            HStack {
                                Text(item.name)
                                    .font(.subheadline)
                                    .foregroundStyle(item.id == topicID ? colors.accentText : colors.textSecondary)
                                    .lineLimit(2)
                                Spacer()
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 8)
                            .background(item.id == topicID ? colors.accent.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .frame(width: 220)
        .background(colors.sidebar)
    }

    private func breadcrumbs(_ track: LearningTrack, _ topic: LearningTopic) -> some View {
        HStack(spacing: 6) {
            Button("Learning", action: onBack).buttonStyle(.plain).foregroundStyle(colors.accentText)
            Text("›").foregroundStyle(colors.muted)
            Text(track.name).foregroundStyle(colors.textSecondary)
            Text("›").foregroundStyle(colors.muted)
            Text(topic.moduleName.isEmpty ? "Topics" : topic.moduleName).foregroundStyle(colors.textSecondary)
            Text("›").foregroundStyle(colors.muted)
            Text(topic.name).font(.subheadline.weight(.semibold))
        }
        .font(.caption)
    }

    private func header(_ track: LearningTrack, _ topic: LearningTopic) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(topic.name).font(.system(size: 30, weight: .semibold))
            Picker("Topic status", selection: standingBinding(topic, track)) {
                ForEach(TopicStanding.progressOptions) { Text($0.progressTitle).tag($0) }
            }
            .pickerStyle(.segmented)
            if let confidence = topic.lastConfidence {
                Text("Last confidence: \(confidence)/5").font(.caption).foregroundStyle(colors.muted)
            }
        }
    }

    private func objectives(_ topic: LearningTopic, _ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Learning objectives").font(.headline)
            LabeledField(title: "What you aim to finish in this topic", text: objectiveBinding(topic, track), axis: .vertical)
        }
    }

    private func resources(_ topic: LearningTopic, _ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Study resources").font(.headline)
            HStack {
                TextField("Title", text: $resourceTitle).textFieldStyle(.roundedBorder)
                TextField("URL or file path", text: $resourceURL).textFieldStyle(.roundedBorder)
                Picker("Kind", selection: $resourceKind) {
                    ForEach(["Documentation", "Article", "YouTube", "Repository", "Folder"], id: \.self) { Text($0) }
                }
                .frame(maxWidth: 140)
                DMSecondaryButton(title: "Add") { addResource(topic, track) }
            }
            ForEach(topic.resources) { resource in
                HStack {
                    VStack(alignment: .leading) {
                        Text(resource.title).font(.subheadline.weight(.semibold))
                        Text(resource.kind).font(.caption).foregroundStyle(colors.muted)
                    }
                    Spacer()
                    Button("Open") { openResource(resource) }
                        .buttonStyle(.plain)
                        .foregroundStyle(colors.accentText)
                }
            }
            if topic.resources.isEmpty {
                Text("Add documentation links, videos, repositories, or a practice folder path.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
        }
    }

    private func exercises(_ topic: LearningTopic, _ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Practical exercises").font(.headline)
            ForEach(topic.exercises) { exercise in
                Toggle(exercise.title, isOn: exerciseBinding(track, topic, exercise))
            }
        }
    }

    private func notes(_ topic: LearningTopic, _ track: LearningTrack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Personal notes").font(.headline)
            TextEditor(text: notesBinding(topic, track))
                .frame(minHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(colors.border))
        }
    }

    private func focusRow(_ track: LearningTrack, _ topic: LearningTopic) -> some View {
        HStack {
            DMPrimaryButton(title: model.activeSession == nil ? "Start study session" : "Open focus session") {
                if model.activeSession == nil {
                    model.startSession(track: track, topic: topic)
                }
                onFocus()
            }
            DMSecondaryButton(title: "Set as current topic") {
                setCurrent(topic, track)
            }
        }
    }

    private func navigationRow(_ track: LearningTrack, _ topic: LearningTopic) -> some View {
        HStack {
            if let previous = LearningCurriculum.previousTopic(before: topic.id, in: track) {
                DMSecondaryButton(title: "Previous: \(previous.name)") {
                    onSelectTopic(track.id, previous.id)
                }
            }
            Spacer()
            if let next = LearningCurriculum.nextTopic(after: topic.id, in: track) {
                DMSecondaryButton(title: "Next: \(next.name)") {
                    onSelectTopic(track.id, next.id)
                }
            }
        }
    }

    private func openResource(_ resource: LearningResource) {
        let path = resource.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return }
        if let url = URL(string: path), path.hasPrefix("http") {
            NSWorkspace.shared.open(url)
        } else {
            let url = URL(fileURLWithPath: path)
            NSWorkspace.shared.open(url)
        }
    }

    private func addResource(_ topic: LearningTopic, _ track: LearningTrack) {
        let title = resourceTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, var copy = model.tracks.first(where: { $0.id == track.id }),
              let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
        copy.topics[index].resources.append(LearningResource(title: title, url: resourceURL, kind: resourceKind))
        model.upsert(track: copy)
        resourceTitle = ""
        resourceURL = ""
    }

    private func live(_ track: LearningTrack) -> LearningTrack? {
        model.tracks.first { $0.id == track.id }
    }

    private func standingBinding(_ topic: LearningTopic, _ track: LearningTrack) -> Binding<TopicStanding> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.standing ?? .upcoming },
            set: { value in
                guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                copy.topics[index].standing = value
                if value == .current || value == .completed { copy.currentTopicID = topic.id }
                model.upsert(track: copy)
            }
        )
    }

    private func objectiveBinding(_ topic: LearningTopic, _ track: LearningTrack) -> Binding<String> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.objectives ?? "" },
            set: { value in
                guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                copy.topics[index].objectives = value
                model.upsert(track: copy)
            }
        )
    }

    private func notesBinding(_ topic: LearningTopic, _ track: LearningTrack) -> Binding<String> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.notes ?? "" },
            set: { value in
                guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
                copy.topics[index].notes = value
                model.upsert(track: copy)
            }
        )
    }

    private func exerciseBinding(_ track: LearningTrack, _ topic: LearningTopic, _ exercise: LearningExercise) -> Binding<Bool> {
        Binding(
            get: { model.tracks.first { $0.id == track.id }?.topics.first { $0.id == topic.id }?.exercises.first { $0.id == exercise.id }?.isComplete ?? false },
            set: { value in
                guard var copy = live(track),
                      let topicIndex = copy.topics.firstIndex(where: { $0.id == topic.id }),
                      let exerciseIndex = copy.topics[topicIndex].exercises.firstIndex(where: { $0.id == exercise.id }) else { return }
                copy.topics[topicIndex].exercises[exerciseIndex].isComplete = value
                copy.topics[topicIndex].exercises[exerciseIndex].completedOn = value ? model.localToday : nil
                model.upsert(track: copy)
            }
        )
    }

    private func setCurrent(_ topic: LearningTopic, _ track: LearningTrack) {
        guard var copy = live(track), let index = copy.topics.firstIndex(where: { $0.id == topic.id }) else { return }
        copy.currentTopicID = topic.id
        if copy.topics[index].standing != .completed {
            copy.topics[index].standing = .current
        }
        model.upsert(track: copy)
    }
}