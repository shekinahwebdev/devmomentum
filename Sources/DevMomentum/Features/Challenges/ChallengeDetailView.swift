import SwiftUI
import DevMomentumCore

struct ChallengeDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    let planID: UUID
    @State private var showEdit = false
    @State private var confirmDelete = false

    private var plan: ChallengePlan? {
        model.challenges.first { $0.id == planID }
    }

    var body: some View {
        if let plan {
            content(plan)
        }
    }

    @ViewBuilder
    private func content(_ plan: ChallengePlan) -> some View {
        let running = ChallengeActivation.running(plan, today: model.localToday)
        let evidence = model.challengeEvidence(for: plan)
        let goals = ChallengeScoring.displayedGoals(plan, evidence: evidence)
        let progress = ChallengeMath.progress(of: ChallengeDraft(
            name: plan.draft.name,
            summary: plan.draft.summary,
            starts: plan.draft.starts,
            ends: plan.draft.ends,
            goals: ChallengeScoring.countedGoals(plan, evidence: evidence),
            isActive: running,
            activation: plan.draft.activation
        ), on: model.localToday, calendar: .current)
        let paceLayout = ChallengeLifecycle.prefersPaceLayout(plan)
        let canApprove = ChallengeActivation.canApprove(plan, today: model.localToday)
        let analytics = ChallengeAnalytics.summary(for: plan, evidence: evidence, today: model.localToday, calendar: .current)
        let recordStatus = ChallengeLifecycle.recordStatus(of: plan, today: model.localToday)

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(plan.draft.name)
                        .font(.title2.weight(.semibold))
                    if !plan.draft.summary.isEmpty {
                        Text(plan.draft.summary)
                            .font(.subheadline)
                            .foregroundStyle(colors.textSecondary)
                    }
                    Text(statusLine(plan, running: running))
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                    Text("\(plan.draft.starts.raw) – \(plan.draft.ends.raw)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(colors.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    if !plan.approved, canApprove {
                        DMPrimaryButton(title: "Start challenge") { model.approveChallenge(plan.id) }
                    } else if !plan.approved {
                        Text("Starts \(plan.draft.starts.raw)")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                    }
                    Menu("Manage") {
                        Button("Edit details") { showEdit = true }
                        Button("Duplicate") { model.duplicateChallenge(plan.id) }
                        if plan.archived {
                            Button("Restore from archive") { model.restoreChallenge(plan.id) }
                        } else {
                            Button("Archive") { model.archiveChallenge(plan.id) }
                        }
                        if plan.userCompletedAt == nil, plan.approved {
                            Button("Mark completed") { model.markChallengeCompleted(plan.id) }
                        }
                        Divider()
                        Button("Delete permanently…", role: .destructive) { confirmDelete = true }
                    }
                }
            }

            DMFractionBar(fraction: progress.fraction)
            Text("\(progress.completedCount) goals complete · \(progress.remainingCount) remaining · \(progress.daysRemaining.map(String.init) ?? "–") days left")
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
            DMCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Challenge analytics").font(.headline)
                    Text("Status: \(recordStatus.rawValue.capitalized) · \(analytics.paceLabel)")
                        .font(.subheadline)
                    Text("Consistency \(Int(analytics.consistencyFraction * 100))% · \(analytics.weeklyChecklistDays) active days this week")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                    Text("Day \(analytics.elapsedDayCount) of \(analytics.totalDayCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(colors.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if running || (plan.approved && model.localToday >= plan.draft.starts && model.localToday <= plan.draft.ends) {
                if !paceLayout {
                    todayChecklist(plan)
                    calendar(plan)
                }
            }

            Text("Goals").font(.headline)
            ForEach(goals) { goal in
                goalRow(goal, plan: plan)
            }

            if !paceLayout {
                Text("Reviews").font(.headline)
                ForEach(plan.reviews.filter { $0.kind == .weekly }) { review in
                    reviewRow(review, plan: plan)
                }
            } else {
                Text("Reviews and checkpoints").font(.headline)
                ForEach(plan.reviews) { review in
                    reviewRow(review, plan: plan)
                }
                Text("Expected progress follows elapsed time in the challenge window. Commits and learning hours use GitHub and completed sessions inside your dates.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }

            Toggle("Challenge reminder", isOn: reminderBinding(plan))
            Text("One challenge checklist reminder is sent per day for an active challenge with this toggle on.")
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
        .padding(16)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .sheet(isPresented: $showEdit) {
            if let live = model.challenges.first(where: { $0.id == planID }) {
                ChallengeEditSheet(plan: live)
            }
        }
        .confirmationDialog(
            "Delete this challenge permanently?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete challenge", role: .destructive) {
                model.permanentlyDeleteChallenge(plan.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Sessions, GitHub activity, focus work, and project records are not deleted.")
        }
    }

    private func statusLine(_ plan: ChallengePlan, running: Bool) -> String {
        switch ChallengeLifecycle.recordStatus(of: plan, today: model.localToday) {
        case .draft: return "Draft · not started"
        case .upcoming: return plan.approved ? "Approved · begins \(plan.draft.starts.raw)" : "Approved · waiting for start"
        case .active: return running ? "In progress" : "Active window"
        case .completed: return "Completed on \(plan.userCompletedAt?.raw ?? "–")"
        case .ended: return "Ended · past \(plan.draft.ends.raw)"
        case .archived: return "Archived"
        }
    }

    private func todayChecklist(_ plan: ChallengePlan) -> some View {
        let today = model.localToday
        guard today >= plan.draft.starts, today <= plan.draft.ends else {
            return AnyView(EmptyView())
        }
        let check = plan.checks.first { $0.date == today } ?? ChallengeDayCheck(date: today)
        let items = ChallengeChecklistEditing.activeItems(plan.draft.checklistItems)
        return AnyView(DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today’s focus").font(.headline)
                if items.isEmpty {
                    Toggle("Learning", isOn: checkBinding(plan, check, \.didLearning))
                    Toggle("Engineering work", isOn: checkBinding(plan, check, \.didEngineering))
                    Toggle("Rest day", isOn: checkBinding(plan, check, \.isRest))
                } else {
                    ForEach(items) { item in
                        Toggle(checklistLabel(item), isOn: itemBinding(plan, check, item.id))
                    }
                }
                TextField("Notes", text: noteBinding(plan, check)).textFieldStyle(.roundedBorder)
            }
        })
    }

    private func calendar(_ plan: ChallengePlan) -> some View {
        let days = ChallengeCalendarBuilder.days(of: plan, today: model.localToday, calendar: .current)
        let title = monthTitle(plan.draft.starts)
        return DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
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
                    }
                }
            }
        }
    }

    private func monthTitle(_ start: DateKey) -> String {
        let parts = start.raw.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]) else { return "Calendar" }
        return Calendar.current.monthSymbols[month - 1]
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
        let automatic = ChallengeScoring.isAutomatic(goal)
        let counted = ChallengeScoring.countsTowardTotal(goal, evidence: evidence)
        let shown = counted ? goal.progress : 0
        let pace = ChallengeScoring.pace(goal: goal, plan: plan, today: model.localToday, calendar: .current, evidence: evidence)
        let paceLayout = ChallengeLifecycle.prefersPaceLayout(plan)
        return DMCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(goal.name).font(.headline)
                    Spacer()
                    Text(automatic ? "Automatic" : "Manual")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(automatic ? colors.accentText : colors.muted)
                }
                if counted {
                    DMFractionBar(fraction: goal.target > 0 ? min(shown / goal.target, 1) : 0)
                    Text("\(format(shown)) of \(format(goal.target)) \(goal.unit)")
                        .font(.subheadline)
                        .foregroundStyle(colors.textSecondary)
                } else {
                    Text("Waiting on GitHub verification")
                        .font(.subheadline)
                        .foregroundStyle(colors.textSecondary)
                }
                if paceLayout, counted {
                    Text("Expected by today \(format(pace.expected)) · Actual \(format(pace.actual))")
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
                Text(ChallengeScoring.explanation(for: goal, evidence: evidence))
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                if !automatic {
                    Stepper("Recorded \(format(storedProgress(goal, plan: plan)))", value: manualBinding(plan, goal), in: 0...max(goal.target * 2, 1))
                }
                Stepper("Target \(format(goal.target))", value: targetBinding(plan, goal), in: 0...10_000)
            }
        }
    }

    private func reviewRow(_ review: ChallengeReview, plan: ChallengePlan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(review.title, isOn: reviewBinding(plan, review))
            TextField("Review note", text: reviewNoteBinding(plan, review)).textFieldStyle(.roundedBorder)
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

    private func checklistLabel(_ item: ChallengeChecklistItem) -> String {
        switch item.cadence {
        case .daily: return item.title
        case .weekly: return "\(item.title) (weekly)"
        }
    }

    private func itemBinding(_ plan: ChallengePlan, _ check: ChallengeDayCheck, _ itemID: String) -> Binding<Bool> {
        Binding(
            get: {
                model.challenges.first { $0.id == plan.id }?
                    .checks.first { $0.date == check.date }?
                    .itemCompletions[itemID] ?? false
            },
            set: { newValue in
                mutate(plan) { copy in
                    if let index = copy.checks.firstIndex(where: { $0.date == check.date }) {
                        copy.checks[index].itemCompletions[itemID] = newValue
                    } else {
                        var created = check
                        created.itemCompletions[itemID] = newValue
                        copy.checks.append(created)
                    }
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