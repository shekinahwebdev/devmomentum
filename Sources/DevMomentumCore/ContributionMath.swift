import Foundation

public struct GoalSnapshot: Equatable, Sendable {
    public var current: Int
    public var target: Int
    public var fraction: Double
    public var remaining: Int
    public var isComplete: Bool

    public init(current: Int, target: Int, fraction: Double, remaining: Int, isComplete: Bool) {
        self.current = current
        self.target = target
        self.fraction = fraction
        self.remaining = remaining
        self.isComplete = isComplete
    }
}

public enum GoalMath {
    public static func snapshot(current: Int, target: Int) -> GoalSnapshot {
        let safeCurrent = max(0, current)
        guard target > 0 else {
            return GoalSnapshot(current: safeCurrent, target: 0, fraction: 0, remaining: 0, isComplete: false)
        }
        let remaining = max(0, target - safeCurrent)
        return GoalSnapshot(
            current: safeCurrent,
            target: target,
            fraction: Double(safeCurrent) / Double(target),
            remaining: remaining,
            isComplete: safeCurrent >= target
        )
    }
}

public struct StreakResult: Equatable, Sendable {
    public var current: Int
    public var longest: Int
    /// The earlier day where the current walk stopped because that day is not in the cache.
    /// A missing day is unknown. It is not stored or displayed as zero.
    public var missingEarlierDay: DateKey?

    public init(current: Int, longest: Int, missingEarlierDay: DateKey? = nil) {
        self.current = current
        self.longest = longest
        self.missingEarlierDay = missingEarlierDay
    }
}

public enum StreakCalculator {
    /// Rest days neither extend nor break a streak.
    /// Today with a missing value or an explicit zero stays open, so it does not break the streak.
    /// A missing earlier day is unknown. It ends the walk and is not stored as zero.
    public static func calculate(
        days: [DateKey: Int],
        today: DateKey,
        rest: RestPolicy,
        calendar: Calendar
    ) -> StreakResult {
        let current = currentStreak(days: days, today: today, rest: rest, calendar: calendar)
        return StreakResult(
            current: current.count,
            longest: longestStreak(days: days, rest: rest, calendar: calendar),
            missingEarlierDay: current.missingEarlierDay
        )
    }

    private static func currentStreak(
        days: [DateKey: Int],
        today: DateKey,
        rest: RestPolicy,
        calendar: Calendar
    ) -> (count: Int, missingEarlierDay: DateKey?) {
        var cursor: DateKey? = today
        var skippingOpenToday = true
        var count = 0
        var guardrail = 0
        while let day = cursor, guardrail < 800 {
            guardrail += 1
            if rest.isRest(day, calendar: calendar) {
                cursor = day.addingDays(-1, calendar: calendar)
                continue
            }
            if skippingOpenToday && day == today {
                skippingOpenToday = false
                if let value = days[day], value > 0 {
                    count += 1
                }
                cursor = day.addingDays(-1, calendar: calendar)
                continue
            }
            guard let value = days[day] else {
                return (count, day)
            }
            if value > 0 {
                count += 1
                cursor = day.addingDays(-1, calendar: calendar)
            } else {
                break
            }
        }
        return (count, nil)
    }

    private static func longestStreak(
        days: [DateKey: Int],
        rest: RestPolicy,
        calendar: Calendar
    ) -> Int {
        guard let start = days.keys.min(), let end = days.keys.max() else { return 0 }
        var cursor: DateKey? = start
        var run = 0
        var best = 0
        var guardrail = 0
        while let day = cursor, day <= end, guardrail < 800 {
            guardrail += 1
            if rest.isRest(day, calendar: calendar) {
                cursor = day.addingDays(1, calendar: calendar)
                continue
            }
            guard let value = days[day] else {
                best = max(best, run)
                run = 0
                cursor = day.addingDays(1, calendar: calendar)
                continue
            }
            if value > 0 {
                run += 1
                best = max(best, run)
            } else {
                best = max(best, run)
                run = 0
            }
            cursor = day.addingDays(1, calendar: calendar)
        }
        return max(best, run)
    }
}

