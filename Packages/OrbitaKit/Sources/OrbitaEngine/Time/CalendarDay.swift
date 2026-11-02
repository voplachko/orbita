import Foundation

/// A calendar date without time of day or time zone.
///
/// The engine never calls `Date()`; all calculations run on `CalendarDay`
/// values provided by a `DayClock`.
public struct CalendarDay: Hashable, Sendable, Strideable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(_ year: Int, _ month: Int, _ day: Int) {
        precondition((1...12).contains(month), "Invalid month \(month)")
        precondition(
            (1...CalendarDay.daysInMonth(year: year, month: month)).contains(day),
            "Invalid day \(year)-\(month)-\(day)"
        )
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses "YYYY-MM-DD".
    public init?(iso: String) {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              (1...12).contains(parts[1]),
              parts[2] >= 1,
              parts[2] <= CalendarDay.daysInMonth(year: parts[0], month: parts[1])
        else { return nil }
        self.init(parts[0], parts[1], parts[2])
    }

    /// The calendar day of `date` in `timeZone` (Gregorian).
    public init(_ date: Date, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(components.year!, components.month!, components.day!)
    }

    public var iso: String {
        let y = String(year)
        let m = month < 10 ? "0\(month)" : "\(month)"
        let d = day < 10 ? "0\(day)" : "\(day)"
        return "\(y)-\(m)-\(d)"
    }

    public var description: String { iso }

    // MARK: Calendar math

    public static func isLeapYear(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }

    public static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12: return 31
        case 4, 6, 9, 11: return 30
        case 2: return isLeapYear(year) ? 29 : 28
        default: preconditionFailure("Invalid month \(month)")
        }
    }

    public var daysInMonth: Int { CalendarDay.daysInMonth(year: year, month: month) }

    public var firstDayOfMonth: CalendarDay { CalendarDay(year, month, 1) }

    public var lastDayOfMonth: CalendarDay { CalendarDay(year, month, daysInMonth) }

    public var firstDayOfNextMonth: CalendarDay { lastDayOfMonth.adding(days: 1) }

    /// Days since 1970-01-01 (proleptic Gregorian). Algorithm by Howard Hinnant.
    public var daysSinceEpoch: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let shiftedMonth = month > 2 ? month - 3 : month + 9
        let doy = (153 * shiftedMonth + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    public init(daysSinceEpoch: Int) {
        let z = daysSinceEpoch + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        self.init(m <= 2 ? y + 1 : y, m, d)
    }

    public func adding(days: Int) -> CalendarDay {
        CalendarDay(daysSinceEpoch: daysSinceEpoch + days)
    }

    /// Number of days from `self` to `other` (positive if `other` is later).
    public func days(to other: CalendarDay) -> Int {
        other.daysSinceEpoch - daysSinceEpoch
    }

    // MARK: Strideable

    public func distance(to other: CalendarDay) -> Int { days(to: other) }

    public func advanced(by n: Int) -> CalendarDay { adding(days: n) }

    public static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

// MARK: - Codable as "YYYY-MM-DD"

extension CalendarDay: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let value = CalendarDay(iso: string) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Expected YYYY-MM-DD, got \(string)"
            )
        }
        self = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }
}
