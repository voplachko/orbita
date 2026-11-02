import Foundation

/// Why a Space operation was rejected. The app maps each case to a message.
public enum SpaceError: Error, Hashable, Sendable {
    case spaceNotFound
    case emptyName
    case nameTooLong(max: Int)
    case duplicateName
    /// The system free Space can't be deleted and its kind can't change.
    case cannotModifySystemSpace
    /// Only obligations, savings, goal and travel Spaces can be created.
    case invalidKind
    /// Deleting a Space with money requires choosing where the money goes.
    case destinationRequired
    case invalidDestination
    case sameSpace
    case nonPositiveAmount
    case insufficientFunds(available: Money)
    case unsupportedCurrency
    /// Target must be positive and in the Space's currency.
    case invalidTarget
    /// Percent must be in (0, 1]; amounts must be positive.
    case invalidRule
}

/// What a transfer will do, shown before confirming (F01 AC5).
public struct TransferQuote: Hashable, Sendable {
    /// Taken from the source, in its currency.
    public var debit: Money
    /// Added to the destination, in its currency.
    public var credit: Money
    /// 1 unit of the source currency = `rate` units of the destination currency; nil without conversion.
    public var rate: Decimal?

    public var isConversion: Bool { rate != nil }
}

/// Input for creating a Space (F01, CreateSpaceFlow).
public struct SpaceDraft: Hashable, Sendable {
    public var name: String
    public var symbol: String
    public var kind: SpaceKind
    public var currency: CurrencyCode
    public var target: Money?
    public var targetDate: CalendarDay?
    /// Optional auto top-up from every income.
    public var rule: AllocationKind?

    public init(
        name: String,
        symbol: String,
        kind: SpaceKind,
        currency: CurrencyCode,
        target: Money? = nil,
        targetDate: CalendarDay? = nil,
        rule: AllocationKind? = nil
    ) {
        self.name = name
        self.symbol = symbol
        self.kind = kind
        self.currency = currency
        self.target = target
        self.targetDate = targetDate
        self.rule = rule
    }
}

/// Pure operations on Spaces. Each returns a new snapshot or throws `SpaceError`.
public enum SpaceOperations {
    public static let maxNameLength = 32
    public static let creatableKinds: [SpaceKind] = [.goal, .savings, .obligations, .travel]

    // MARK: Transfer

    /// `amount` is in the source Space's currency.
    public static func quote(amount: Money, from sourceID: UUID, to destinationID: UUID, in snapshot: FinancialSnapshot) throws -> TransferQuote {
        guard sourceID != destinationID else { throw SpaceError.sameSpace }
        guard let source = snapshot.space(sourceID), let destination = snapshot.space(destinationID) else {
            throw SpaceError.spaceNotFound
        }
        guard amount.currency == source.currency else { throw SpaceError.unsupportedCurrency }
        let debit = amount.roundedToMinorUnits(.bankers)
        guard debit.isPositive else { throw SpaceError.nonPositiveAmount }
        guard debit <= source.balance else {
            throw SpaceError.insufficientFunds(available: Money.max(source.balance, .zero(source.currency)))
        }
        guard snapshot.rates.supports(source.currency), snapshot.rates.supports(destination.currency) else {
            throw SpaceError.unsupportedCurrency
        }

        let credit = snapshot.rates.convert(debit, to: destination.currency)
        let rate = source.currency == destination.currency
            ? nil
            : snapshot.rates.displayRate(from: source.currency, to: destination.currency)
        return TransferQuote(debit: debit, credit: credit, rate: rate)
    }

    public static func transfer(amount: Money, from sourceID: UUID, to destinationID: UUID, in snapshot: FinancialSnapshot) throws -> FinancialSnapshot {
        let preview = try quote(amount: amount, from: sourceID, to: destinationID, in: snapshot)
        var next = snapshot
        next.mutateSpace(sourceID) { $0.balance -= preview.debit }
        next.mutateSpace(destinationID) { $0.balance += preview.credit }
        return next
    }

    // MARK: Create / update / delete

