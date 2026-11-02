import Foundation

/// How a purchase fits the plan (Docs/05_MOCK_ENGINE.md §4.5).
public enum AffordVerdict: Hashable, Sendable {
    /// Possible and the daily limit stays at or above the usual spending.
    case comfortable
    /// Possible, but the daily limit drops below the usual spending (still ≥ minimum).
    case tight
    /// Not enough money, or the daily limit would fall below the minimum.
    case notPossible
}

public enum AffordScenarioKind: Hashable, Sendable {
    case now
    case afterNextIncome
    case save(months: Int)
}

/// Why a scenario can't be evaluated or isn't possible.
public enum AffordBlocker: Hashable, Sendable {
    /// Not enough money for the purchase.
    case missing(Money)
    /// The daily limit after the purchase would be below the minimum.
    case belowMinimum
    /// There is no confirmed income to wait for or save from.
    case noIncome
}

public struct AffordScenario: Hashable, Sendable, Identifiable {
    public var kind: AffordScenarioKind
    public var verdict: AffordVerdict
    public var blocker: AffordBlocker?
    /// When the purchase would happen.
    public var purchaseDay: CalendarDay?

    /// Money available for the purchase at `purchaseDay` (A: Safe to Spend; B: free after the income).
    /// For C: free money per income after all rules, before the new set-aside.
    public var available: Money?
    /// What's left after the purchase (A, B) or after the set-aside per income (C).
    public var remainder: Money?
    /// Days the remainder has to last.
    public var days: Int?
    /// floor(remainder / days).
    public var newDailyLimit: Money?

    /// C only: amount put aside from each income.
    public var setAsidePerIncome: Money?
    /// C only: number of incomes to save from.
    public var incomes: Int?
    /// C only: first day free money goes negative if the usual spending continues.
    public var firstNegativeDayAtHabit: CalendarDay?

    public var id: AffordScenarioKind { kind }
    public var isPossible: Bool { verdict != .notPossible }
}

public struct AffordabilityResult: Hashable, Sendable {
    public var title: String
    /// The price as entered.
    public var price: Money
    /// The price in the home currency (equal to `price` when no conversion).
    public var priceInHome: Money
    public var habitDailySpend: Money
    public var minimumDailyLimit: Money
    /// A, B, C — always in this order.
    public var scenarios: [AffordScenario]

    /// The first comfortable scenario, otherwise the first tight one.
    public var recommended: AffordScenarioKind? {
        scenarios.first { $0.verdict == .comfortable }?.kind
            ?? scenarios.first { $0.verdict == .tight }?.kind
    }

    public func scenario(_ kind: AffordScenarioKind) -> AffordScenario? {
        scenarios.first { $0.kind == kind }
    }

    public var isApproximate: Bool { price.currency != priceInHome.currency }
}

/// "Хочу купить X за Y" — deterministic cash-flow scenarios, no magic (F03).
/// Never suggests using savings, obligations or credit.
public struct AffordabilityEngine: Sendable {
    public static let savingTerms = [2, 3, 4, 6]

    private let sts = SafeToSpendCalculator()
    private let projector = ProjectionEngine()

    public init() {}

