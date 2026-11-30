import Foundation

/// A calendar day in `yyyy-MM-dd` form.
///
/// GitHub contribution days are calendar dates, not instants. Parsing them
/// through `Date` and a local timezone can shift the day, so these values
/// stay strings unless a `Calendar` is explicitly supplied.
public struct DateKey: Hashable, Codable, Sendable, Comparable, Identifiable {
    public let raw: String

    public var id: String { raw }

    public init?(raw: String) {
        guard Self.isValid(raw) else { return nil }
        self.raw = raw
    }

    public init(date: Date, calendar: Calendar) {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        self.raw = String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Accepts a GitHub `Date` scalar without shifting it across timezones.
    public init?(githubDay: String) {
        self.init(raw: githubDay)
    }

    public static func < (lhs: DateKey, rhs: DateKey) -> Bool {
        lhs.raw < rhs.raw
    }

    public func date(in calendar: Calendar) -> Date? {
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        components.minute = 0
        components.second = 0
        return calendar.date(from: components)
    }

    public func addingDays(_ days: Int, calendar: Calendar) -> DateKey? {
        guard let date = date(in: calendar),
              let shifted = calendar.date(byAdding: .day, value: days, to: date) else {
            return nil
        }
        return DateKey(date: shifted, calendar: calendar)
    }

    public func weekday(in calendar: Calendar) -> Int? {
        guard let date = date(in: calendar) else { return nil }
        return calendar.component(.weekday, from: date)
    }

    public var year: Int? { Int(raw.prefix(4)) }

    public var month: Int? {
        let parts = raw.split(separator: "-")
        guard parts.count == 3 else { return nil }
        return Int(parts[1])
    }

    private static func isValid(_ raw: String) -> Bool {
        guard raw.count == 10 else { return false }
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              parts[0].count == 4,
              parts[1].count == 2,
              parts[2].count == 2,
              Int(parts[0]) != nil,
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return false
        }
        return (1...12).contains(month) && (1...31).contains(day)
    }
}
