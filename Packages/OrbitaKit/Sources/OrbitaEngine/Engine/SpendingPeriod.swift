import Foundation

public struct IncomeOccurrence: Hashable, Sendable {
    public var income: Income
    public var day: CalendarDay

    public init(income: Income, day: CalendarDay) {
        self.income = income
        self.day = day
    }
}

/// The span Safe to Spend covers: from today up to (not including) the next income.
public struct SpendingPeriod: Hashable, Sendable {
    public var start: CalendarDay
    /// Exclusive. The next income day, or the first day of next month without income.
    public var end: CalendarDay
    /// nil when no confirmed income exists; the period then ends with the month.
    public var nextIncome: IncomeOccurrence?

    public init(start: CalendarDay, end: CalendarDay, nextIncome: IncomeOccurrence?) {
        precondition(start < end, "Period must contain at least one day")
        self.start = start
        self.end = end
        self.nextIncome = nextIncome
    }

    public var days: Int { start.days(to: end) }
    public var range: Range<CalendarDay> { start..<end }
    public var lastDay: CalendarDay { end.adding(days: -1) }
    public var endsAtIncome: Bool { nextIncome != nil }
}

public enum PeriodCalculator {
    /// Earliest confirmed income strictly after `day`. Ties break by name, then id.
    public static func nextConfirmedIncome(after day: CalendarDay, in incomes: [Income]) -> IncomeOccurrence? {
        incomes
            .filter(\.isConfirmed)
            .compactMap { income in
                income.schedule.nextOccurrence(after: day).map { IncomeOccurrence(income: income, day: $0) }
            }
            .min { lhs, rhs in
                (lhs.day, lhs.income.name, lhs.income.id.uuidString)
                    < (rhs.day, rhs.income.name, rhs.income.id.uuidString)
            }
    }

    /// Docs/05_MOCK_ENGINE.md §4.1. If today is an income day, that income is already
    /// allocated and the period runs to the following one.
    public static func currentPeriod(for snapshot: FinancialSnapshot) -> SpendingPeriod {
        let today = snapshot.today
        if let next = nextConfirmedIncome(after: today, in: snapshot.incomes) {
            return SpendingPeriod(start: today, end: next.day, nextIncome: next)
        }
        return SpendingPeriod(start: today, end: today.firstDayOfNextMonth, nextIncome: nil)
    }
}
