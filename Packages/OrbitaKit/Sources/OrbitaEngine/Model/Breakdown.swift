import Foundation

/// One line of an explainable calculation ("чек").
///
/// The engine returns semantic lines, not text. The app maps each `Kind` to a
/// localized string from the String Catalog.
public struct BreakdownLine: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// Sum of free Spaces.
        case freeBalance
        /// Payments due before `periodEnd` that their reserve Space does not cover.
        case uncoveredPayments(until: CalendarDay)
        /// One planned purchase from free money inside the period.
        case plannedPurchase(id: UUID, name: String, day: CalendarDay)
        /// "− Запланированные покупки 0 ₸" when there are none.
        case noPlannedPurchases
        /// Result: Safe to Spend.
        case safeToSpend
        /// Result: amount missing to cover obligations.
        case shortfall
        /// Daily limit for `days` days.
        case dailyLimit(days: Int)
        /// An expected but unconfirmed income that was NOT counted.
        case unconfirmedIncomeNotCounted(id: UUID, name: String, day: CalendarDay)
    }

    public enum Sign: Hashable, Sendable {
        case plus, minus, total, note
    }

    public var kind: Kind
    public var sign: Sign
    /// In home currency, except for notes about foreign incomes (original currency).
    public var amount: Money
    /// True when the amount was converted from another currency ("≈").
    public var isApproximate: Bool

    public var id: Kind { kind }

    public init(kind: Kind, sign: Sign, amount: Money, isApproximate: Bool = false) {
        self.kind = kind
        self.sign = sign
        self.amount = amount
        self.isApproximate = isApproximate
    }
}
