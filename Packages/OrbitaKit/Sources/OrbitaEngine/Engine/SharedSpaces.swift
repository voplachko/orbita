import Foundation

// Shared Spaces (F05, Docs/05_MOCK_ENGINE.md §4.6).
// MVP is a local simulation: members are demo contacts, nothing leaves the device.

public struct GroupMember: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    /// The current user. Their total is the linked Space's balance.
    public var isMe: Bool
    /// Display and tie-break order.
    public var order: Int

    public init(id: UUID = UUID(), name: String, isMe: Bool = false, order: Int) {
        self.id = id
        self.name = name
        self.isMe = isMe
        self.order = order
    }

    /// "АЛ" → first two letters, uppercased.
    public var initials: String {
        String(name.prefix(2)).uppercased()
    }
}

public enum ExpenseSplit: Hashable, Codable, Sendable {
    /// Equally between all members.
    case equal
    /// Fractions per member; must sum to 1.
    case shares([UUID: Decimal])
    /// Exact amounts per member; must sum to the expense.
    case exact([UUID: Money])
}

public struct GroupExpense: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var title: String
    public var payerID: UUID
    public var amount: Money
    public var split: ExpenseSplit
    public var day: CalendarDay
    /// Included in a settle-up already — no longer affects debts.
    public var isSettled: Bool

    public init(id: UUID = UUID(), title: String, payerID: UUID, amount: Money, split: ExpenseSplit = .equal, day: CalendarDay, isSettled: Bool = false) {
        self.id = id
        self.title = title
        self.payerID = payerID
        self.amount = amount
        self.split = split
        self.day = day
        self.isSettled = isSettled
    }
}

/// Money put toward the group's goal. Never affects debts (F05 AC5).
public struct GroupContribution: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var memberID: UUID
    public var amount: Money
    public var day: CalendarDay

    public init(id: UUID = UUID(), memberID: UUID, amount: Money, day: CalendarDay) {
        self.id = id
        self.memberID = memberID
        self.amount = amount
        self.day = day
    }
}

public struct SettlementTransfer: Hashable, Codable, Sendable {
    public var fromID: UUID
    public var toID: UUID
    public var amount: Money

    public init(fromID: UUID, toID: UUID, amount: Money) {
        self.fromID = fromID
        self.toID = toID
        self.amount = amount
    }
}

/// "Отметить как рассчитались" — a record in the feed.
public struct GroupSettleUp: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var day: CalendarDay
    public var transfers: [SettlementTransfer]
}

public struct SharedGroup: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    /// The personal Space that represents this group.
    public var spaceID: UUID
    public var currency: CurrencyCode
    public var target: Money?
    public var members: [GroupMember]
    /// Contributions of other members; the current user's total is the Space balance.
    public var contributions: [GroupContribution]
    public var expenses: [GroupExpense]
    public var settleUps: [GroupSettleUp]

    public init(
        id: UUID = UUID(),
        spaceID: UUID,
        currency: CurrencyCode,
        target: Money? = nil,
        members: [GroupMember],
        contributions: [GroupContribution] = [],
        expenses: [GroupExpense] = [],
        settleUps: [GroupSettleUp] = []
    ) {
        self.id = id
        self.spaceID = spaceID
        self.currency = currency
        self.target = target
        self.members = members
        self.contributions = contributions
        self.expenses = expenses
        self.settleUps = settleUps
    }

    public var orderedMembers: [GroupMember] {
        members.sorted { ($0.order, $0.id.uuidString) < ($1.order, $1.id.uuidString) }
    }

    public var me: GroupMember? { members.first(where: \.isMe) }

    public func member(_ id: UUID) -> GroupMember? { members.first { $0.id == id } }
}

public enum SharedError: Error, Hashable, Sendable {
    case groupNotFound
    case memberNotFound
    case emptyTitle
    case nonPositiveAmount
    case currencyMismatch
    /// Shares don't add up to 100%: the remaining fraction (may be negative).
    case sharesUnbalanced(remaining: Decimal)
    /// Exact amounts don't add up to the expense: the remaining amount (may be negative).
    case exactUnbalanced(remaining: Money)
    case insufficientFunds(available: Money)
    case nothingToSettle
}

