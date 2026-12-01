import SwiftUI
import DevMomentumCore

struct LearningJourneySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    var existing: Bool
    var onSave: (LearningTrack) -> Void
    @State private var name = ""
    @State private var summary = ""
    @State private var start = DateKey(date: Date(), calendar: .current)
    @State private var end: DateKey?
    @State private var weeklySessions = 3
    @State private var weeklyHours = 3.0
    @State private var baselineHours = 0.0
    @State private var current = ""
    @State private var completed = ""
    @State private var remaining = ""
    @State private var completedTopics: [String] = []
    @State private var remainingTopics: [String] = []

    var body: some View {
        FlowSheet(title: existing ? "Add Existing Learning Journey" : "Create New Track") {
            LabeledField(title: "Learning track name", text: $name)
            LabeledField(title: existing ? "Learning objective" : "Description", text: $summary, axis: .vertical)
            DayField(title: "Start date", day: $start)
            OptionalDayField(title: "Target completion date", day: $end)
            Stepper("Weekly study sessions: \(weeklySessions)", value: $weeklySessions, in: 0...21)
            Stepper("Weekly hours: \(Int(weeklyHours))", value: $weeklyHours, in: 0...40, step: 1)
            if existing {
                Stepper("Previous study hours, if known: \(Int(baselineHours))", value: $baselineHours, in: 0...5000, step: 1)
                Text("Previous hours are a baseline. They are shown separately and are not study sessions, so they do not change the December or annual challenge.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                LabeledField(title: "Current topic", text: $current)
                topicEntry("Completed topic", text: $completed, done: true)
                topicEntry("Remaining topic", text: $remaining, done: false)
                ForEach(completedTopics, id: \.self) { Text("Completed · \($0)").font(.caption) }
                ForEach(remainingTopics, id: \.self) { Text("Remaining · \($0)").font(.caption) }
            }
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: existing ? "Save Journey" : "Create Track") { save() }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .onAppear { start = model.localToday }
    }

    private func topicEntry(_ title: String, text: Binding<String>, done: Bool) -> some View {
        HStack {
            TextField(title, text: text).textFieldStyle(.roundedBorder)
            DMSecondaryButton(title: "Add") {
                let value = text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return }
                if done { completedTopics.append(value) } else { remainingTopics.append(value) }
                text.wrappedValue = ""
            }
        }
    }

    private func save() {
        var topics: [LearningTopic] = completedTopics.map {
            LearningTopic(name: $0, standing: .completed, isBaseline: true)
        }
        var currentID: UUID?
        let currentName = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !currentName.isEmpty {
            let topic = LearningTopic(name: currentName, standing: .current)
            currentID = topic.id
            topics.append(topic)
        }
        topics += remainingTopics.map { LearningTopic(name: $0, standing: .upcoming) }
        let track = LearningTrack(
            name: name,
            summary: summary,
            start: start,
            targetEnd: end,
            weeklySessionTarget: weeklySessions,
            weeklyHourTarget: weeklyHours,
            topics: topics,
            origin: existing ? .existing : .created,
            baselineHours: existing ? baselineHours : 0,
            currentTopicID: currentID
        )
        onSave(track)
        dismiss()
    }
}

struct TemplateLibrary: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    var add: (String) -> Void

    var body: some View {
        FlowSheet(title: "Template library") {
            Text("A template creates an editable track. Nothing in it is marked complete.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            ForEach(LearningTemplates.catalog(starting: model.localToday)) { template in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(template.name).font(.headline)
                        Spacer()
                        DMSecondaryButton(title: model.tracks.contains { $0.name == template.name } ? "Added" : "Use template") {
                            add(template.name)
                        }
                        .disabled(model.tracks.contains { $0.name == template.name })
                    }
                    Text(template.summary).font(.caption).foregroundStyle(colors.textSecondary)
                    Text("\(Set(template.topics.map(\.moduleName)).count) modules · \(template.topics.count) topics · \(template.milestones.count) milestones")
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                }
                .padding(12)
                .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        } footer: {
            Spacer()
            DMSecondaryButton(title: "Close") { dismiss() }
        }
    }
}