public struct MonthBucket: Equatable, Sendable, Identifiable {
    public var month: Int
    public var total: Int
    public var label: String
    public var id: Int { month }

    public init(month: Int, total: Int, label: String) {
        self.month = month
        self.total = total
        self.label = label
    }
}

public struct WeekBucket: Equatable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var total: Int

    public init(id: String, label: String, total: Int) {
        self.id = id
        self.label = label
        self.total = total
    }
}

public struct YearStats: Equatable, Sendable {
    public var activeDays: Int
    public var averageContributionsPerActiveDay: Double?
    public var mostActiveMonth: MonthBucket?
    public var months: [MonthBucket]
    public var recentWeeks: [WeekBucket]

    public init(
        activeDays: Int,
        averageContributionsPerActiveDay: Double?,
        mostActiveMonth: MonthBucket?,
        months: [MonthBucket],
        recentWeeks: [WeekBucket]
    ) {
        self.activeDays = activeDays
        self.averageContributionsPerActiveDay = averageContributionsPerActiveDay
        self.mostActiveMonth = mostActiveMonth
        self.months = months
        self.recentWeeks = recentWeeks
    }
}

public enum ContributionMath {
    /// Uses calendar contribution counts only. Category totals are not added in.
    public static func yearStats(days: [ContributionDay], year: Int, calendar: Calendar) -> YearStats {
        let scoped = days.filter { $0.date.year == year }
        let active = scoped.filter { $0.count > 0 }
        let average: Double? = active.isEmpty ? nil : Double(active.reduce(0) { $0 + $1.count }) / Double(active.count)
        let symbols = calendar.monthSymbols
        var byMonth: [Int: Int] = [:]
        var presentMonths: Set<Int> = []
        for day in scoped {
            guard let month = day.date.month else { continue }
            presentMonths.insert(month)
            byMonth[month, default: 0] += day.count
        }
        let months = presentMonths.sorted().map { month in
            MonthBucket(month: month, total: byMonth[month] ?? 0, label: symbols.indices.contains(month - 1) ? symbols[month - 1] : "\(month)")
        }
        let most = months.max { lhs, rhs in
            if lhs.total == rhs.total { return lhs.month < rhs.month }
            return lhs.total < rhs.total
        }
        return YearStats(
            activeDays: active.count,
            averageContributionsPerActiveDay: average,
            mostActiveMonth: most,
            months: months,
            recentWeeks: weeks(days: scoped, calendar: calendar)
        )
    }

    public static func activeDays(inWeekOf today: DateKey, days: [DateKey: Int], calendar: Calendar) -> Int {
        guard let date = today.date(in: calendar),
              let interval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return 0
        }
        var cursor = DateKey(date: interval.start, calendar: calendar)
        let end = DateKey(date: interval.end.addingTimeInterval(-1), calendar: calendar)
        var count = 0
        var guardrail = 0
        while cursor <= end, guardrail < 10 {
            guardrail += 1
            if let value = days[cursor], value > 0 { count += 1 }
            guard let next = cursor.addingDays(1, calendar: calendar) else { break }
            cursor = next
        }
        return count
    }

    public static func canonicalTotal(of collection: ContributionCollection) -> Int {
        collection.totalContributions
    }

    public static func categorySum(of collection: ContributionCollection) -> Int {
        collection.commitContributions
            + collection.issueContributions
            + collection.pullRequestContributions
            + collection.reviewContributions
            + collection.repositoryContributions
    }

    private static func weeks(days: [ContributionDay], calendar: Calendar) -> [WeekBucket] {
        var totals: [DateKey: Int] = [:]
        for day in days {
            guard let date = day.date.date(in: calendar),
                  let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { continue }
            let start = DateKey(date: interval.start, calendar: calendar)
            totals[start, default: 0] += day.count
        }
        return totals.keys.sorted().suffix(8).map { key in
            WeekBucket(id: key.raw, label: String(key.raw.dropFirst(5)), total: totals[key] ?? 0)
        }
    }
}