/// Calculations for a shared group: totals, shares, who owes whom.
public enum SharedLedger {
    /// Each member's contribution total. The current user's is the Space balance.
    public static func contributions(of group: SharedGroup, in snapshot: FinancialSnapshot) -> [UUID: Money] {
        var totals: [UUID: Money] = [:]
        for member in group.members {
            totals[member.id] = .zero(group.currency)
        }
        for contribution in group.contributions where !(group.member(contribution.memberID)?.isMe ?? false) {
            totals[contribution.memberID, default: .zero(group.currency)] += contribution.amount
        }
        if let me = group.me, let space = snapshot.space(group.spaceID) {
            totals[me.id] = snapshot.rates.convert(space.balance, to: group.currency)
        }
        return totals
    }

    public static func collected(_ group: SharedGroup, in snapshot: FinancialSnapshot) -> Money {
        contributions(of: group, in: snapshot).values.sum(in: group.currency)
    }

    /// Each member's share of one expense. Rounding leftovers go to the payer.
    public static func shares(of expense: GroupExpense, members: [GroupMember]) throws -> [UUID: Money] {
        let currency = expense.amount.currency
        var result: [UUID: Money] = [:]
        switch expense.split {
        case .equal:
            guard !members.isEmpty else { throw SharedError.memberNotFound }
            let base = (expense.amount / Decimal(members.count)).floored(toMultipleOf: minorUnit(currency))
            for member in members { result[member.id] = base }
        case .shares(let fractions):
            let total = fractions.values.reduce(Decimal(0), +)
            guard total == 1 else { throw SharedError.sharesUnbalanced(remaining: 1 - total) }
            for (id, fraction) in fractions {
                result[id] = (expense.amount * fraction).floored(toMultipleOf: minorUnit(currency))
            }
        case .exact(let amounts):
            guard amounts.values.allSatisfy({ $0.currency == currency }) else { throw SharedError.currencyMismatch }
            let total = amounts.values.sum(in: currency)
            guard total == expense.amount else { throw SharedError.exactUnbalanced(remaining: expense.amount - total) }
            result = amounts
        }
        let assigned = result.values.sum(in: currency)
        let leftover = expense.amount - assigned
        if !leftover.isZero {
            result[expense.payerID, default: .zero(currency)] += leftover
        }
        return result
    }

    /// paid − share over unsettled expenses. Positive: others owe this member.
    public static func positions(_ group: SharedGroup) -> [UUID: Money] {
        var positions: [UUID: Money] = [:]
        for member in group.members { positions[member.id] = .zero(group.currency) }
        for expense in group.expenses where !expense.isSettled {
            guard let split = try? Self.shares(of: expense, members: group.members) else { continue }
            positions[expense.payerID, default: .zero(group.currency)] += expense.amount
            for (id, share) in split {
                positions[id, default: .zero(group.currency)] -= share
            }
        }
        return positions
    }

    /// Minimum transfers: the largest debtor pays the largest creditor, repeat.
    /// Ties break by member order, so the result is deterministic.
    public static func settlement(_ group: SharedGroup) -> [SettlementTransfer] {
        let order = Dictionary(uniqueKeysWithValues: group.members.map { ($0.id, $0.order) })
        var balances = positions(group).filter { !$0.value.isZero }
        var transfers: [SettlementTransfer] = []

        func pick(_ predicate: (Money) -> Bool) -> (UUID, Money)? {
            balances
                .filter { predicate($0.value) }
                .max { lhs, rhs in
                    let l = abs(lhs.value.amount), r = abs(rhs.value.amount)
                    if l != r { return l < r }
                    return (order[lhs.key] ?? 0) > (order[rhs.key] ?? 0)
                }
                .map { ($0.key, $0.value) }
        }

        while let debtor = pick({ $0.isNegative }), let creditor = pick({ $0.isPositive }) {
            let amount = Money.min(-debtor.1, creditor.1)
            transfers.append(SettlementTransfer(fromID: debtor.0, toID: creditor.0, amount: amount))
            balances[debtor.0] = debtor.1 + amount
            balances[creditor.0] = creditor.1 - amount
            balances = balances.filter { !$0.value.isZero }
        }
        return transfers
    }

