import SwiftUI
import Charts
import DevMomentumCore

struct AnalyticsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors

    var body: some View {
        let complete = model.goals.filter { goal in
            if case .tracked(_, _, let done) = model.goalReadout(goal) { return done }
            return false
        }.count
        let report = AnalyticsMath.report(
            days: model.days,
            activities: model.activities,
            sessions: model.sessions,
            projects: model.projects,
            goalsComplete: complete,
            goalCount: model.goals.count,
            calendar: .current
        )
        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DMPageHeader(title: "Engineering Analytics", message: "Habits you can verify. Contribution volume is not a measure of engineering quality.")
                Text("Study hours and project activity cover every saved record. Contribution charts use the cached year. There is no second comparison period stored.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                HStack(spacing: 12) {
                    DMStat(title: "Contributions", value: model.sync.year.map { "\($0.totalContributions)" } ?? "–")
                    DMStat(title: "Counted commits", value: model.sync.year.map { "\($0.commitContributions)" } ?? "–")
                    DMStat(title: "Active days", value: model.sync.year == nil ? "–" : "\(model.yearStats.activeDays)")
                    DMStat(title: "Learning hours", value: String(format: "%.1f", report.learningHours))
                    DMStat(title: "Goals", value: "\(report.completedGoals)/\(report.goalCount)")
                    DMStat(title: "Project logs", value: "\(report.recordedProjectActivities)")
                }
                Text(report.weeklySummary)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                chart("Monthly contributions", empty: "No monthly squares are cached.") {
                    Chart(model.yearStats.months) { month in
                        BarMark(x: .value("Month", month.label), y: .value("Contributions", month.total))
                            .foregroundStyle(colors.accent)
                            .cornerRadius(4)
                    }
                }
                chart("Recent weeks", empty: "No weekly squares are cached.") {
                    Chart(model.yearStats.recentWeeks) { week in
                        BarMark(x: .value("Week", week.label), y: .value("Contributions", week.total))
                            .foregroundStyle(colors.accentText)
                            .cornerRadius(4)
                    }
                }
                balance(report)
                DMCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Repositories in the latest sample").font(.headline)
                        if report.repositoryNames.isEmpty {
                            Text("No repository sample is cached.").foregroundStyle(colors.textSecondary)
                        }
                        ForEach(report.repositoryNames, id: \.self) { name in
                            Text(name).font(.subheadline)
                        }
                        Text("This list is the latest sync sample. It is not a complete ranking of the year, and it is not split into public and private totals.")
                            .font(.caption)
                            .foregroundStyle(colors.muted)
                    }
                }
                Text("Goal completion is the current count. DevMomentum does not keep a historical goal series, so there is no goal trend to draw.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
            .padding(28)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .background(colors.background)
    }

    private func chart<Content: View>(_ title: String, empty: String, @ViewBuilder content: () -> Content) -> some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                if model.yearStats.months.isEmpty && title.contains("Month") || model.yearStats.recentWeeks.isEmpty && title.contains("Week") {
                    Text(empty).foregroundStyle(colors.textSecondary)
                } else {
                    content()
                        .chartYAxis {
                            AxisMarks(position: .leading) { _ in
                                AxisGridLine().foregroundStyle(colors.border.opacity(0.7))
                                AxisValueLabel().foregroundStyle(colors.muted)
                            }
                        }
                        .frame(height: 200)
                }
            }
        }
    }

    private func balance(_ report: AnalyticsReport) -> some View {
        let rows = [
            ("Learning sessions", report.learningHours),
            ("Product logs", Double(report.productActivities)),
            ("Learning-project logs", Double(report.learningProjectActivities))
        ]
        return DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recorded balance").font(.headline)
                Text("Only work with an explicit category is shown. Research and open source appear when a project uses that category and has a recorded log.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
                ForEach(categoryCounts, id: \.0) { name, count in
                    HStack {
                        Text(name)
                        Spacer()
                        Text("\(count)").monospacedDigit()
                    }
                    .font(.subheadline)
                }
                Text("Completed study hours: \(String(format: "%.1f", rows[0].1)). These hours are not added to the project logs.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
            }
        }
    }

    private var categoryCounts: [(String, Int)] {
        ProjectCategory.allCases.map { category in
            let count = model.projects.filter { $0.category == category }.reduce(0) { $0 + $1.activity.count }
            return (category.title, count)
        }.filter { $0.1 > 0 }
    }
}
