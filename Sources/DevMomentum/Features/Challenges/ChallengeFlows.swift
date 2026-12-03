import SwiftUI
import DevMomentumCore

private struct ChallengeDraftItem: Identifiable {
    let id = UUID()
    let draft: ChallengeDraft
}

struct ChallengeCreateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @Environment(AppModel.self) private var model
    @State private var name: String
    @State private var summary: String
    @State private var motivation: String
    @State private var successCriteria: String
    @State private var start: DateKey
    @State private var end: DateKey
    @State private var activation: ChallengeActivationPolicy
    @State private var validationNote = ""
    @State private var checklistItems: [ChallengeChecklistItem]
    private let seedGoals: [ChallengeGoal]

    init(prefill: ChallengeDraft? = nil) {
        let today = DateKey(date: Date(), calendar: .current)
        let draft = prefill ?? ChallengeDraft(
            name: "",
            summary: "",
            starts: today,
            ends: today.addingDays(29, calendar: .current) ?? today,
            goals: [],
            isActive: false
        )
        _name = State(initialValue: draft.name)
        _summary = State(initialValue: draft.summary)
        _motivation = State(initialValue: draft.motivation)
        _successCriteria = State(initialValue: draft.successCriteria)
        _start = State(initialValue: draft.starts)
        _end = State(initialValue: draft.ends)
        _activation = State(initialValue: draft.activation)
        _checklistItems = State(initialValue: draft.checklistItems)
        seedGoals = draft.goals
    }

    var body: some View {
        FlowSheet(title: "Create challenge") {
            LabeledField(title: "Challenge name", text: $name)
            LabeledField(title: "Description", text: $summary, axis: .vertical)
            LabeledField(title: "Motivation", text: $motivation, axis: .vertical)
            LabeledField(title: "Success criteria", text: $successCriteria, axis: .vertical)
            DayField(title: "Start date", day: $start)
            DayField(title: "End date", day: $end)
            Picker("Activation", selection: $activation) {
                Text("Can approve before start").tag(ChallengeActivationPolicy.armBeforeStart)
                Text("Approve on or after start only").tag(ChallengeActivationPolicy.onlyOnOrAfterStart)
            }
            ChallengeChecklistEditor(items: $checklistItems)
            if !validationNote.isEmpty {
                Text(validationNote).font(.caption).foregroundStyle(.red)
            }
            Text("Automatic goals need GitHub sync or completed sessions. Manual goals use the steppers on the challenge page.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Create") { save() }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func save() {
        var goals = seedGoals
        if goals.isEmpty {
            goals = [
                ChallengeGoal(
                    id: UUID().uuidString,
                    name: "Custom goal",
                    target: 1,
                    progress: 0,
                    unit: "items",
                    kind: .manual
                )
            ]
        }
        let draft = ChallengeDraft(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            motivation: motivation.trimmingCharacters(in: .whitespacesAndNewlines),
            successCriteria: successCriteria.trimmingCharacters(in: .whitespacesAndNewlines),
            starts: start,
            ends: end,
            goals: goals,
            checklistItems: checklistItems,
            isActive: false,
            activation: activation
        )
        let errors = ChallengeStatus.validate(draft)
        guard errors.isEmpty else {
            validationNote = errors.joined(separator: " ")
            return
        }
        model.createChallenge(from: draft)
        dismiss()
    }
}

struct ChallengeEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var draft: ChallengePlan

    init(plan: ChallengePlan) {
        _draft = State(initialValue: plan)
    }

    var body: some View {
        FlowSheet(title: "Edit challenge") {
            LabeledField(title: "Challenge name", text: $draft.draft.name)
            LabeledField(title: "Description", text: $draft.draft.summary, axis: .vertical)
            LabeledField(title: "Motivation", text: $draft.draft.motivation, axis: .vertical)
            LabeledField(title: "Success criteria", text: $draft.draft.successCriteria, axis: .vertical)
            DayField(title: "Start date", day: $draft.draft.starts)
            DayField(title: "End date", day: $draft.draft.ends)
            ChallengeChecklistEditor(items: $draft.draft.checklistItems)
        } footer: {
            DMSecondaryButton(title: "Cancel") { dismiss() }
            Spacer()
            DMPrimaryButton(title: "Save") {
                let errors = ChallengeStatus.validate(draft.draft)
                guard errors.isEmpty else { return }
                model.updateChallenge(draft)
                dismiss()
            }
        }
    }
}

struct ChallengeTemplateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dmColors) private var colors
    @State private var start = DateKey(date: Date(), calendar: .current)
    @State private var creating: ChallengeDraftItem?

    var body: some View {
        FlowSheet(title: "Challenge templates") {
            Text("Templates never start automatically. Pick one, adjust dates, then edit targets before you activate.")
                .font(.caption)
                .foregroundStyle(colors.muted)
            DayField(title: "Start date", day: $start)
            ForEach(ChallengeTemplateLibrary.catalog()) { template in
                DMCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(template.title).font(.headline)
                        Text(template.summary).font(.caption).foregroundStyle(colors.textSecondary)
                        DMSecondaryButton(title: "Use template") {
                            if let draft = template.makeDraft(start: start, calendar: .current) {
                                creating = ChallengeDraftItem(draft: draft)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } footer: {
            DMSecondaryButton(title: "Close") { dismiss() }
        }
        .sheet(item: $creating) { item in
            ChallengeCreateSheet(prefill: item.draft)
        }
    }
}