    static func minorUnit(_ currency: CurrencyCode) -> Decimal {
        currency.minorUnitDigits == 0 ? 1 : Decimal(sign: .plus, exponent: -currency.minorUnitDigits, significand: 1)
    }
}

/// Mutations of shared groups.
public enum SharedOperations {
    public static func group(_ id: UUID, in snapshot: FinancialSnapshot) -> SharedGroup? {
        snapshot.sharedGroups.first { $0.id == id }
    }

    public static func group(forSpace spaceID: UUID, in snapshot: FinancialSnapshot) -> SharedGroup? {
        snapshot.sharedGroups.first { $0.spaceID == spaceID }
    }

    /// Adds a contribution. For the current user the money really moves from
    /// `sourceSpaceID` (default: system free) into the group's Space.
    public static func addContribution(
        groupID: UUID,
        memberID: UUID,
        amount: Money,
        from sourceSpaceID: UUID? = nil,
        id: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        guard let index = snapshot.sharedGroups.firstIndex(where: { $0.id == groupID }) else { throw SharedError.groupNotFound }
        let group = snapshot.sharedGroups[index]
        guard let member = group.member(memberID) else { throw SharedError.memberNotFound }
        guard amount.currency == group.currency else { throw SharedError.currencyMismatch }
        guard amount.isPositive else { throw SharedError.nonPositiveAmount }

        var next = snapshot
        if member.isMe {
            let source = sourceSpaceID ?? snapshot.systemFreeSpace.id
            guard let sourceSpace = snapshot.space(source) else { throw SharedError.groupNotFound }
            // Move the equivalent from the source Space; the quote validates funds.
            let needed = snapshot.rates.convert(amount, to: sourceSpace.currency)
            do {
                next = try SpaceOperations.transfer(amount: needed, from: source, to: group.spaceID, in: next)
            } catch SpaceError.insufficientFunds(let available) {
                throw SharedError.insufficientFunds(available: available)
            }
        }
        next.sharedGroups[index].contributions.append(
            GroupContribution(id: id, memberID: memberID, amount: amount, day: snapshot.today)
        )
        return next
    }

    public static func addExpense(
        groupID: UUID,
        title: String,
        payerID: UUID,
        amount: Money,
        split: ExpenseSplit,
        id: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        guard let index = snapshot.sharedGroups.firstIndex(where: { $0.id == groupID }) else { throw SharedError.groupNotFound }
        let group = snapshot.sharedGroups[index]
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw SharedError.emptyTitle }
        guard group.member(payerID) != nil else { throw SharedError.memberNotFound }
        guard amount.currency == group.currency else { throw SharedError.currencyMismatch }
        guard amount.isPositive else { throw SharedError.nonPositiveAmount }

        let expense = GroupExpense(id: id, title: trimmed, payerID: payerID, amount: amount, split: split, day: snapshot.today)
        _ = try SharedLedger.shares(of: expense, members: group.members) // validates the split

        var next = snapshot
        next.sharedGroups[index].expenses.append(expense)
        return next
    }

    /// Marks all open expenses as settled and records the transfers (F05 AC6).
    public static func settleUp(groupID: UUID, id: UUID = UUID(), in snapshot: FinancialSnapshot) throws -> FinancialSnapshot {
        guard let index = snapshot.sharedGroups.firstIndex(where: { $0.id == groupID }) else { throw SharedError.groupNotFound }
        let transfers = SharedLedger.settlement(snapshot.sharedGroups[index])
        guard !transfers.isEmpty else { throw SharedError.nothingToSettle }

        var next = snapshot
        for expenseIndex in next.sharedGroups[index].expenses.indices {
            next.sharedGroups[index].expenses[expenseIndex].isSettled = true
        }
        next.sharedGroups[index].settleUps.append(GroupSettleUp(id: id, day: snapshot.today, transfers: transfers))
        return next
    }
}
