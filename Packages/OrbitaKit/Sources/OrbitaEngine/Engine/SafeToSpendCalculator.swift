import Foundation

/// A non-free Space and why its money is not in Safe to Spend.
public struct ReservedSpace: Hashable, Sendable {
    public var space: Space
    public var amountInHome: Money
    public var isApproximate: Bool
    /// Payments inside the period this Space fully covers.
    public var paymentsCoveredInPeriod: Int

    public init(space: Space, amountInHome: Money, isApproximate: Bool, paymentsCoveredInPeriod: Int) {
        self.space = space
        self.amountInHome = amountInHome
        self.isApproximate = isApproximate
        self.paymentsCoveredInPeriod = paymentsCoveredInPeriod
    }
}

public struct SafeToSpendResult: Hashable, Sendable {
    public var period: SpendingPeriod
    /// Sum of free Spaces, home currency.
    public var freeBalance: Money
    /// Payments in the period that their reserve does not cover, home currency.
    public var uncoveredPayments: Money
    /// Planned purchases from free money in the period, home currency.
    public var plannedPurchases: Money
    /// max(0, free − uncovered − planned).
    public var amount: Money
    /// floor(amount / period.days) to whole units.
    public var dailyLimit: Money
    /// max(0, −(free − uncovered − planned)).
    public var shortfall: Money
    /// True when some free money was converted from another currency.
    public var isApproximate: Bool
    public var breakdown: [BreakdownLine]
    public var reserved: [ReservedSpace]

    public var isOverspent: Bool { shortfall.isPositive }
}

/// Safe to Spend (Docs/05_MOCK_ENGINE.md §4.2). Pure function of a snapshot.
public struct SafeToSpendCalculator: Sendable {
    public init() {}

    public func calculate(_ snapshot: FinancialSnapshot) -> SafeToSpendResult {
        let home = snapshot.homeCurrency
        let period = PeriodCalculator.currentPeriod(for: snapshot)
        let range = period.range

        // Free balance
        let freeSpaces = snapshot.freeSpaces
        let freeBalance = freeSpaces.map { snapshot.toHome($0.balance) }.sum(in: home)
        let isApproximate = freeSpaces.contains { $0.currency != home }

        // Outflows in the period, grouped by the Space they come from.
        var outflowsBySource: [UUID: [Outflow]] = [:]
        for payment in snapshot.payments {
            for day in payment.schedule.occurrences(in: range) {
                outflowsBySource[payment.sourceSpaceID, default: []]
                    .append(Outflow(day: day, isPayment: true, name: payment.name, id: payment.id, amount: payment.amount))
            }
        }
        for purchase in snapshot.purchases where range.contains(purchase.date) {
            outflowsBySource[purchase.sourceSpaceID, default: []]
                .append(Outflow(day: purchase.date, isPayment: false, name: purchase.name, id: purchase.id, amount: purchase.amount))
        }

        var uncovered = Money.zero(home)
        var planned = Money.zero(home)
        var purchaseLines: [BreakdownLine] = []
        var coveredCount: [UUID: Int] = [:]

        for (sourceID, outflows) in outflowsBySource.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            let sorted = outflows.sorted()

            // Free (or deleted) source: everything comes straight out of free money.
            guard let source = snapshot.space(sourceID), source.kind != .free else {
                for outflow in sorted {
                    let inHome = snapshot.toHome(outflow.amount)
                    if outflow.isPayment {
                        uncovered += inHome
                    } else {
                        planned += inHome
                        purchaseLines.append(BreakdownLine(
                            kind: .plannedPurchase(id: outflow.id, name: outflow.name, day: outflow.day),
                            sign: .minus,
                            amount: inHome,
                            isApproximate: outflow.amount.currency != home
                        ))
                    }
                }
                continue
            }

            // Reserve source: its balance covers outflows in date order.
            var coverage = Money.max(source.balance, .zero(source.currency))
            for outflow in sorted {
                let needed = snapshot.rates.convert(outflow.amount, to: source.currency)
                let covered = Money.min(needed, coverage)
                coverage -= covered
                let rest = needed - covered
                if rest.isPositive {
                    uncovered += snapshot.toHome(rest)
                } else if outflow.isPayment {
                    coveredCount[sourceID, default: 0] += 1
                }
            }
        }

