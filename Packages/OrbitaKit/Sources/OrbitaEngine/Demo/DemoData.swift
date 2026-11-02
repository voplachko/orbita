import Foundation

/// Demo states from Docs/05_MOCK_ENGINE.md §6.
public enum DemoScenario: String, CaseIterable, Sendable, Codable {
    /// Aliya, 27, Almaty — the main demo (§5).
    case `default`
    /// Free 20 000 ₸, obligations reserve only 100 000 ₸ → shortfall 30 000 ₸.
    case overspent
    /// No incomes → Safe to Spend runs to the end of the month.
    case noIncome
    /// Empty user.
    case fresh
    /// Cushion reached its 1 000 000 ₸ target.
    case goalReached
}

/// Stable identifiers so tests, deep links and previews can refer to demo objects.
public enum DemoIDs {
    public static let free = make(1)
    public static let obligations = make(2)
    public static let cushion = make(3)
    public static let istanbul = make(4)
    public static let istanbulGroup = make(5)

    public static let salary = make(10)
    public static let freelance = make(11)

    public static let ruleObligations = make(20)
    public static let ruleCushion = make(21)
    public static let ruleIstanbul = make(22)

    public static let rent = make(30)
    public static let music = make(31)
    public static let utilities = make(32)
    public static let cloud = make(33)
    public static let cinema = make(34)

    public static let birthdayDinner = make(40)

    public static let memberAliya = make(60)
    public static let memberDana = make(61)
    public static let memberArman = make(62)
    public static let memberTimur = make(63)
    public static let expenseDeposit = make(70)
    public static let expenseBosphorus = make(71)

    static func make(_ n: Int) -> UUID {
        let digits = String(n)
        let padded = String(repeating: "0", count: max(0, 12 - digits.count)) + digits
        guard let id = UUID(uuidString: "00000000-0000-4000-8000-\(padded)") else {
            preconditionFailure("Bad demo id \(n)")
        }
        return id
    }
}

/// Deterministic demo data (Docs/05_MOCK_ENGINE.md §5). Same input → same output.
public enum DemoData {
    /// The date all golden values are computed for.
    public static let anchorDay = CalendarDay(2026, 10, 28)

    public static func snapshot(_ scenario: DemoScenario = .default, today: CalendarDay = anchorDay) -> FinancialSnapshot {
        switch scenario {
        case .default:
            return aliya(today: today)
        case .overspent:
            var snapshot = aliya(today: today)
            snapshot.setBalance(.kzt(20_000), for: DemoIDs.free)
            snapshot.setBalance(.kzt(100_000), for: DemoIDs.obligations)
            return snapshot
        case .noIncome:
            var snapshot = aliya(today: today)
            snapshot.incomes = []
            return snapshot
        case .goalReached:
            var snapshot = aliya(today: today)
            snapshot.setBalance(.kzt(1_000_000), for: DemoIDs.cushion)
            return snapshot
        case .fresh:
            return FinancialSnapshot(
                today: today,
                homeCurrency: .kzt,
                spaces: [freeSpace(balance: .kzt(0))],
                rates: .demo,
                settings: .demo
            )
        }
    }

    // MARK: - Aliya

    private static func freeSpace(balance: Money) -> Space {
        Space(
            id: DemoIDs.free,
            name: "Свободные",
            symbol: "sparkles",
            kind: .free,
            balance: balance,
            isSystem: true,
            sortOrder: 0
        )
    }

