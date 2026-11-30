import Foundation

public enum HeatmapIntensity: Equatable, Hashable, Sendable {
    case future
    case missing
    case none
    case level(Int)
}

public struct HeatmapCell: Equatable, Sendable, Identifiable {
    public var date: DateKey
    public var count: Int?
    public var intensity: HeatmapIntensity
    public var column: Int
    public var row: Int

    public var id: String { date.raw }

    public init(date: DateKey, count: Int?, intensity: HeatmapIntensity, column: Int, row: Int) {
        self.date = date
        self.count = count
        self.intensity = intensity
        self.column = column
        self.row = row
    }
}

public struct HeatmapMonthLabel: Equatable, Sendable, Identifiable {
    public var column: Int
    public var title: String
    public var id: String { "\(column)-\(title)" }

    public init(column: Int, title: String) {
        self.column = column
        self.title = title
    }
}

public struct HeatmapGrid: Equatable, Sendable {
    public var cells: [HeatmapCell]
    public var monthLabels: [HeatmapMonthLabel]
    public var weekdayLabels: [String]
    public var columnCount: Int

    public init(cells: [HeatmapCell], monthLabels: [HeatmapMonthLabel], weekdayLabels: [String], columnCount: Int) {
        self.cells = cells
        self.monthLabels = monthLabels
        self.weekdayLabels = weekdayLabels
        self.columnCount = columnCount
    }
}

public struct RepositorySample: Equatable, Sendable, Identifiable {
    public var name: String
    public var isPrivate: Bool
    public var commitCount: Int
    public var id: String { name }

    public init(name: String, isPrivate: Bool, commitCount: Int) {
        self.name = name
        self.isPrivate = isPrivate
        self.commitCount = commitCount
    }
}

public enum HeatmapBuilder {
    /// Draws only days that exist in `days`, plus an explicit missing cell when a day in the loaded span has no row.
    /// Days after `through` are future and are not given a zero count.
    public static func grid(days: [ContributionDay], year: Int, through: DateKey, calendar: Calendar) -> HeatmapGrid {
        let known = Dictionary(uniqueKeysWithValues: days.filter { $0.date.year == year }.map { ($0.date, $0) })
        let symbols = calendar.shortWeekdaySymbols
        let first = calendar.firstWeekday
        var weekdayLabels: [String] = []
        for offset in 0..<7 {
            let index = (first - 1 + offset) % 7
            weekdayLabels.append(symbols.indices.contains(index) ? symbols[index] : "")
        }
        guard let startKey = DateKey(raw: String(format: "%04d-01-01", year)),
              let startDate = startKey.date(in: calendar) else {
            return HeatmapGrid(cells: [], monthLabels: [], weekdayLabels: weekdayLabels, columnCount: 0)
        }
        let endKey = through.year == year ? through : (DateKey(raw: String(format: "%04d-12-31", year)) ?? through)
        guard let endDate = endKey.date(in: calendar) else {
            return HeatmapGrid(cells: [], monthLabels: [], weekdayLabels: weekdayLabels, columnCount: 0)
        }
        let startWeekday = calendar.component(.weekday, from: startDate)
        let leading = (startWeekday - first + 7) % 7
        var cells: [HeatmapCell] = []
        var labels: [HeatmapMonthLabel] = []
        var seenMonths: Set<Int> = []
        var cursor = startDate
        var index = 0
        let limit = calendar.date(byAdding: .day, value: 1, to: endDate) ?? endDate
        while cursor < limit && index < 400 {
            let key = DateKey(date: cursor, calendar: calendar)
            let column = (leading + index) / 7
            let row = (leading + index) % 7
            if let month = key.month, !seenMonths.contains(month) {
                seenMonths.insert(month)
                let title = calendar.shortMonthSymbols.indices.contains(month - 1) ? calendar.shortMonthSymbols[month - 1] : "\(month)"
                labels.append(HeatmapMonthLabel(column: column, title: title))
            }
            if key > through {
                cells.append(HeatmapCell(date: key, count: nil, intensity: .future, column: column, row: row))
            } else if let day = known[key] {
                cells.append(HeatmapCell(date: key, count: day.count, intensity: intensity(day), column: column, row: row))
            } else {
                cells.append(HeatmapCell(date: key, count: nil, intensity: .missing, column: column, row: row))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            index += 1
        }
        let columns = cells.map(\.column).max().map { $0 + 1 } ?? 0
        return HeatmapGrid(cells: cells, monthLabels: labels, weekdayLabels: weekdayLabels, columnCount: columns)
    }

    public static func repositorySample(_ activities: [ActivityEvent]) -> [RepositorySample] {
        var totals: [String: RepositorySample] = [:]
        for event in activities where event.kind == .commits && !event.repositoryName.isEmpty && !event.isRestricted {
            let current = totals[event.repositoryName] ?? RepositorySample(name: event.repositoryName, isPrivate: event.isPrivate, commitCount: 0)
            totals[event.repositoryName] = RepositorySample(
                name: current.name,
                isPrivate: current.isPrivate || event.isPrivate,
                commitCount: current.commitCount + event.commitCount
            )
        }
        return totals.values.sorted { $0.commitCount > $1.commitCount }
    }

    public static let splitExplanation = "GitHub’s daily square is one combined count. DevMomentum does not divide it into public and private, because the calendar payload does not provide that split. The lists below are the latest repository sample, not a second heatmap."

    private static func intensity(_ day: ContributionDay) -> HeatmapIntensity {
        switch day.level {
        case .none: return day.count > 0 ? .level(1) : .none
        case .firstQuartile: return .level(1)
        case .secondQuartile: return .level(2)
        case .thirdQuartile: return .level(3)
        case .fourthQuartile: return .level(4)
        }
    }
}

public enum ContributionCache {
    /// Replaces cached days only for years present in the incoming snapshot.
    /// A missing previous year leaves the days already stored for that year.
    public static func merging(existing: [ContributionDay], snapshotYearDays: [ContributionDay], previousYearDays: [ContributionDay]?) -> [ContributionDay] {
        let incoming = snapshotYearDays + (previousYearDays ?? [])
        let years = Set(incoming.compactMap(\.date.year))
        var byDate = Dictionary(uniqueKeysWithValues: existing.map { ($0.date, $0) })
        for key in byDate.keys where key.year.map(years.contains) == true {
            byDate[key] = nil
        }
        for day in incoming {
            byDate[day.date] = day
        }
        return byDate.values.sorted { $0.date < $1.date }
    }
}
