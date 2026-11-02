import Foundation
import Testing
@testable import OrbitaEngine

/// Golden 7.6 and F06 acceptance criteria.
@Suite("F06 · Borderless Planner")
struct TripPlannerTests {
    let snapshot = DemoData.snapshot(.default)
    let istanbul = TripCostTable.destination("istanbul")!

    private func budget(_ style: TripStyle = .comfort, start: CalendarDay = CalendarDay(2027, 2, 5), end: CalendarDay = CalendarDay(2027, 2, 10)) throws -> TripBudget {
        try TripPlanner.budget(for: istanbul, style: style, start: start, end: end, in: snapshot)
    }

    @Test("7.6 / AC1 · Istanbul, 6 days, comfort: 36 960 TRY ≈ 443 520 ₸")
    func golden() throws {
        let trip = try budget()
        #expect(trip.days == 6)
        #expect(trip.nights == 5)
        #expect(trip.lines.map(\.amount) == [.lira(15_000), .lira(10_800), .lira(2_400), .lira(5_400), .lira(3_360)])
        #expect(trip.base == .lira(33_600))
        #expect(trip.total == .lira(36_960))
        #expect(trip.totalInHome == .kzt(443_520))
    }

    @Test("AC2 · ±5% range: 421 344 – 465 696 ₸")
    func sensitivity() throws {
        let trip = try budget()
        #expect(trip.low == .kzt(421_344))
        #expect(trip.high == .kzt(465_696))
    }

    @Test("AC4 · Three salaries before 5 February: 12 320 TRY ≈ 147 840 ₸ each")
    func perIncome() throws {
        let trip = try budget()
        #expect(trip.incomesBefore == 3)
        #expect(trip.perIncome == .lira(12_320))
        #expect(trip.perIncomeInHome == .kzt(147_840))
    }

    @Test("A trip starting on payday doesn't count that salary")
    func startOnPayday() throws {
        let trip = try budget(start: CalendarDay(2027, 2, 9), end: CalendarDay(2027, 2, 14))
        #expect(trip.incomesBefore == 3)
    }

    @Test("AC3 · Style changes the budget")
    func styles() throws {
        #expect(try budget(.economy).total < (try budget(.comfort)).total)
        #expect(try budget(.premium).total > (try budget(.comfort)).total)
    }

    @Test("AC6 · Dates are validated")
    func validation() {
        #expect(throws: TripError.startInPast) {
            try budget(start: CalendarDay(2026, 10, 1), end: CalendarDay(2026, 10, 5))
        }
        #expect(throws: TripError.endBeforeStart) {
            try budget(start: CalendarDay(2027, 2, 5), end: CalendarDay(2027, 2, 1))
        }
        #expect(throws: TripError.tooLong(maxDays: 60)) {
            try budget(start: CalendarDay(2027, 2, 1), end: CalendarDay(2027, 4, 2))
        }
    }

    @Test("A one-day trip has no nights")
    func oneDay() throws {
        let trip = try budget(start: CalendarDay(2027, 2, 5), end: CalendarDay(2027, 2, 5))
        #expect(trip.days == 1)
        #expect(trip.nights == 0)
        #expect(trip.lines.first?.amount == .lira(0))
    }

    @Test("AC5 · Travel Space in TRY with target, date, rule and a trip event")
    func createSpace() throws {
        let trip = try budget()
        let id = DemoIDs.make(600)
        let name = TripPlanner.suggestedName(for: trip, monthName: "февраль", in: snapshot)
        #expect(name == "Стамбул · февраль")

        let next = try TripPlanner.createTravelSpace(trip, name: name, spaceID: id, in: snapshot)
        let space = try #require(next.space(id))
        #expect(space.kind == .travel)
        #expect(space.currency == .turkishLira)
        #expect(space.target == .lira(36_960))
        #expect(space.targetDate == CalendarDay(2027, 2, 5))
        #expect(next.rules.first { $0.spaceID == id }?.kind == .fixed(.lira(12_320)))
        #expect(next.purchases.contains { $0.sourceSpaceID == id && $0.date == CalendarDay(2027, 2, 5) && $0.amount == .lira(36_960) })

        // Today's Safe to Spend is unchanged; the next salary sets aside 147 840 ₸ more.
        #expect(SafeToSpendCalculator().calculate(next).amount == .kzt(180_000))
        let forecast = ProjectionEngine().project(next)
        #expect(try #require(forecast.point(on: CalendarDay(2026, 11, 9))).freeAfterIncome == .kzt(277_160))
    }

    @Test("Suggested name avoids duplicates")
    func uniqueName() throws {
        let trip = try budget()
        let first = try TripPlanner.createTravelSpace(trip, name: "Стамбул · февраль", in: snapshot)
        #expect(TripPlanner.suggestedName(for: trip, monthName: "февраль", in: first) == "Стамбул · февраль 2")
    }
}

@Suite("Onboarding starter data")
struct StarterDataTests {
    @Test("Free money, salary on the 10th, obligations reserve")
    func starter() throws {
        let input = StarterInput(homeCurrency: .kzt, freeBalance: .kzt(200_000), salary: .kzt(500_000), salaryDay: 10, monthlyObligations: .kzt(120_000))
        let snapshot = StarterData.snapshot(input, today: CalendarDay(2026, 10, 28))
        let sts = SafeToSpendCalculator().calculate(snapshot)

        #expect(sts.amount == .kzt(200_000))
        #expect(sts.period.end == CalendarDay(2026, 11, 10))
        #expect(sts.dailyLimit == .kzt(15_384)) // 200 000 / 13
        #expect(snapshot.spaces.count == 3)

        let salary = try #require(ProjectionEngine().project(snapshot).nextIncomeEvent)
        guard case let .income(_, lines) = salary.kind else { Issue.record("Expected income"); return }
        #expect(lines.map(\.credited) == [.kzt(120_000), .kzt(380_000)])
    }

    @Test("Only free money: period to month end, no rules")
    func minimal() {
        let snapshot = StarterData.snapshot(StarterInput(homeCurrency: .kzt, freeBalance: .kzt(90_000)), today: CalendarDay(2026, 10, 28))
        let sts = SafeToSpendCalculator().calculate(snapshot)
        #expect(sts.period.days == 4)
        #expect(sts.dailyLimit == .kzt(22_500))
        #expect(snapshot.rules.isEmpty)
    }
}