    private static func aliya(today: CalendarDay) -> FinancialSnapshot {
        let spaces = [
            freeSpace(balance: .kzt(180_000)),
            Space(
                id: DemoIDs.obligations,
                name: "Аренда и обязательства",
                symbol: "house",
                kind: .obligations,
                balance: .kzt(150_000),
                sortOrder: 1
            ),
            Space(
                id: DemoIDs.cushion,
                name: "Подушка",
                symbol: "shield",
                kind: .savings,
                balance: .kzt(120_000),
                target: .kzt(1_000_000),
                sortOrder: 2
            ),
            Space(
                id: DemoIDs.istanbul,
                name: "Стамбул",
                symbol: "airplane",
                kind: .travel,
                balance: .usd(600), // Aliya's own contribution; the group has $1 840 of $3 200
                target: .usd(3_200),
                targetDate: CalendarDay(2027, 2, 5),
                sharedGroupID: DemoIDs.istanbulGroup,
                sortOrder: 3
            ),
        ]

        let incomes = [
            Income(id: DemoIDs.salary, name: "Зарплата", amount: .kzt(650_000), schedule: .monthly(day: 9)),
            Income(
                id: DemoIDs.freelance,
                name: "Фриланс",
                amount: .usd(1_200),
                schedule: .once(CalendarDay(2026, 11, 20)),
                isConfirmed: false
            ),
        ]

        let rules = [
            AllocationRule(id: DemoIDs.ruleObligations, spaceID: DemoIDs.obligations, kind: .topUpTo(.kzt(150_000)), order: 1),
            AllocationRule(id: DemoIDs.ruleCushion, spaceID: DemoIDs.cushion, kind: .fixed(.kzt(60_000)), order: 2),
            AllocationRule(id: DemoIDs.ruleIstanbul, spaceID: DemoIDs.istanbul, kind: .fixed(.usd(100)), order: 3),
        ]

        let payments = [
            ScheduledPayment(id: DemoIDs.rent, name: "Аренда", category: .rent,
                             amount: .kzt(130_000), schedule: .monthly(day: 1), sourceSpaceID: DemoIDs.obligations),
            ScheduledPayment(id: DemoIDs.music, name: "Музыка", category: .subscription,
                             amount: .kzt(2_490), schedule: .monthly(day: 3), sourceSpaceID: DemoIDs.obligations),
            ScheduledPayment(id: DemoIDs.utilities, name: "Коммуналка", category: .utilities,
                             amount: .kzt(15_000), schedule: .monthly(day: 5), sourceSpaceID: DemoIDs.obligations),
            ScheduledPayment(id: DemoIDs.cloud, name: "Облачное хранилище", category: .subscription,
                             amount: .kzt(990), schedule: .monthly(day: 7), sourceSpaceID: DemoIDs.obligations),
            ScheduledPayment(id: DemoIDs.cinema, name: "Онлайн-кинотеатр", category: .subscription,
                             amount: .kzt(1_520), schedule: .monthly(day: 8), sourceSpaceID: DemoIDs.obligations),
        ]

        let purchases = [
            PlannedPurchase(
                id: DemoIDs.birthdayDinner,
                name: "Ужин в честь дня рождения",
                amount: .kzt(20_000),
                date: CalendarDay(2026, 11, 15),
                sourceSpaceID: DemoIDs.free
            ),
        ]

        return FinancialSnapshot(
            today: today,
            homeCurrency: .kzt,
            spaces: spaces,
            incomes: incomes,
            rules: rules,
            payments: payments,
            purchases: purchases,
            history: history(endingBefore: today, freeSpaceID: DemoIDs.free),
            sharedGroups: [istanbulGroup(today: today)],
            rates: .demo,
            settings: .demo
        )
    }

    // MARK: - Shared Space «Стамбул» (05 §5)

