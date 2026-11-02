import Foundation

// Borderless Planner (F06, Docs/05_MOCK_ENGINE.md §4.7).
// Not a currency forecast: the budget is shown with its sensitivity to the rate.

public enum TripStyle: String, CaseIterable, Hashable, Codable, Sendable {
    case economy, comfort, premium
}

/// Daily costs per person in the local currency (accommodation per night).
public struct TripCosts: Hashable, Sendable {
    public var accommodation: Decimal
    public var food: Decimal
    public var transport: Decimal
    public var activities: Decimal

    public init(accommodation: Decimal, food: Decimal, transport: Decimal, activities: Decimal) {
        self.accommodation = accommodation
        self.food = food
        self.transport = transport
        self.activities = activities
    }
}

public struct TripDestination: Identifiable, Hashable, Sendable {
    public var id: String
    public var city: String
    public var country: String
    public var flag: String
    public var currency: CurrencyCode
    public var costs: [TripStyle: TripCosts]
}

/// Demo estimates, not market data. The UI labels them "Примерная оценка".
public enum TripCostTable {
    public static let destinations: [TripDestination] = [
        TripDestination(
            id: "istanbul", city: "Стамбул", country: "Турция", flag: "🇹🇷", currency: .turkishLira,
            costs: [
                .economy: TripCosts(accommodation: 1_500, food: 1_000, transport: 250, activities: 400),
                .comfort: TripCosts(accommodation: 3_000, food: 1_800, transport: 400, activities: 900),
                .premium: TripCosts(accommodation: 7_500, food: 3_500, transport: 900, activities: 2_000),
            ]
        ),
        TripDestination(
            id: "tbilisi", city: "Тбилиси", country: "Грузия", flag: "🇬🇪", currency: .usd,
            costs: [
                .economy: TripCosts(accommodation: 35, food: 25, transport: 5, activities: 15),
                .comfort: TripCosts(accommodation: 70, food: 40, transport: 8, activities: 25),
                .premium: TripCosts(accommodation: 160, food: 80, transport: 20, activities: 60),
            ]
        ),
        TripDestination(
            id: "dubai", city: "Дубай", country: "ОАЭ", flag: "🇦🇪", currency: .usd,
            costs: [
                .economy: TripCosts(accommodation: 80, food: 45, transport: 15, activities: 40),
                .comfort: TripCosts(accommodation: 160, food: 80, transport: 25, activities: 70),
                .premium: TripCosts(accommodation: 400, food: 180, transport: 60, activities: 160),
            ]
        ),
        TripDestination(
            id: "seoul", city: "Сеул", country: "Южная Корея", flag: "🇰🇷", currency: .usd,
            costs: [
                .economy: TripCosts(accommodation: 55, food: 30, transport: 8, activities: 20),
                .comfort: TripCosts(accommodation: 110, food: 50, transport: 12, activities: 40),
                .premium: TripCosts(accommodation: 260, food: 110, transport: 30, activities: 90),
            ]
        ),
    ]

    public static func destination(_ id: String) -> TripDestination? {
        destinations.first { $0.id == id }
    }
}

public enum TripCategory: String, CaseIterable, Hashable, Sendable {
    case accommodation, food, transport, activities, buffer
}

public struct TripBudgetLine: Hashable, Sendable, Identifiable {
    public var category: TripCategory
    public var amount: Money
    public var id: TripCategory { category }
}

public struct TripBudget: Hashable, Sendable {
    public var destination: TripDestination
    public var style: TripStyle
    public var start: CalendarDay
    /// Last day of the trip, inclusive.
    public var end: CalendarDay
    public var days: Int
    public var nights: Int
    /// Accommodation, food, transport, activities, 10% buffer — local currency.
    public var lines: [TripBudgetLine]
    public var base: Money
    public var buffer: Money
    public var total: Money
    public var totalInHome: Money
    /// totalInHome × 0.95 … × 1.05 — "if the rate moves by ±5%".
    public var low: Money
    public var high: Money
    /// Confirmed incomes after today and before the trip starts.
    public var incomesBefore: Int
    /// total ÷ incomes, rounded up; nil without incomes.
    public var perIncome: Money?
    public var perIncomeInHome: Money?
}

public enum TripError: Error, Hashable, Sendable {
    case startInPast
    case endBeforeStart
    case tooLong(maxDays: Int)
    case unsupportedCurrency
}

public enum TripPlanner {
    public static let maxDays = 60
    public static let bufferRate = Decimal(string: "0.1")!
    public static let sensitivity = Decimal(string: "0.05")!