struct CurriculumImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    var onSave: (LearningTrack) -> Void
    @State private var raw = ""
    @State private var name = ""
    @State private var draft = CurriculumDraft(modules: [])
    @State private var parsed = false
    @State private var baseline = false

    var body: some View {
        FlowSheet(title: "Import curriculum") {
            Text("Paste plain text, Markdown, or JSON. Parsing is local and does not call an external service. Review every topic before saving.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            if !parsed {
                LabeledField(title: "Track name", text: $name)
                TextEditor(text: $raw)
                    .font(.body)
                    .frame(minHeight: 180)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(colors.border))
                Toggle("Mark imported topics as previously completed", isOn: $baseline)
            } else {
                ForEach(draft.warnings, id: \.self) { warning in
                    Text(warning).font(.caption).foregroundStyle(colors.warning)
                }
                ForEach(draft.modules) { module in
                    Text(module.name).font(.headline)
                    ForEach(module.topics) { topic in
                        Text(topic.subtopics.isEmpty ? topic.name : "\(topic.name) · \(topic.subtopics.joined(separator: ", "))")
                            .font(.subheadline)
                    }
                }
                if draft.topicCount == 0 {
                    Text("Nothing reliable was detected. Edit the text and try again, or create the track and add topics by hand.")
                        .foregroundStyle(colors.muted)
                }
            }
        } footer: {
            DMSecondaryButton(title: parsed ? "Back" : "Cancel") {
                if parsed { parsed = false } else { dismiss() }
            }
            Spacer()
            if parsed {
                DMPrimaryButton(title: "Save curriculum") { save() }
                    .disabled(draft.topicCount == 0 || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                DMPrimaryButton(title: "Preview") {
                    draft = CurriculumImport.parse(raw)
                    parsed = true
                }
                .disabled(raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func save() {
        let topics = CurriculumImport.topics(from: draft, baseline: baseline)
        let track = LearningTrack(
            name: name,
            summary: "Imported curriculum",
            start: model.localToday,
            topics: topics,
            origin: .imported
        )
        onSave(track)
        dismiss()
    }
}

struct LogSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    @State private var track = "Independent study"
    @State private var topic = ""
    @State private var day = DateKey(date: Date(), calendar: .current)
    @State private var minutes = 25
    @State private var learned = ""
    @State private var implemented = ""
    @State private var difficulties = ""
    @State private var nextStep = ""
    @State private var message = ""

    var body: some View {
        FlowSheet(title: "Log a finished session") {
            Text("Use this when the study already happened. It does not start the live timer, and it does not mark a topic complete.")
                .font(.caption)
                .foregroundStyle(colors.muted)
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
            DayField(title: "Study date", day: $day)
            Stepper("Duration: \(minutes) minutes", value: $minutes, in: 1...480)
            LabeledField(title: "What you learned", text: $learned, axis: .vertical)
            LabeledField(title: "What you implemented", text: $implemented, axis: .vertical)
            LabeledField(title: "Difficulties", text: $difficulties, axis: .vertical)
            LabeledField(title: "Next learning step", text: $nextStep, axis: .vertical)
            if !message.isEmpty { Text(message).font(.caption).foregroundStyle(colors.warning) }
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Save session") { save() }
        }
        .onAppear { day = model.localToday }
    }

    private func save() {
        var lines = [difficulties]
        if !implemented.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Implemented: \(implemented)")
        }
        if !nextStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Next: \(nextStep)")
        }
        let saved = model.recordManualSession(
            track: track,
            topic: topic,
            minutes: minutes,
            learned: learned,
            challenges: lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.joined(separator: "\n"),
            on: day
        )
        if saved {
            dismiss()
        } else {
            message = "A session with the same track, topic, date, duration, and note is already saved."
        }
    }
}