    /// 4 members, $1 840 of $3 200; Aliya's $600 is the Space balance.
    /// Two booked expenses: deposit $400 (Aliya), Bosphorus tour $160 (Arman), split equally.
    private static func istanbulGroup(today: CalendarDay) -> SharedGroup {
        let members = [
            GroupMember(id: DemoIDs.memberAliya, name: "Алия", isMe: true, order: 0),
            GroupMember(id: DemoIDs.memberDana, name: "Дана", order: 1),
            GroupMember(id: DemoIDs.memberArman, name: "Арман", order: 2),
            GroupMember(id: DemoIDs.memberTimur, name: "Тимур", order: 3),
        ]
        let contributions = [
            GroupContribution(id: DemoIDs.make(80), memberID: DemoIDs.memberAliya, amount: .usd(600), day: today.adding(days: -20)),
            GroupContribution(id: DemoIDs.make(81), memberID: DemoIDs.memberDana, amount: .usd(520), day: today.adding(days: -18)),
            GroupContribution(id: DemoIDs.make(82), memberID: DemoIDs.memberArman, amount: .usd(400), day: today.adding(days: -12)),
            GroupContribution(id: DemoIDs.make(83), memberID: DemoIDs.memberTimur, amount: .usd(320), day: today.adding(days: -9)),
        ]
        let expenses = [
            GroupExpense(id: DemoIDs.expenseDeposit, title: "Апартаменты (депозит)", payerID: DemoIDs.memberAliya,
                         amount: .usd(400), day: today.adding(days: -8)),
            GroupExpense(id: DemoIDs.expenseBosphorus, title: "Экскурсия на Босфор", payerID: DemoIDs.memberArman,
                         amount: .usd(160), day: today.adding(days: -3)),
        ]
        return SharedGroup(
            id: DemoIDs.istanbulGroup,
            spaceID: DemoIDs.istanbul,
            currency: .usd,
            target: .usd(3_200),
            members: members,
            contributions: contributions,
            expenses: expenses
        )
    }

    // MARK: - History

    /// 30 days of spending from free money, totalling exactly 360 000 ₸ (habit 12 000 ₸/day).
    ///
    /// Days are paired (i, 29 − i) so each pair sums to 24 000 ₸; individual days vary
    /// between 6 000 and 18 000 ₸ from a seeded LCG.
    static func history(endingBefore today: CalendarDay, freeSpaceID: UUID) -> [Transaction] {
        let days = 30
        let pairTotal = 24_000
        var rng = SeededGenerator(seed: UInt64(truncatingIfNeeded: today.daysSinceEpoch))

        var dailyTotals = Array(repeating: 0, count: days)
        for i in 0..<(days / 2) {
            let first = 6_000 + Int(rng.next() % 1_201) * 10 // 6 000…18 000, step 10
            dailyTotals[i] = first
            dailyTotals[days - 1 - i] = pairTotal - first
        }

        var transactions: [Transaction] = []
        var serial = 1_000
        func add(_ day: CalendarDay, _ amount: Int, _ category: SpendCategory) {
            guard amount > 0 else { return }
            transactions.append(Transaction(
                id: DemoIDs.make(serial),
                day: day,
                amount: .kzt(-amount),
                spaceID: freeSpaceID,
                category: category,
                title: title(for: category)
            ))
            serial += 1
        }

        let start = today.adding(days: -days)
        for (index, total) in dailyTotals.enumerated() {
            let day = start.adding(days: index)
            if total >= 12_000 {
                let groceries = total * 5 / 100 * 10
                let cafes = total * 3 / 100 * 10
                let rest = total - groceries - cafes
                let restCategory: [SpendCategory] = [.transport, .entertainment, .other]
                add(day, groceries, .groceries)
                add(day, cafes, .cafes)
                add(day, rest, restCategory[index % restCategory.count])
            } else {
                let groceries = total * 6 / 100 * 10
                let rest = total - groceries
                let restCategory: [SpendCategory] = [.cafes, .transport]
                add(day, groceries, .groceries)
                add(day, rest, restCategory[index % restCategory.count])
            }
        }
        return transactions
    }

    private static func title(for category: SpendCategory) -> String {
        switch category {
        case .groceries: "Продукты"
        case .cafes: "Кофейня"
        case .transport: "Такси"
        case .entertainment: "Кино"
        case .other: "Аптека"
        }
    }
}

// MARK: - Helpers

extension FinancialSnapshot {
    mutating func setBalance(_ balance: Money, for spaceID: UUID) {
        guard let index = spaces.firstIndex(where: { $0.id == spaceID }) else { return }
        spaces[index].balance = balance
    }
}

/// Deterministic 64-bit LCG (Knuth MMIX constants). Not for anything but demo data.
struct SeededGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state >> 33
    }
}