    /// Trimmed, non-empty, ≤ 32 characters, unique (case-insensitive) among Spaces.
    public static func validateName(_ name: String, excluding id: UUID? = nil, in snapshot: FinancialSnapshot) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw SpaceError.emptyName }
        guard trimmed.count <= maxNameLength else { throw SpaceError.nameTooLong(max: maxNameLength) }
        let key = trimmed.lowercased()
        let clash = snapshot.spaces.contains {
            $0.id != id && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
        }
        guard !clash else { throw SpaceError.duplicateName }
        return trimmed
    }

    public static func create(
        _ draft: SpaceDraft,
        id: UUID = UUID(),
        ruleID: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        guard creatableKinds.contains(draft.kind) else { throw SpaceError.invalidKind }
        guard snapshot.rates.supports(draft.currency) else { throw SpaceError.unsupportedCurrency }
        let name = try validateName(draft.name, in: snapshot)
        try validateTarget(draft.target, currency: draft.currency)
        if let rule = draft.rule { try validateRule(rule) }

        var next = snapshot
        let order = (snapshot.spaces.map(\.sortOrder).max() ?? 0) + 1
        next.spaces.append(Space(
            id: id,
            name: name,
            symbol: draft.symbol,
            kind: draft.kind,
            balance: .zero(draft.currency),
            target: draft.target,
            targetDate: draft.targetDate,
            sortOrder: order
        ))
        if let rule = draft.rule {
            let ruleOrder = (snapshot.rules.map(\.order).max() ?? 0) + 1
            next.rules.append(AllocationRule(id: ruleID, spaceID: id, kind: rule, order: ruleOrder))
        }
        return next
    }

    /// Changes name, symbol, target and date. Kind and currency never change.
    public static func update(
        _ id: UUID,
        name: String,
        symbol: String,
        target: Money?,
        targetDate: CalendarDay?,
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        guard let space = snapshot.space(id) else { throw SpaceError.spaceNotFound }
        let validName = try validateName(name, excluding: id, in: snapshot)
        try validateTarget(target, currency: space.currency)

        var next = snapshot
        next.mutateSpace(id) {
            $0.name = validName
            $0.symbol = symbol
            $0.target = target
            $0.targetDate = target == nil ? nil : targetDate
        }
        return next
    }

    /// Deletes a Space. Its money, payments and purchases move to `destinationID`
    /// (or the system free Space for payments when the balance was zero).
    /// Its allocation rule is removed.
    public static func delete(_ id: UUID, moveRemainderTo destinationID: UUID?, in snapshot: FinancialSnapshot) throws -> FinancialSnapshot {
        guard let space = snapshot.space(id) else { throw SpaceError.spaceNotFound }
        guard !space.isSystem else { throw SpaceError.cannotModifySystemSpace }

        if let destinationID {
            guard destinationID != id, snapshot.space(destinationID) != nil else { throw SpaceError.invalidDestination }
        } else if !space.balance.isZero {
            throw SpaceError.destinationRequired
        }

        var next = snapshot
        let heir = destinationID ?? snapshot.systemFreeSpace.id
        if !space.balance.isZero {
            let heirCurrency = snapshot.space(heir)!.currency
            let moved = snapshot.rates.convert(space.balance, to: heirCurrency)
            next.mutateSpace(heir) { $0.balance += moved }
        }
        next.spaces.removeAll { $0.id == id }
        next.rules.removeAll { $0.spaceID == id }
        next.sharedGroups.removeAll { $0.spaceID == id }
        for index in next.payments.indices where next.payments[index].sourceSpaceID == id {
            next.payments[index].sourceSpaceID = heir
        }
        for index in next.purchases.indices where next.purchases[index].sourceSpaceID == id {
            next.purchases[index].sourceSpaceID = heir
        }
        return next
    }

    // MARK: Validation helpers

    static func validateTarget(_ target: Money?, currency: CurrencyCode) throws {
        guard let target else { return }
        guard target.currency == currency, target.isPositive else { throw SpaceError.invalidTarget }
    }

    static func validateRule(_ kind: AllocationKind) throws {
        switch kind {
        case .topUpTo(let amount), .fixed(let amount):
            guard amount.isPositive else { throw SpaceError.invalidRule }
        case .percent(let share):
            guard share > 0, share <= 1 else { throw SpaceError.invalidRule }
        }
    }
}

// MARK: - Allocation rules

