import Foundation

// Value types the engine computes on. The app's SwiftData models map into these;
// the engine knows nothing about persistence. See Docs/05_MOCK_ENGINE.md §2.

public enum SpaceKind: String, Hashable, Codable, Sendable, CaseIterable {
    /// Free money — the only kind that counts toward Safe to Spend.
    case free
    /// Reserve for recurring payments.
    case obligations
    /// Cushion, no date.
    case savings
    /// Goal with an amount and an optional date.
    case goal
    /// Trip, usually in a foreign currency.
    case travel
}

public struct Space: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    /// SF Symbol name.
    public var symbol: String
    public var kind: SpaceKind
    public var balance: Money
    public var target: Money?
    public var targetDate: CalendarDay?
    /// The home-currency free Space. Cannot be deleted.
    public var isSystem: Bool
    /// Non-nil for Shared Spaces (F05). `balance` is the current user's own contribution.
    public var sharedGroupID: UUID?
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        name: String,
        symbol: String,
        kind: SpaceKind,
        balance: Money,
        target: Money? = nil,
        targetDate: CalendarDay? = nil,
        isSystem: Bool = false,
        sharedGroupID: UUID? = nil,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.kind = kind
        self.balance = balance
        self.target = target
        self.targetDate = targetDate
        self.isSystem = isSystem
        self.sharedGroupID = sharedGroupID
        self.sortOrder = sortOrder
    }

    public var currency: CurrencyCode { balance.currency }
    public var isShared: Bool { sharedGroupID != nil }

    /// Progress toward `target` in 0...1, or nil without a target.
    public var progress: Decimal? {
        guard let target, target.currency == balance.currency, target.amount > 0 else { return nil }
        let ratio = balance.amount / target.amount
        return Swift.min(Swift.max(ratio, 0), 1)
    }
}

public struct Income: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Money
    public var schedule: Schedule
    /// Unconfirmed incomes are shown dashed and never affect Safe to Spend or the projection.
    public var isConfirmed: Bool

    public init(id: UUID = UUID(), name: String, amount: Money, schedule: Schedule, isConfirmed: Bool = true) {
        self.id = id
        self.name = name
        self.amount = amount
        self.schedule = schedule
        self.isConfirmed = isConfirmed
    }
}

public enum AllocationKind: Hashable, Codable, Sendable {
    /// Top the Space up to this balance (in the Space's currency).
    case topUpTo(Money)
    /// A fixed amount; converted if its currency differs from the income's.
    case fixed(Money)
    /// A share of the income, 0...1.
    case percent(Decimal)
}

public struct AllocationRule: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var spaceID: UUID
    public var kind: AllocationKind
    /// Rules apply in ascending order; the remainder goes to free money.
    public var order: Int

    public init(id: UUID = UUID(), spaceID: UUID, kind: AllocationKind, order: Int) {
        self.id = id
        self.spaceID = spaceID
        self.kind = kind
        self.order = order
    }
}

public enum PaymentCategory: String, Hashable, Codable, Sendable, CaseIterable {
    case rent, utilities, subscription, loan, insurance, education, other
}

public struct ScheduledPayment: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var category: PaymentCategory
    public var amount: Money
    public var schedule: Schedule
    public var sourceSpaceID: UUID

    public init(
        id: UUID = UUID(),
        name: String,
        category: PaymentCategory,
        amount: Money,
        schedule: Schedule,
        sourceSpaceID: UUID
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.amount = amount
        self.schedule = schedule
        self.sourceSpaceID = sourceSpaceID
    }
}

public struct PlannedPurchase: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Money
    public var date: CalendarDay
    public var sourceSpaceID: UUID

    public init(id: UUID = UUID(), name: String, amount: Money, date: CalendarDay, sourceSpaceID: UUID) {
        self.id = id
        self.name = name
        self.amount = amount
        self.date = date
        self.sourceSpaceID = sourceSpaceID
    }
}

public enum SpendCategory: String, Hashable, Codable, Sendable, CaseIterable {
    case groceries, cafes, transport, entertainment, other
}

public struct Transaction: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var day: CalendarDay
    /// Negative for spending.
    public var amount: Money
    public var spaceID: UUID
    public var category: SpendCategory
    public var title: String

    public init(id: UUID = UUID(), day: CalendarDay, amount: Money, spaceID: UUID, category: SpendCategory, title: String) {
        self.id = id
        self.day = day
        self.amount = amount
        self.spaceID = spaceID
        self.category = category
        self.title = title
    }
}

public struct EngineSettings: Hashable, Codable, Sendable {
    /// Below this daily limit a plan is considered impossible (demo: 5 000 ₸).
    public var minimumDailyLimit: Money
    /// Window for the average daily spend ("habit"), days.
    public var habitWindowDays: Int
    /// Projection horizon, days.
    public var projectionHorizonDays: Int
    /// How far ahead unconfirmed incomes are mentioned in the Safe to Spend notes, days.
    public var unconfirmedIncomeNoticeDays: Int
    /// The habit is rounded down to a multiple of this (100 for ₸).
    public var habitRoundingStep: Decimal

    public init(
        minimumDailyLimit: Money,
        habitWindowDays: Int = 30,
        projectionHorizonDays: Int = 90,
        unconfirmedIncomeNoticeDays: Int = 31,
        habitRoundingStep: Decimal = 100
    ) {
        self.minimumDailyLimit = minimumDailyLimit
        self.habitWindowDays = habitWindowDays
        self.projectionHorizonDays = projectionHorizonDays
        self.unconfirmedIncomeNoticeDays = unconfirmedIncomeNoticeDays
        self.habitRoundingStep = habitRoundingStep
    }

    public static let demo = EngineSettings(minimumDailyLimit: .kzt(5_000))
}
