import Foundation

public struct ProjectionPoint: Hashable, Sendable {
    public var day: CalendarDay
    /// Free money at the end of the day, home currency. May be negative — that is a signal, not an error.
    public var free: Money
    /// Free money right after an income was allocated, before the day's spending. nil on days without income.
    public var freeAfterIncome: Money?
    /// Every Space's balance at the end of the day, in its own currency.
    public var balances: [UUID: Money]

    public init(day: CalendarDay, free: Money, freeAfterIncome: Money?, balances: [UUID: Money]) {
        self.day = day
        self.free = free
        self.freeAfterIncome = freeAfterIncome
        self.balances = balances
    }
}

public struct TimelineEvent: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        case income(Income, allocations: [AllocationLine])
        /// Shown dashed; does not affect the projection.
        case unconfirmedIncome(Income)
        case payment(ScheduledPayment)
        case purchase(PlannedPurchase)
    }

    public var day: CalendarDay
    public var kind: Kind
    /// The part that had to be paid from free money because the source Space ran short
    /// (or the full amount when the source is free). Home currency.
    public var paidFromFree: Money

    public init(day: CalendarDay, kind: Kind, paidFromFree: Money) {
        self.day = day
        self.kind = kind
        self.paidFromFree = paidFromFree
    }

    public var id: String {
        switch kind {
        case .income(let income, _): "income-\(income.id)-\(day)"
        case .unconfirmedIncome(let income): "unconfirmed-\(income.id)-\(day)"
        case .payment(let payment): "payment-\(payment.id)-\(day)"
        case .purchase(let purchase): "purchase-\(purchase.id)-\(day)"
        }
    }
}

public struct ProjectionResult: Hashable, Sendable {
    public var points: [ProjectionPoint]
    public var events: [TimelineEvent]
    public var habitDailySpend: Money
    /// First point with the lowest free money.
    public var lowestPoint: ProjectionPoint
    /// First day free money goes below zero, if any.
    public var firstNegativeDay: CalendarDay?

    public func point(on day: CalendarDay) -> ProjectionPoint? {
        points.first { $0.day == day }
    }

    public func events(on day: CalendarDay) -> [TimelineEvent] {
        events.filter { $0.day == day }
    }
}

/// Day-by-day forecast of free money (Docs/05_MOCK_ENGINE.md §4.4).
///
/// Order inside a day:
/// 1. Confirmed incomes are allocated by rules (skipped for today — already in balances).
/// 2. Scheduled payments are debited from their source; any shortfall comes from free money.
/// 3. Planned purchases, same way.
/// 4. End of day: the habit (average daily spend) is taken from the system free Space.
public struct ProjectionEngine: Sendable {
    private let allocator = AllocationEngine()

    public init() {}

    public func project(_ snapshot: FinancialSnapshot, habitDailySpend override: Money? = nil) -> ProjectionResult {
        let home = snapshot.homeCurrency
        let horizon = max(snapshot.settings.projectionHorizonDays, 1)
        let freeID = snapshot.systemFreeSpace.id
        let freeIDs = snapshot.freeSpaces.map(\.id)
        let habit = override ?? HabitCalculator.dailySpend(snapshot)

        let incomes = snapshot.incomes.sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
        let payments = snapshot.payments.sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
        let purchases = snapshot.purchases.sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }

        var balances: [UUID: Money] = [:]
        for space in snapshot.spaces { balances[space.id] = space.balance }

        func freeTotal() -> Money {
            freeIDs.compactMap { balances[$0] }.map { snapshot.toHome($0) }.sum(in: home)
        }

        func takeFromSystemFree(_ amountInHome: Money) {
            guard let free = balances[freeID] else { return }
            balances[freeID] = free - snapshot.rates.convert(amountInHome, to: free.currency)
        }

        /// Debits `amount` from `sourceID`; returns the part paid from free money (home currency).
        func debit(_ amount: Money, from sourceID: UUID) -> Money {
            let source = snapshot.space(sourceID)

            // Free source: debit it directly, even below zero.
            if let source, source.kind == .free, let balance = balances[sourceID] {
                let inSource = snapshot.rates.convert(amount, to: balance.currency)
                balances[sourceID] = balance - inSource
                return snapshot.toHome(amount)
            }

            // Deleted source: everything from the system free Space.
            guard source != nil, let balance = balances[sourceID] else {
                takeFromSystemFree(snapshot.toHome(amount))
                return snapshot.toHome(amount)
            }

            // Reserve source: cover what it can, the rest from free money.
            let needed = snapshot.rates.convert(amount, to: balance.currency)
            let covered = Money.min(needed, Money.max(balance, .zero(balance.currency)))
            balances[sourceID] = balance - covered
            let rest = needed - covered
            guard rest.isPositive else { return .zero(home) }
            let restInHome = snapshot.toHome(rest)
            takeFromSystemFree(restInHome)
            return restInHome
        }

        var points: [ProjectionPoint] = []
        var events: [TimelineEvent] = []
        points.reserveCapacity(horizon)

        for offset in 0..<horizon {
            let day = snapshot.today.adding(days: offset)
            var freeAfterIncome: Money?

            // 1. Incomes
            for income in incomes where income.schedule.occurs(on: day) {
                guard income.isConfirmed else {
                    events.append(TimelineEvent(day: day, kind: .unconfirmedIncome(income), paidFromFree: .zero(home)))
                    continue
                }
                guard offset > 0 else { continue } // today's income is already in balances
                let lines = allocator.allocate(
                    income: income.amount,
                    rules: snapshot.rules,
                    balances: &balances,
                    remainderSpaceID: snapshot.remainderSpaceID(for: income.amount.currency),
                    rates: snapshot.rates
                )
                events.append(TimelineEvent(day: day, kind: .income(income, allocations: lines), paidFromFree: .zero(home)))
                freeAfterIncome = freeTotal()
            }

            // 2. Payments
            for payment in payments where payment.schedule.occurs(on: day) {
                let fromFree = debit(payment.amount, from: payment.sourceSpaceID)
                events.append(TimelineEvent(day: day, kind: .payment(payment), paidFromFree: fromFree))
            }

            // 3. Planned purchases
            for purchase in purchases where purchase.date == day {
                let fromFree = debit(purchase.amount, from: purchase.sourceSpaceID)
                events.append(TimelineEvent(day: day, kind: .purchase(purchase), paidFromFree: fromFree))
            }

            // 4. Habit
            takeFromSystemFree(habit)

            points.append(ProjectionPoint(day: day, free: freeTotal(), freeAfterIncome: freeAfterIncome, balances: balances))
        }

        var lowest = points[0]
        for point in points.dropFirst() where point.free < lowest.free {
            lowest = point
        }
        let firstNegative = points.first { $0.free.isNegative }?.day

        return ProjectionResult(
            points: points,
            events: events,
            habitDailySpend: habit,
            lowestPoint: lowest,
            firstNegativeDay: firstNegative
        )
    }
}