    public static func budget(
        for destination: TripDestination,
        style: TripStyle,
        start: CalendarDay,
        end: CalendarDay,
        in snapshot: FinancialSnapshot
    ) throws -> TripBudget {
        guard start >= snapshot.today else { throw TripError.startInPast }
        guard end >= start else { throw TripError.endBeforeStart }
        let days = start.days(to: end) + 1
        guard days <= maxDays else { throw TripError.tooLong(maxDays: maxDays) }
        guard snapshot.rates.supports(destination.currency), let costs = destination.costs[style] else {
            throw TripError.unsupportedCurrency
        }

        let currency = destination.currency
        let nights = days - 1
        func money(_ value: Decimal) -> Money { Money(value, currency) }

        let accommodation = money(costs.accommodation * Decimal(nights))
        let food = money(costs.food * Decimal(days))
        let transport = money(costs.transport * Decimal(days))
        let activities = money(costs.activities * Decimal(days))
        let base = accommodation + food + transport + activities
        let buffer = (base * bufferRate).roundedToMinorUnits(.bankers)
        let total = base + buffer
        let totalInHome = snapshot.toHome(total)

        let incomes = GoalPlanner.incomeCount(after: snapshot.today, through: start.adding(days: -1), in: snapshot)
        var perIncome: Money?
        var perIncomeInHome: Money?
        if incomes > 0 {
            let local = (total / Decimal(incomes)).ceiled(toMultipleOf: GoalPlanner.planningStep(currency))
            perIncome = local
            perIncomeInHome = snapshot.toHome(local)
        }

        return TripBudget(
            destination: destination,
            style: style,
            start: start,
            end: end,
            days: days,
            nights: nights,
            lines: [
                TripBudgetLine(category: .accommodation, amount: accommodation),
                TripBudgetLine(category: .food, amount: food),
                TripBudgetLine(category: .transport, amount: transport),
                TripBudgetLine(category: .activities, amount: activities),
                TripBudgetLine(category: .buffer, amount: buffer),
            ],
            base: base,
            buffer: buffer,
            total: total,
            totalInHome: totalInHome,
            low: (totalInHome * (1 - sensitivity)).roundedToMinorUnits(.bankers),
            high: (totalInHome * (1 + sensitivity)).roundedToMinorUnits(.bankers),
            incomesBefore: incomes,
            perIncome: perIncome,
            perIncomeInHome: perIncomeInHome
        )
    }

    /// Creates the travel Space (local currency, target = total, date = start,
    /// fixed top-up per income) and a trip event on the start day that spends
    /// the budget from that Space (F06 AC5).
    public static func createTravelSpace(
        _ budget: TripBudget,
        name: String,
        spaceID: UUID = UUID(),
        in snapshot: FinancialSnapshot
    ) throws -> FinancialSnapshot {
        let draft = SpaceDraft(
            name: name,
            symbol: "airplane",
            kind: .travel,
            currency: budget.destination.currency,
            target: budget.total,
            targetDate: budget.start,
            rule: budget.perIncome.map { .fixed($0) }
        )
        var next = try SpaceOperations.create(draft, id: spaceID, in: snapshot)
        // The trip may lie beyond the 90-day horizon, so the event is added directly.
        next.purchases.append(PlannedPurchase(
            name: "\(budget.destination.city) ✈︎",
            amount: budget.total,
            date: budget.start,
            sourceSpaceID: spaceID
        ))
        return next
    }

    /// "Стамбул · февраль" — unique among Spaces.
    public static func suggestedName(for budget: TripBudget, monthName: String, in snapshot: FinancialSnapshot) -> String {
        let base = "\(budget.destination.city) · \(monthName)"
        var candidate = base
        var counter = 2
        while (try? SpaceOperations.validateName(candidate, in: snapshot)) == nil {
            candidate = "\(base) \(counter)"
            counter += 1
        }
        return candidate
    }
}

// MARK: - Starter data (onboarding "Начать со своими цифрами")

public struct StarterInput: Hashable, Sendable {
    public var homeCurrency: CurrencyCode
    /// Money the user can freely spend right now.
    public var freeBalance: Money
    public var salary: Money?
    public var salaryDay: Int?
    /// Monthly obligations (rent, utilities, subscriptions) to reserve from each salary.
    public var monthlyObligations: Money?

    public init(homeCurrency: CurrencyCode, freeBalance: Money, salary: Money? = nil, salaryDay: Int? = nil, monthlyObligations: Money? = nil) {
        self.homeCurrency = homeCurrency
        self.freeBalance = freeBalance
        self.salary = salary
        self.salaryDay = salaryDay
        self.monthlyObligations = monthlyObligations
    }
}

public enum StarterData {
    public static let freeSpaceID = UUID(uuidString: "00000000-0000-4000-8000-000000009001")!
    public static let obligationsSpaceID = UUID(uuidString: "00000000-0000-4000-8000-000000009002")!
    public static let cushionSpaceID = UUID(uuidString: "00000000-0000-4000-8000-000000009003")!

    /// A minimal real starting point: free money, an optional monthly salary and an
    /// optional obligations reserve topped up from each salary, plus an empty cushion.
    public static func snapshot(_ input: StarterInput, today: CalendarDay, rates: RateTable = .demo) -> FinancialSnapshot {
        let home = input.homeCurrency
        var spaces = [
            Space(id: freeSpaceID, name: "Свободные", symbol: "sparkles", kind: .free,
                  balance: rates.convert(input.freeBalance, to: home), isSystem: true, sortOrder: 0),
        ]
        var rules: [AllocationRule] = []
        var incomes: [Income] = []

        if let obligations = input.monthlyObligations, obligations.isPositive {
            spaces.append(Space(id: obligationsSpaceID, name: "Обязательства", symbol: "house", kind: .obligations,
                                balance: .zero(home), sortOrder: 1))
            rules.append(AllocationRule(spaceID: obligationsSpaceID, kind: .topUpTo(rates.convert(obligations, to: home)), order: 1))
        }
        spaces.append(Space(id: cushionSpaceID, name: "Подушка", symbol: "shield", kind: .savings,
                            balance: .zero(home), sortOrder: spaces.count))

        if let salary = input.salary, salary.isPositive {
            let day = min(max(input.salaryDay ?? 10, 1), 31)
            incomes.append(Income(name: "Зарплата", amount: rates.convert(salary, to: home), schedule: .monthly(day: day)))
        }

        return FinancialSnapshot(
            today: today,
            homeCurrency: home,
            spaces: spaces,
            incomes: incomes,
            rules: rules,
            rates: rates,
            settings: EngineSettings(minimumDailyLimit: rates.convert(.kzt(5_000), to: home))
        )
    }
}