public enum TodayVerification: Equatable, Sendable {
    case verified(commits: Int, contributions: Int, issues: Int, pullRequests: Int, reviews: Int)
    case unavailable(String)
}

public enum TodayBoard {
    public static func verify(recordDay: DateKey?, commits: Int?, contributions: Int?, issues: Int?, pullRequests: Int?, reviews: Int?, localToday: DateKey) -> TodayVerification {
        guard let recordDay, recordDay == localToday,
              let commits, let contributions, let issues, let pullRequests, let reviews else {
            return .unavailable("The last successful sync does not include today. DevMomentum will not treat that as zero.")
        }
        return .verified(
            commits: commits,
            contributions: contributions,
            issues: issues,
            pullRequests: pullRequests,
            reviews: reviews
        )
    }
}

public enum PrivateContributionCopy {
    public static func explanation(restrictedCount: Int, hasRestricted: Bool, sawPrivateRepository: Bool) -> String {
        if hasRestricted || restrictedCount > 0 {
            var text = "GitHub reports \(restrictedCount) contribution\(restrictedCount == 1 ? "" : "s") that this token cannot open. That number is not the total of your private work."
            if sawPrivateRepository {
                text += " Some private repositories were visible and their qualifying activity is included in the combined totals."
            }
            return text
        }
        var text = "GitHub did not report a separate private total. A restricted count of zero does not mean there was no private activity. Private contribution counts have to be enabled on your GitHub profile, and this token only sees repositories it was granted."
        if sawPrivateRepository {
            text += " Some private repositories were visible to this token. Their qualifying activity is included in the combined totals, not shown as its own complete private total."
        }
        return text
    }
}

public enum ActivityPrivacy {
    public static func repositoryLabel(_ event: ActivityEvent, maskPrivate: Bool) -> String {
        if event.isRestricted || event.repositoryName.isEmpty { return "Private activity" }
        if event.isPrivate && maskPrivate { return "Private repository" }
        return event.repositoryName
    }

    public static func detailLabel(_ event: ActivityEvent, maskPrivate: Bool) -> String {
        if event.isRestricted || (event.isPrivate && maskPrivate) { return "Details hidden" }
        guard let detail = event.detail, !detail.isEmpty else { return "Message unavailable" }
        switch event.detailSource {
        case .defaultBranchCommit:
            return "Latest default-branch commit: \(detail)"
        case .issueTitle:
            return "Issue: \(detail)"
        case .pullRequestTitle:
            return "Pull request: \(detail)"
        case .review:
            return "Review on: \(detail)"
        case .unavailable:
            return detail
        }
    }
}

public enum MenuBarText {
    public static func label(mode: MenuBarMode, verifiedCommits: Int?, target: Int) -> String {
        switch mode {
        case .icon:
            return ""
        case .commits:
            guard let verifiedCommits else { return "–" }
            return String(verifiedCommits)
        case .progress:
            guard let verifiedCommits else { return "DevMomentum · –" }
            return "DevMomentum · \(verifiedCommits)/\(max(target, 0))"
        }
    }
}

public enum Greeting {
    public static func text(name: String?, at date: Date, calendar: Calendar) -> String {
        let hour = calendar.component(.hour, from: date)
        let salutation: String
        switch hour {
        case 5..<12: salutation = "Good morning"
        case 12..<17: salutation = "Good afternoon"
        default: salutation = "Good evening"
        }
        let person = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let person, !person.isEmpty {
            return "\(salutation), \(person)"
        }
        return salutation
    }
}

public enum DeadlineStatus: Equatable, Sendable {
    case upcoming(days: Int)
    case dueToday
    case overdue(days: Int)
}

public enum DeadlineCalculator {
    public static func status(deadline: DateKey, today: DateKey, calendar: Calendar) -> DeadlineStatus? {
        guard let deadlineDate = deadline.date(in: calendar),
              let todayDate = today.date(in: calendar) else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: todayDate), to: calendar.startOfDay(for: deadlineDate)).day ?? 0
        if days > 0 { return .upcoming(days: days) }
        if days == 0 { return .dueToday }
        return .overdue(days: abs(days))
    }
}
