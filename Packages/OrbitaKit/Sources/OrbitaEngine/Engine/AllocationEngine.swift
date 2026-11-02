import Foundation

/// How one income was split between Spaces.
public struct AllocationLine: Hashable, Sendable {
    public var spaceID: UUID
    /// nil for the remainder that went to free money.
    public var ruleID: UUID?
    /// Taken from the income, in the income's currency.
    public var debited: Money
    /// Added to the Space, in the Space's currency.
    public var credited: Money

    public init(spaceID: UUID, ruleID: UUID?, debited: Money, credited: Money) {
        self.spaceID = spaceID
        self.ruleID = ruleID
        self.debited = debited
        self.credited = credited
    }

    public var isRemainder: Bool { ruleID == nil }
}

/// Distributes an income by allocation rules (Docs/05_MOCK_ENGINE.md §4.4, step 1).
public struct AllocationEngine: Sendable {
    public init() {}

    /// Applies `rules` in ascending `order` and sends the remainder to `remainderSpaceID`.
    ///
    /// - `topUpTo(X)`: transfers `max(0, X − balance)`, but no more than what is left.
    /// - `fixed(X)`: `min(X, left)`.
    /// - `percent(p)`: `min(income × p, left)`.
    ///
    /// Rules pointing to unknown Spaces are skipped. `balances` is updated in place.
    public func allocate(
        income: Money,
        rules: [AllocationRule],
        balances: inout [UUID: Money],
        remainderSpaceID: UUID,
        rates: RateTable
    ) -> [AllocationLine] {
        var remaining = income
        var lines: [AllocationLine] = []

        let ordered = rules.sorted { lhs, rhs in
            (lhs.order, lhs.id.uuidString) < (rhs.order, rhs.id.uuidString)
        }

        for rule in ordered {
            guard remaining.isPositive, let balance = balances[rule.spaceID] else { continue }
            let spaceCurrency = balance.currency

            let wanted: Money
            switch rule.kind {
            case .topUpTo(let target):
                let targetInSpace = rates.convert(target, to: spaceCurrency)
                wanted = Money.max(targetInSpace - balance, .zero(spaceCurrency))
            case .fixed(let amount):
                wanted = rates.convert(amount, to: spaceCurrency)
            case .percent(let share):
                let part = (income * share).roundedToMinorUnits(.bankers)
                wanted = rates.convert(part, to: spaceCurrency)
            }
            guard wanted.isPositive else { continue }

            let cost = rates.convert(wanted, to: income.currency)
            let debited: Money
            let credited: Money
            if cost <= remaining {
                debited = cost
                credited = wanted
            } else {
                debited = remaining
                credited = rates.convert(remaining, to: spaceCurrency)
            }

            remaining -= debited
            balances[rule.spaceID] = balance + credited
            lines.append(AllocationLine(spaceID: rule.spaceID, ruleID: rule.id, debited: debited, credited: credited))
        }

        if remaining.isPositive, let target = balances[remainderSpaceID] {
            let credited = rates.convert(remaining, to: target.currency)
            balances[remainderSpaceID] = target + credited
            lines.append(AllocationLine(spaceID: remainderSpaceID, ruleID: nil, debited: remaining, credited: credited))
        }

        return lines
    }
}

extension FinancialSnapshot {
    /// Where the unallocated part of an income goes: a free Space in the income's
    /// currency if there is one, otherwise the system free Space.
    public func remainderSpaceID(for currency: CurrencyCode) -> UUID {
        if let match = freeSpaces
            .sorted(by: { ($0.isSystem ? 0 : 1, $0.sortOrder) < ($1.isSystem ? 0 : 1, $1.sortOrder) })
            .first(where: { $0.currency == currency }) {
            return match.id
        }
        return systemFreeSpace.id
    }
}
