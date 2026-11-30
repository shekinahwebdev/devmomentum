import SwiftUI
import DevMomentumCore

struct ChallengeBoardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let december = december {
                    decemberSection(december)
                }
                if let year = year2027 {
                    yearSection(year)
                }
            }
            .padding(24)
        }
        .background(colors.background)
    }

    private var december: ChallengePlan? {
        model.challenges.first { $0.draft.activation == .armBeforeStart }
    }

    private var year2027: ChallengePlan? {
        model.challenges.first { $0.draft.activation == .onlyOnOrAfterStart }
    }

    private func decemberSection(_ plan: ChallengePlan) -> some View {
        let running = ChallengeActivation.running(plan, today: model.localToday)
        let evidence = model.challengeEvidence(for: plan)
        let goals = ChallengeScoring.displayedGoals(plan, evidence: evidence)
        let progress = ChallengeMath.progress(of: ChallengeDraft(
            name: plan.draft.name,
            starts: plan.draft.starts,
            ends: plan.draft.ends,
            goals: ChallengeScoring.countedGoals(plan, evidence: evidence),
            isActive: running,
            activation: plan.draft.activation
        ), on: model.localToday, calendar: .current)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("December Engineering Focus")
                        .font(.system(size: 32, weight: .semibold))
                    Text("31 days of intentional growth.")
                        .font(.title3)
                        .foregroundStyle(colors.textSecondary)
                    Text(statusLine(plan, running: running))
                        .font(.subheadline)
                        .foregroundStyle(colors.muted)
                }
                Spacer()
                if !plan.approved {
                    DMPrimaryButton(title: "Start challenge") { model.approveChallenge(plan.id) }
                }
            }
            DMFractionBar(fraction: progress.fraction)
            Text("\(progress.completedCount) goals complete · \(progress.remainingCount) remaining · \(progress.daysRemaining.map(String.init) ?? "–") days left in the window")
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
            if running || (plan.approved && model.localToday >= plan.draft.starts) {
                todayChecklist(plan)
                calendar(plan)
            }
            ForEach(goals) { goal in
                goalRow(goal, plan: plan)
            }
            Text("Weekly reviews").font(.headline)
            ForEach(plan.reviews.filter { $0.kind == .weekly }) { review in
                reviewRow(review, plan: plan)
            }
            Toggle("Challenge reminder", isOn: reminderBinding(plan))
            Text("The reminder is sent on a working day, after your reminder time, when today is not a planned rest day and the engineering check is still open. It stays quiet until you start the challenge.")
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
        }
    }

    private func statusLine(_ plan: ChallengePlan, running: Bool) -> String {
        if running { return "In progress. \(plan.draft.starts.raw) – \(plan.draft.ends.raw)" }
        if plan.approved && model.localToday < plan.draft.starts {
            return "Approved. It begins \(plan.draft.starts.raw). Today is outside the challenge and is not a missed day."
        }
        return "Not started. Targets can be edited before you approve it."
    }

    private func todayChecklist(_ plan: ChallengePlan) -> some View {
        let today = model.localToday
        guard today >= plan.draft.starts, today <= plan.draft.ends else {
            return AnyView(EmptyView())
        }
        let check = plan.checks.first { $0.date == today } ?? ChallengeDayCheck(date: today)
        return AnyView(DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today’s focus").font(.headline)
                Toggle("Learning", isOn: checkBinding(plan, check, \.didLearning))
                Toggle("Engineering work", isOn: checkBinding(plan, check, \.didEngineering))
                Text("Coding and project development share this check. Writing, research, and other work go in the note.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                Toggle("Rest day", isOn: checkBinding(plan, check, \.isRest))
                TextField("Writing, research, or other work", text: noteBinding(plan, check)).textFieldStyle(.roundedBorder)
            }
        })
    }

    private func calendar(_ plan: ChallengePlan) -> some View {
        let days = ChallengeCalendarBuilder.days(of: plan, today: model.localToday, calendar: .current)
        return DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("December").font(.headline)
                Text("An unmarked day stays open. DevMomentum does not turn a missing check or an unsynced day into a miss.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(days) { day in
                        VStack(spacing: 2) {
                            Text(String(day.date.raw.suffix(2)))
                                .font(.caption.weight(day.date == model.localToday ? .bold : .regular))
                            Text(mark(day))
                                .font(.caption2)
                                .foregroundStyle(colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(dayFill(day), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(day.date == model.localToday ? colors.accent : Color.clear, lineWidth: 1.5)
                        )
                    }
                }
            }
        }
    }

    private func mark(_ day: ChallengeDayCheck) -> String {
        if day.date > model.localToday { return "Soon" }
        if day.isRest { return "Rest" }
        if day.didEngineering || day.didLearning { return "Done" }
        if day.date == model.localToday { return "Today" }
        return "Open"
    }

    private func dayFill(_ day: ChallengeDayCheck) -> Color {
        if day.isRest { return colors.elevated }
        if day.didEngineering || day.didLearning { return colors.accent.opacity(0.22) }
        return colors.secondaryBackground
    }

    private func goalRow(_ goal: ChallengeGoal, plan: ChallengePlan) -> some View {
        let evidence = model.challengeEvidence(for: plan)
        let automatic = ChallengeScoring.isAutomatic(goal.id)
        let counted = ChallengeScoring.countsTowardTotal(goal, evidence: evidence)
        let shown = counted ? goal.progress : 0
        return DMCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(goal.name).font(.headline)
                if counted {
                    DMFractionBar(fraction: goal.target > 0 ? min(shown / goal.target, 1) : 0)
                    Text("\(format(shown)) of \(format(goal.target)) \(goal.unit)")
                        .font(.subheadline)
                        .foregroundStyle(colors.textSecondary)
                } else {
                    Text("Not verified")
                        .font(.subheadline)
                        .foregroundStyle(colors.textSecondary)
                }
                Text(ChallengeScoring.explanation(for: goal.id, evidence: evidence))
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                if !automatic {
                    Stepper("Recorded \(format(storedProgress(goal, plan: plan)))", value: manualBinding(plan, goal), in: 0...max(goal.target * 2, 1))
                }
                Stepper("Target \(format(goal.target))", value: targetBinding(plan, goal), in: 0...500)
            }
        }
    }

    private func reviewRow(_ review: ChallengeReview, plan: ChallengePlan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(review.title, isOn: reviewBinding(plan, review))
            TextField("Review note", text: reviewNoteBinding(plan, review)).textFieldStyle(.roundedBorder)
        }
    }

    private func yearSection(_ plan: ChallengePlan) -> some View {
        let canStart = ChallengeActivation.canApprove(plan, today: model.localToday)
        return VStack(alignment: .leading, spacing: 12) {
            Text("2027 — The Year of Intentional Engineering")
                .font(.system(size: 28, weight: .semibold))
            Text(canStart ? "The year has started. You can activate this challenge." : "You can set the targets now. Activation stays off until \(plan.draft.starts.raw).")
                .foregroundStyle(colors.textSecondary)
            if canStart && !plan.approved {
                DMPrimaryButton(title: "Activate 2027") { model.approveChallenge(plan.id) }
            }
            let evidence = model.challengeEvidence(for: plan)
            ForEach(ChallengeScoring.displayedGoals(plan, evidence: evidence)) { goal in
                let pace = ChallengeScoring.pace(goal: goal, plan: plan, today: model.localToday, calendar: .current, evidence: evidence)
                let counted = ChallengeScoring.countsTowardTotal(goal, evidence: evidence)
                DMCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(goal.name).font(.headline)
                        Stepper("Target \(format(goal.target))", value: targetBinding(plan, goal), in: 0...10000)
                        if counted {
                            Text("Expected by today \(format(pace.expected)) · Actual \(format(pace.actual))")
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                        } else {
                            Text("Expected by today \(format(pace.expected)) · Actual not verified")
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                        }
                        Text(ChallengeScoring.explanation(for: goal.id, evidence: evidence))
                            .font(.caption)
                            .foregroundStyle(colors.textSecondary)
                        if !ChallengeScoring.isAutomatic(goal.id) {
                            Stepper("Recorded \(format(storedProgress(goal, plan: plan)))", value: manualBinding(plan, goal), in: 0...10000)
                        }
                    }
                }
            }
            Text("Quarterly reviews and monthly checkpoints").font(.headline)
            ForEach(plan.reviews) { review in
                reviewRow(review, plan: plan)
            }
            Text("Expected progress is the target multiplied by how much of the span from the start date to the end date has passed. Before 1 January 2027 that expected value is zero. Commits, learning hours, and Python sessions follow GitHub or completed study sessions inside 2027. Active days count each day once when GitHub or a recorded study session, project log, or completed milestone shows engineering work. The other goals use the recorded number. This challenge does not start on its own.")
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
        }
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private func storedProgress(_ goal: ChallengeGoal, plan: ChallengePlan) -> Double {
        plan.draft.goals.first { $0.id == goal.id }?.progress ?? 0
    }

    private func mutate(_ plan: ChallengePlan, _ body: (inout ChallengePlan) -> Void) {
        var copy = plan
        body(&copy)
        model.updateChallenge(copy)
    }

    private func targetBinding(_ plan: ChallengePlan, _ goal: ChallengeGoal) -> Binding<Double> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.draft.goals.first { $0.id == goal.id }?.target ?? goal.target },
            set: { newValue in
                mutate(plan) { copy in
                    guard let index = copy.draft.goals.firstIndex(where: { $0.id == goal.id }) else { return }
                    copy.draft.goals[index].target = newValue
                }
            }
        )
    }

    private func manualBinding(_ plan: ChallengePlan, _ goal: ChallengeGoal) -> Binding<Double> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.draft.goals.first { $0.id == goal.id }?.progress ?? 0 },
            set: { newValue in
                mutate(plan) { copy in
                    guard let index = copy.draft.goals.firstIndex(where: { $0.id == goal.id }) else { return }
                    copy.draft.goals[index].progress = newValue
                }
            }
        )
    }

    private func checkBinding(_ plan: ChallengePlan, _ check: ChallengeDayCheck, _ keyPath: WritableKeyPath<ChallengeDayCheck, Bool>) -> Binding<Bool> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.checks.first { $0.date == check.date }?[keyPath: keyPath] ?? false },
            set: { newValue in
                mutate(plan) { copy in
                    if let index = copy.checks.firstIndex(where: { $0.date == check.date }) {
                        copy.checks[index][keyPath: keyPath] = newValue
                    } else {
                        var created = check
                        created[keyPath: keyPath] = newValue
                        copy.checks.append(created)
                    }
                }
            }
        )
    }

    private func noteBinding(_ plan: ChallengePlan, _ check: ChallengeDayCheck) -> Binding<String> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.checks.first { $0.date == check.date }?.note ?? "" },
            set: { newValue in
                mutate(plan) { copy in
                    if let index = copy.checks.firstIndex(where: { $0.date == check.date }) {
                        copy.checks[index].note = newValue
                    } else {
                        var created = check
                        created.note = newValue
                        copy.checks.append(created)
                    }
                }
            }
        )
    }

    private func reviewBinding(_ plan: ChallengePlan, _ review: ChallengeReview) -> Binding<Bool> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.reviews.first { $0.id == review.id }?.isComplete ?? false },
            set: { newValue in
                mutate(plan) { copy in
                    guard let index = copy.reviews.firstIndex(where: { $0.id == review.id }) else { return }
                    copy.reviews[index].isComplete = newValue
                }
            }
        )
    }

    private func reviewNoteBinding(_ plan: ChallengePlan, _ review: ChallengeReview) -> Binding<String> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.reviews.first { $0.id == review.id }?.note ?? "" },
            set: { newValue in
                mutate(plan) { copy in
                    guard let index = copy.reviews.firstIndex(where: { $0.id == review.id }) else { return }
                    copy.reviews[index].note = newValue
                }
            }
        )
    }

    private func reminderBinding(_ plan: ChallengePlan) -> Binding<Bool> {
        Binding(
            get: { model.challenges.first { $0.id == plan.id }?.reminderEnabled ?? true },
            set: { newValue in mutate(plan) { $0.reminderEnabled = newValue } }
        )
    }
}