/// Editing income allocation rules (IncomeRulesView). One rule per Space.
public enum AllocationRuleOperations {
    /// Sets, replaces or (with nil) removes the rule of a Space. A new rule goes last.
    public static func setRule(
        _ kind: AllocationKind?,
        for spaceID: UUID,
        ruleID: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        guard let space = snapshot.space(spaceID) else { throw SpaceError.spaceNotFound }
        guard space.kind != .free else { throw SpaceError.invalidRule }

        var next = snapshot
        guard let kind else {
            next.rules.removeAll { $0.spaceID == spaceID }
            return next
        }
        try SpaceOperations.validateRule(kind)

        if let index = next.rules.firstIndex(where: { $0.spaceID == spaceID }) {
            next.rules[index].kind = kind
        } else {
            let order = (snapshot.rules.map(\.order).max() ?? 0) + 1
            next.rules.append(AllocationRule(id: ruleID, spaceID: spaceID, kind: kind, order: order))
        }
        return next
    }

    /// Applies a new order: rules listed in `ruleIDs` get orders 1…n in that sequence;
    /// rules not listed keep their relative order after them.
    public static func reorder(_ ruleIDs: [UUID], in snapshot: FinancialSnapshot) -> FinancialSnapshot {
        var next = snapshot
        let listed = ruleIDs.compactMap { id in snapshot.rules.first { $0.id == id } }
        let rest = snapshot.rules
            .filter { !ruleIDs.contains($0.id) }
            .sorted { ($0.order, $0.id.uuidString) < ($1.order, $1.id.uuidString) }
        next.rules = (listed + rest).enumerated().map { index, rule in
            var rule = rule
            rule.order = index + 1
            return rule
        }
        return next
    }

    public static func orderedRules(in snapshot: FinancialSnapshot) -> [AllocationRule] {
        snapshot.rules.sorted { ($0.order, $0.id.uuidString) < ($1.order, $1.id.uuidString) }
    }
}

// MARK: - Goal planning

public struct GoalPlan: Hashable, Sendable {
    public var target: Money
    public var remaining: Money
    public var progress: Decimal
    public var isReached: Bool
    /// Confirmed income occurrences after today up to and including the target date.
    public var incomesUntilTarget: Int
    /// remaining ÷ incomes, rounded up (1 000 for ₸, 10 otherwise). nil without a date, incomes or remainder.
    public var suggestedPerIncome: Money?
}

public enum GoalPlanner {
    /// nil for Spaces without a target.
    public static func plan(for space: Space, in snapshot: FinancialSnapshot) -> GoalPlan? {
        guard let target = space.target, target.currency == space.currency, target.isPositive else { return nil }

        let remaining = Money.max(target - space.balance, .zero(space.currency))
        let isReached = remaining.isZero
        let incomes = space.targetDate.map { incomeCount(after: snapshot.today, through: $0, in: snapshot) } ?? 0

        var perIncome: Money?
        if !isReached, incomes > 0 {
            perIncome = (remaining / Decimal(incomes)).ceiled(toMultipleOf: planningStep(space.currency))
        }

        return GoalPlan(
            target: target,
            remaining: remaining,
            progress: space.progress ?? 0,
            isReached: isReached,
            incomesUntilTarget: incomes,
            suggestedPerIncome: perIncome
        )
    }

    /// Number of confirmed income occurrences in (start, end].
    public static func incomeCount(after start: CalendarDay, through end: CalendarDay, in snapshot: FinancialSnapshot) -> Int {
        guard end > start else { return 0 }
        let range = start.adding(days: 1)..<end.adding(days: 1)
        return snapshot.confirmedIncomes.reduce(0) { $0 + $1.schedule.occurrences(in: range).count }
    }

    /// Rounding step for suggested amounts.
    public static func planningStep(_ currency: CurrencyCode) -> Decimal {
        currency == .kzt ? 1_000 : 10
    }
}

// MARK: - Projection helpers

extension ProjectionResult {
    /// The first confirmed income in the forecast with its allocation — the
    /// "preview" in IncomeRulesView (F01 AC6).
    public var nextIncomeEvent: TimelineEvent? {
        events.first { if case .income = $0.kind { true } else { false } }
    }
}

// MARK: - Snapshot helpers

extension FinancialSnapshot {
    mutating func mutateSpace(_ id: UUID, _ change: (inout Space) -> Void) {
        guard let index = spaces.firstIndex(where: { $0.id == id }) else { return }
        change(&spaces[index])
    }
}
