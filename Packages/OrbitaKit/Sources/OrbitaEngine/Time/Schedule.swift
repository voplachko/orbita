import Foundation

/// When a recurring income or payment happens.
public enum Schedule: Hashable, Codable, Sendable {
    /// Every month on `day`. Days 29–31 fall on the last day of shorter months.
    case monthly(day: Int)
    /// Every `n` days starting from `anchor` (inclusive).
    case everyNDays(Int, anchor: CalendarDay)
    /// A single date.
    case once(CalendarDay)

    public func occurs(on date: CalendarDay) -> Bool {
        switch self {
        case .monthly(let day):
            precondition((1...31).contains(day), "Invalid monthly day \(day)")
            return date.day == Swift.min(day, date.daysInMonth)
        case .everyNDays(let n, let anchor):
            precondition(n > 0, "Interval must be positive")
            guard date >= anchor else { return false }
            return anchor.days(to: date) % n == 0
        case .once(let day):
            return date == day
        }
    }

    /// All occurrences in the half-open range, ascending.
    public func occurrences(in range: Range<CalendarDay>) -> [CalendarDay] {
        range.filter { occurs(on: $0) }
    }

    /// First occurrence strictly after `date`, searching up to `limit` days ahead.
    public func nextOccurrence(after date: CalendarDay, limit: Int = 400) -> CalendarDay? {
        var candidate = date.adding(days: 1)
        for _ in 0..<limit {
            if occurs(on: candidate) { return candidate }
            candidate = candidate.adding(days: 1)
        }
        return nil
    }
}