    public func evaluate(title: String, price: Money, savingMonths: Int, in snapshot: FinancialSnapshot) -> AffordabilityResult {
        let home = snapshot.homeCurrency
        let priceInHome = snapshot.toHome(price)
        let habit = HabitCalculator.dailySpend(snapshot)
        let minimum = snapshot.toHome(snapshot.settings.minimumDailyLimit)
        let safeToSpend = sts.calculate(snapshot)
        let projection = projector.project(snapshot, habitDailySpend: habit)

        let verdict: (Money) -> AffordVerdict = { daily in
            if daily < minimum { return .notPossible }
            return daily >= habit ? .comfortable : .tight
        }

        // A — now
        var now = AffordScenario(kind: .now, verdict: .notPossible, purchaseDay: snapshot.today)
        now.available = safeToSpend.amount
        if safeToSpend.amount >= priceInHome {
            let left = safeToSpend.amount - priceInHome
            let daily = (left / Decimal(safeToSpend.period.days)).floored()
            now.remainder = left
            now.days = safeToSpend.period.days
            now.newDailyLimit = daily
            now.verdict = verdict(daily)
            if now.verdict == .notPossible { now.blocker = .belowMinimum }
        } else {
            now.blocker = .missing(priceInHome - safeToSpend.amount)
        }

        // B — after the next income
        var after = AffordScenario(kind: .afterNextIncome, verdict: .notPossible)
        let cycle = incomeCycle(after: snapshot.today, in: snapshot)
        if let cycle, let point = projection.point(on: cycle.start), let available = point.freeAfterIncome {
            after.purchaseDay = cycle.start
            after.available = available
            if available >= priceInHome {
                let left = available - priceInHome
                let daily = (left / Decimal(cycle.days)).floored()
                after.remainder = left
                after.days = cycle.days
                after.newDailyLimit = daily
                after.verdict = verdict(daily)
                if after.verdict == .notPossible { after.blocker = .belowMinimum }
            } else {
                after.blocker = .missing(priceInHome - available)
            }
        } else {
            after.blocker = .noIncome
        }

        // C — save over N incomes
        var save = AffordScenario(kind: .save(months: savingMonths), verdict: .notPossible)
        let months = max(savingMonths, 1)
        let setAside = (priceInHome / Decimal(months)).ceiled(toMultipleOf: GoalPlanner.planningStep(home))
        save.setAsidePerIncome = setAside
        save.incomes = months
        if let cycle,
           let freePerIncome = freeFromNextIncome(projection, in: snapshot),
           let purchaseDay = nthIncome(months, after: snapshot.today, in: snapshot) {
            let outflows = freeOutflows(in: cycle.start..<cycle.end, snapshot: snapshot)
            let left = freePerIncome - setAside - outflows
            save.purchaseDay = purchaseDay
            save.available = freePerIncome
            save.remainder = left
            save.days = cycle.days
            if left.isNegative {
                save.blocker = .missing(-left)
            } else {
                let daily = (left / Decimal(cycle.days)).floored()
                save.newDailyLimit = daily
                save.verdict = verdict(daily)
                if save.verdict == .notPossible { save.blocker = .belowMinimum }
            }
            save.firstNegativeDayAtHabit = firstNegativeDayWithGoal(
                title: title, price: priceInHome, setAside: setAside, purchaseDay: purchaseDay, habit: habit, in: snapshot
            )
        } else {
            save.blocker = .noIncome
        }

        return AffordabilityResult(
            title: title,
            price: price,
            priceInHome: priceInHome,
            habitDailySpend: habit,
            minimumDailyLimit: minimum,
            scenarios: [now, after, save]
        )
    }

    /// The goal Space and rule that scenario C would create. Used by the app to prefill.
    public func goalDraft(for result: AffordabilityResult, months: Int) -> SpaceDraft? {
        guard let scenario = result.scenario(.save(months: months)),
              scenario.isPossible,
              let setAside = scenario.setAsidePerIncome
        else { return nil }
        let name = result.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return SpaceDraft(
            name: name.isEmpty ? "Покупка" : String(name.prefix(SpaceOperations.maxNameLength)),
            symbol: "cart",
            kind: .goal,
            currency: result.priceInHome.currency,
            target: result.priceInHome,
            targetDate: scenario.purchaseDay,
            rule: .fixed(setAside)
        )
    }

    // MARK: Helpers

    struct IncomeCycle {
        var start: CalendarDay
        var end: CalendarDay
        var days: Int { start.days(to: end) }
    }

    /// From the next confirmed income to the one after it.
    func incomeCycle(after day: CalendarDay, in snapshot: FinancialSnapshot) -> IncomeCycle? {
        guard let first = PeriodCalculator.nextConfirmedIncome(after: day, in: snapshot.incomes),
              let second = PeriodCalculator.nextConfirmedIncome(after: first.day, in: snapshot.incomes)
        else { return nil }
        return IncomeCycle(start: first.day, end: second.day)
    }

    /// The part of the next income that lands in free money after all rules, in the home currency.
    func freeFromNextIncome(_ projection: ProjectionResult, in snapshot: FinancialSnapshot) -> Money? {
        guard let event = projection.nextIncomeEvent, case let .income(_, lines) = event.kind else { return nil }
        let freeIDs = Set(snapshot.freeSpaces.map(\.id))
        return lines
            .filter { freeIDs.contains($0.spaceID) }
            .map { snapshot.toHome($0.credited) }
            .sum(in: snapshot.homeCurrency)
    }

