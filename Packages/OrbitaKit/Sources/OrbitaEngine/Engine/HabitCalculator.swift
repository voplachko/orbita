import Foundation

/// Average daily spending from free money (Docs/05_MOCK_ENGINE.md §4.3).
///
/// Used only for the projection and affordability scenarios, never for Safe to Spend.
public enum HabitCalculator {
    /// Spending from free Spaces over the last `habitWindowDays` days (today excluded),
    /// divided by the window and rounded down to `habitRoundingStep`.
    public static func dailySpend(_ snapshot: FinancialSnapshot) -> Money {
        let home = snapshot.homeCurrency
        let window = snapshot.settings.habitWindowDays
        guard window > 0 else { return .zero(home) }

        let start = snapshot.today.adding(days: -window)
        let freeIDs = Set(snapshot.freeSpaces.map(\.id))

        let total = snapshot.history
            .filter { $0.day >= start && $0.day < snapshot.today }
            .filter { freeIDs.contains($0.spaceID) && $0.amount.isNegative }
            .map { snapshot.toHome(-$0.amount) }
            .sum(in: home)

        return (total / Decimal(window)).floored(toMultipleOf: snapshot.settings.habitRoundingStep)
    }
}