        let raw = freeBalance - uncovered - planned
        let amount = Money.max(raw, .zero(home))
        let shortfall = Money.max(-raw, .zero(home))
        let dailyLimit = (amount / Decimal(period.days)).floored(toMultipleOf: 1)

        // Breakdown ("чек")
        var breakdown: [BreakdownLine] = [
            BreakdownLine(kind: .freeBalance, sign: .plus, amount: freeBalance, isApproximate: isApproximate),
            BreakdownLine(kind: .uncoveredPayments(until: period.end), sign: .minus, amount: uncovered),
        ]
        if purchaseLines.isEmpty {
            breakdown.append(BreakdownLine(kind: .noPlannedPurchases, sign: .minus, amount: .zero(home)))
        } else {
            breakdown += purchaseLines.sorted { lhs, rhs in
                guard case let .plannedPurchase(_, lName, lDay) = lhs.kind,
                      case let .plannedPurchase(_, rName, rDay) = rhs.kind else { return false }
                return (lDay, lName) < (rDay, rName)
            }
        }
        breakdown.append(BreakdownLine(kind: .safeToSpend, sign: .total, amount: amount, isApproximate: isApproximate))
        if shortfall.isPositive {
            breakdown.append(BreakdownLine(kind: .shortfall, sign: .total, amount: shortfall))
        }
        breakdown.append(BreakdownLine(kind: .dailyLimit(days: period.days), sign: .note, amount: dailyLimit))
        breakdown += unconfirmedIncomeNotes(snapshot)

        // Reserved Spaces
        let reserved = snapshot.spaces
            .filter { $0.kind != .free }
            .sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }
            .map { space in
                ReservedSpace(
                    space: space,
                    amountInHome: snapshot.toHome(space.balance),
                    isApproximate: space.currency != home,
                    paymentsCoveredInPeriod: coveredCount[space.id] ?? 0
                )
            }

        return SafeToSpendResult(
            period: period,
            freeBalance: freeBalance,
            uncoveredPayments: uncovered,
            plannedPurchases: planned,
            amount: amount,
            dailyLimit: dailyLimit,
            shortfall: shortfall,
            isApproximate: isApproximate,
            breakdown: breakdown,
            reserved: reserved
        )
    }

    /// Unconfirmed incomes expected soon — shown as "not counted" so the user
    /// understands why they don't raise Safe to Spend.
    private func unconfirmedIncomeNotes(_ snapshot: FinancialSnapshot) -> [BreakdownLine] {
        let horizon = snapshot.today.adding(days: snapshot.settings.unconfirmedIncomeNoticeDays)
        let yesterday = snapshot.today.adding(days: -1)
        return snapshot.incomes
            .filter { !$0.isConfirmed }
            .compactMap { income -> (Income, CalendarDay)? in
                guard let day = income.schedule.nextOccurrence(after: yesterday), day < horizon else { return nil }
                return (income, day)
            }
            .sorted { ($0.1, $0.0.name) < ($1.1, $1.0.name) }
            .map { income, day in
                BreakdownLine(
                    kind: .unconfirmedIncomeNotCounted(id: income.id, name: income.name, day: day),
                    sign: .note,
                    amount: income.amount
                )
            }
    }
}

/// A payment or purchase occurrence, ordered by day, payments before purchases, then name.
private struct Outflow: Comparable {
    var day: CalendarDay
    var isPayment: Bool
    var name: String
    var id: UUID
    var amount: Money

    static func < (lhs: Outflow, rhs: Outflow) -> Bool {
        (lhs.day, lhs.isPayment ? 0 : 1, lhs.name, lhs.id.uuidString)
            < (rhs.day, rhs.isPayment ? 0 : 1, rhs.name, rhs.id.uuidString)
    }

    static func == (lhs: Outflow, rhs: Outflow) -> Bool {
        lhs.day == rhs.day && lhs.isPayment == rhs.isPayment && lhs.id == rhs.id
    }
}