    /// Payments and planned purchases taken directly from free Spaces within a range.
    func freeOutflows(in range: Range<CalendarDay>, snapshot: FinancialSnapshot) -> Money {
        let freeIDs = Set(snapshot.freeSpaces.map(\.id))
        let payments = snapshot.payments
            .filter { freeIDs.contains($0.sourceSpaceID) }
            .flatMap { payment in payment.schedule.occurrences(in: range).map { _ in snapshot.toHome(payment.amount) } }
        // One-off purchases are not part of a "typical" cycle and are ignored here.
        return payments.sum(in: snapshot.homeCurrency)
    }

    /// The n-th confirmed income occurrence after `day`.
    func nthIncome(_ n: Int, after day: CalendarDay, in snapshot: FinancialSnapshot) -> CalendarDay? {
        var current = day
        for _ in 0..<n {
            guard let next = PeriodCalculator.nextConfirmedIncome(after: current, in: snapshot.incomes) else { return nil }
            current = next.day
        }
        return current
    }

    /// Projects the plan with the goal and its rule in place.
    func firstNegativeDayWithGoal(
        title: String, price: Money, setAside: Money, purchaseDay: CalendarDay, habit: Money,
        in snapshot: FinancialSnapshot
    ) -> CalendarDay? {
        var draftSnapshot = snapshot
        let goalID = UUID()
        draftSnapshot.spaces.append(Space(
            id: goalID, name: title, symbol: "cart", kind: .goal,
            balance: .zero(snapshot.homeCurrency), target: price, targetDate: purchaseDay,
            sortOrder: (snapshot.spaces.map(\.sortOrder).max() ?? 0) + 1
        ))
        draftSnapshot.rules.append(AllocationRule(
            spaceID: goalID, kind: .fixed(setAside),
            order: (snapshot.rules.map(\.order).max() ?? 0) + 1
        ))
        return projector.project(draftSnapshot, habitDailySpend: habit).firstNegativeDay
    }
}

// MARK: - Planned purchases

public enum PurchaseError: Error, Hashable, Sendable {
    case emptyName
    case nonPositiveAmount
    case dateInPast
    case dateBeyondHorizon
    case purchaseNotFound
}

/// Adding, moving and removing planned purchases (F03 "Запланировать", F04 drag).
public enum PurchaseOperations {
    public static func add(
        name: String,
        amount: Money,
        on day: CalendarDay,
        from sourceID: UUID? = nil,
        id: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PurchaseError.emptyName }
        guard amount.isPositive else { throw PurchaseError.nonPositiveAmount }
        try validate(day, in: snapshot)

        var next = snapshot
        next.purchases.append(PlannedPurchase(
            id: id,
            name: trimmed,
            amount: amount,
            date: day,
            sourceSpaceID: sourceID ?? snapshot.systemFreeSpace.id
        ))
        return next
    }

    public static func move(_ id: UUID, to day: CalendarDay, in snapshot: FinancialSnapshot) throws -> FinancialSnapshot {
        guard let index = snapshot.purchases.firstIndex(where: { $0.id == id }) else { throw PurchaseError.purchaseNotFound }
        try validate(day, in: snapshot)
        var next = snapshot
        next.purchases[index].date = day
        return next
    }

    public static func remove(_ id: UUID, in snapshot: FinancialSnapshot) throws -> FinancialSnapshot {
        guard snapshot.purchases.contains(where: { $0.id == id }) else { throw PurchaseError.purchaseNotFound }
        var next = snapshot
        next.purchases.removeAll { $0.id == id }
        return next
    }

    /// today…today + horizon − 1
    static func validate(_ day: CalendarDay, in snapshot: FinancialSnapshot) throws {
        guard day >= snapshot.today else { throw PurchaseError.dateInPast }
        let last = snapshot.today.adding(days: snapshot.settings.projectionHorizonDays - 1)
        guard day <= last else { throw PurchaseError.dateBeyondHorizon }
    }
}
