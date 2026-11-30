import SwiftUI
import Charts
import DevMomentumCore

struct ContributionsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var selectedMonth: String?
    @State private var selectedWeek: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Contributions")
                        .font(.system(size: 34, weight: .semibold))
                    Spacer()
                    Text(model.lastSyncText)
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
                if model.sync.year == nil {
                    DMEmptyState(title: "No contribution cache yet", message: "Connect GitHub and refresh. Until a sync succeeds, this page stays empty instead of showing zeros.")
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        summaryNumber("Total", "\(model.sync.year?.totalContributions ?? 0)", "Calendar total. Types below are not added again.")
                        summaryNumber("Commits", "\(model.sync.year?.commitContributions ?? 0)", "GitHub’s commit contribution field.")
                        summaryNumber("Active days", "\(model.yearStats.activeDays)", "Days whose square is above zero.")
                        summaryNumber("Average", averageText, "Contributions per active day, not commits.")
                    }
                    HeatmapView()
                    chartCard(title: "Monthly contributions", subtitle: selectedMonthSummary) {
                        if model.yearStats.months.isEmpty {
                            Text("No monthly squares in the cache.")
                                .foregroundStyle(colors.textSecondary)
                        } else {
                            Chart(model.yearStats.months) { month in
                                BarMark(
                                    x: .value("Month", month.label),
                                    y: .value("Contributions", month.total)
                                )
                                .foregroundStyle(selectedMonth == nil || selectedMonth == month.label ? colors.accent : colors.accent.opacity(0.35))
                                .cornerRadius(4)
                            }
                            .chartXSelection(value: $selectedMonth)
                            .chartYAxis {
                                AxisMarks(position: .leading) { _ in
                                    AxisGridLine().foregroundStyle(colors.border.opacity(0.7))
                                    AxisValueLabel().foregroundStyle(colors.muted)
                                }
                            }
                            .chartXAxis {
                                AxisMarks { _ in
                                    AxisValueLabel().foregroundStyle(colors.muted)
                                }
                            }
                            .frame(height: 220)
                            .accessibilityLabel("Monthly GitHub contributions")
                        }
                    }
                    chartCard(title: "Recent weeks", subtitle: selectedWeekSummary) {
                        if model.yearStats.recentWeeks.isEmpty {
                            Text("No weekly squares in the cache.")
                                .foregroundStyle(colors.textSecondary)
                        } else {
                            Chart(model.yearStats.recentWeeks) { week in
                                BarMark(
                                    x: .value("Week", week.label),
                                    y: .value("Contributions", week.total)
                                )
                                .foregroundStyle(selectedWeek == nil || selectedWeek == week.label ? colors.accentText : colors.accentText.opacity(0.35))
                                .cornerRadius(4)
                            }
                            .chartXSelection(value: $selectedWeek)
                            .chartYAxis {
                                AxisMarks(position: .leading) { _ in
                                    AxisGridLine().foregroundStyle(colors.border.opacity(0.7))
                                    AxisValueLabel().foregroundStyle(colors.muted)
                                }
                            }
                            .chartXAxis {
                                AxisMarks { _ in
                                    AxisValueLabel().foregroundStyle(colors.muted)
                                }
                            }
                            .frame(height: 180)
                        }
                    }
                    typeCard
                    DisclosureGroup("Private contributions") {
                        Text(model.privateExplanation)
                            .font(.subheadline)
                            .foregroundStyle(colors.textSecondary)
                            .padding(.top, 6)
                        Text(HeatmapBuilder.splitExplanation)
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                            .padding(.top, 6)
                    }
                    DisclosureGroup("How GitHub counting works") {
                        Text("A contribution can be a commit, pull request, issue, or review that GitHub accepts for the profile graph. Commits usually need to land on the default branch or gh-pages, use an email linked to the account, and live in a repository GitHub is willing to count. Commits that are only on this Mac, or only on an unmerged branch, do not appear. The calendar total and the commit, pull request, issue, and review fields measure different things, so DevMomentum does not add them together.")
                            .font(.subheadline)
                            .foregroundStyle(colors.textSecondary)
                            .padding(.top, 8)
                    }
                }
            }
            .padding(24)
        }
        .background(colors.background)
    }

    private var averageText: String {
        guard let average = model.yearStats.averageContributionsPerActiveDay else { return "–" }
        return String(format: "%.1f", average)
    }

    private var selectedMonthSummary: String {
        if let selectedMonth, let month = model.yearStats.months.first(where: { $0.label == selectedMonth }) {
            return "\(month.label): \(month.total) contributions. Only months GitHub returned are shown."
        }
        return "Only months GitHub returned. A missing month is not drawn as zero."
    }

    private var selectedWeekSummary: String {
        if let selectedWeek, let week = model.yearStats.recentWeeks.first(where: { $0.label == selectedWeek }) {
            return "\(week.label): \(week.total) contributions."
        }
        return "Contribution totals for up to eight cached weeks."
    }

    private var typeCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Contribution types")
                    .font(.headline)
                Text("These are separate GitHub fields. Their sum is not the calendar total.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                typeRow("Pull requests", model.sync.year?.pullRequestContributions ?? 0)
                typeRow("Issues", model.sync.year?.issueContributions ?? 0)
                typeRow("Reviews", model.sync.year?.reviewContributions ?? 0)
                typeRow("Repositories created", model.sync.year?.repositoryContributions ?? 0)
            }
        }
    }

    private func summaryNumber(_ title: String, _ value: String, _ help: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(colors.muted)
            Text(value)
                .font(.system(size: 32, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(help)
    }

    private func typeRow(_ title: String, _ value: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(value)")
                .monospacedDigit()
        }
        .font(.subheadline)
    }

    private func chartCard<Content: View>(title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        DMCard {
            VStack(alignment: .leading, spacing: 12) {
                DMSectionHeader(title: title, subtitle: subtitle)
                content()
            }
        }
    }
}

struct ChallengePreview: View {
    @Environment(\.dmColors) private var colors
    private let draft = ChallengeTemplates.december2026()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(draft.name)
                        .font(.largeTitle.weight(.semibold))
                    PhasePill(text: "Not active")
                }
                DMBanner(tone: .warning, text: "This challenge is not tracking anything. Targets below are the suggested template, and progress stays at zero until you activate a challenge in a later phase. Your daily target on Overview is the goal that counts today.")
                ForEach(draft.goals) { goal in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(goal.name)
                                .font(.headline)
                            Text("Suggested target")
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                        }
                        Spacer()
                        Text("\(format(goal.target)) \(goal.unit)")
                            .monospacedDigit()
                    }
                    .padding(.vertical, 4)
                }
                Text("2027 — The Year of Intentional Engineering is an optional template. It will not turn on by itself.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
            }
            .padding(24)
        }
        .background(colors.background)
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }
}

struct PlannedFeatureView: View {
    @Environment(\.dmColors) private var colors
    var phase: String
    var summary: String
    var availableNow: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PhasePill(text: phase)
            Text(summary)
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
            DMCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Available now")
                        .font(.headline)
                    Text(availableNow)
                        .foregroundStyle(colors.textSecondary)
                }
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(colors.background)
    }
}
