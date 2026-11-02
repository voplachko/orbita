import Foundation

/// Everything the engine needs for one calculation.
///
/// Balance convention: `spaces[].balance` is the state at the **start of `today`**,
/// with today's incomes already received and allocated. Today's payments and
/// planned purchases are still pending.
public struct FinancialSnapshot: Hashable, Codable, Sendable {
    public var today: CalendarDay
    public var homeCurrency: CurrencyCode
    public var spaces: [Space]
    public var incomes: [Income]
    public var rules: [AllocationRule]
    public var payments: [ScheduledPayment]
    public var purchases: [PlannedPurchase]
    public var history: [Transaction]
    /// Shared Spaces (F05). Each group is linked to one personal Space.
    public var sharedGroups: [SharedGroup]
    public var rates: RateTable
    public var settings: EngineSettings

    public init(
        today: CalendarDay,
        homeCurrency: CurrencyCode,
        spaces: [Space],
        incomes: [Income] = [],
        rules: [AllocationRule] = [],
        payments: [ScheduledPayment] = [],
        purchases: [PlannedPurchase] = [],
        history: [Transaction] = [],
        sharedGroups: [SharedGroup] = [],
        rates: RateTable,
        settings: EngineSettings
    ) {
        self.today = today
        self.homeCurrency = homeCurrency
        self.spaces = spaces
        self.incomes = incomes
        self.rules = rules
        self.payments = payments
        self.purchases = purchases
        self.history = history
        self.sharedGroups = sharedGroups
        self.rates = rates
        self.settings = settings
    }

    public func space(_ id: UUID) -> Space? {
        spaces.first { $0.id == id }
    }

    /// The home-currency system free Space. Every snapshot must have exactly one.
    public var systemFreeSpace: Space {
        guard let space = spaces.first(where: { $0.isSystem && $0.kind == .free }) else {
            preconditionFailure("Snapshot has no system free Space")
        }
        return space
    }

    public var freeSpaces: [Space] {
        spaces.filter { $0.kind == .free }
    }

    public var confirmedIncomes: [Income] {
        incomes.filter(\.isConfirmed)
    }

    public func toHome(_ money: Money) -> Money {
        rates.convert(money, to: homeCurrency)
    }

    /// Sum of all personal Space balances in the home currency.
    public var totalBalanceInHome: Money {
        spaces.map { toHome($0.balance) }.sum(in: homeCurrency)
    }
}
