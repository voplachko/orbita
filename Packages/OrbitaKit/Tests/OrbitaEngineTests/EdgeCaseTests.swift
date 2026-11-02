import Foundation
import Testing
@testable import OrbitaEngine

/// Edge cases from Docs/02_FEATURE_SPEC.md §5 and the demo scenarios in 05 §6.
@Suite("Safe to Spend edge cases")
struct EdgeCaseTests {
    let sts = SafeToSpendCalculator()
    let projection = ProjectionEngine()

    @Test("No income: period runs to the end of the month")
    func noIncome() {
        let result = sts.calculate(DemoData.snapshot(.noIncome))

        #expect(result.period.nextIncome == nil)
        #expect(!result.period.endsAtIncome)
        #expect(result.period.end == CalendarDay(2026, 11, 1))
        #expect(result.period.days == 4)
        #expect(result.amount == .kzt(180_000))
        #expect(result.dailyLimit == .kzt(45_000))
    }

    @Test("Overspent: reserve does not cover obligations → 0 ₸ and shortfall 30 000 ₸")
    func overspent() {
        let result = sts.calculate(DemoData.snapshot(.overspent))

        #expect(result.freeBalance == .kzt(20_000))
        #expect(result.uncoveredPayments == .kzt(50_000))
        #expect(result.amount == .kzt(0))
        #expect(result.dailyLimit == .kzt(0))
        #expect(result.shortfall == .kzt(30_000))
        #expect(result.isOverspent)
        #expect(result.breakdown.contains { $0.kind == .shortfall && $0.amount == .kzt(30_000) })
        // Rent (130 000) comes first and is only partly covered by 100 000, so no payment is fully covered.
        #expect(result.reserved.first { $0.space.id == DemoIDs.obligations }?.paymentsCoveredInPeriod == 0)
    }

    @Test("Today is an income day: the period runs to the next income, not 0 days")
    func todayIsIncomeDay() {
        let result = sts.calculate(DemoData.snapshot(.default, today: CalendarDay(2026, 11, 9)))

        #expect(result.period.start == CalendarDay(2026, 11, 9))
        #expect(result.period.end == CalendarDay(2026, 12, 9))
        #expect(result.period.days == 30)
    }

    @Test("Today's income is not allocated again by the projection")
    func todaysIncomeNotReallocated() {
        let snapshot = DemoData.snapshot(.default, today: CalendarDay(2026, 11, 9))
        let result = projection.project(snapshot)

        #expect(result.points[0].freeAfterIncome == nil)
        #expect(!result.events(on: snapshot.today).contains { if case .income = $0.kind { true } else { false } })
    }

    @Test("Payments from free money are fully subtracted")
    func paymentFromFree() {
        var snapshot = DemoData.snapshot(.default)
        let index = snapshot.payments.firstIndex { $0.id == DemoIDs.utilities }!
        snapshot.payments[index].sourceSpaceID = DemoIDs.free

        let result = sts.calculate(snapshot)

        // 15 000 now comes from free money; the reserve still covers the other 135 000.
        #expect(result.uncoveredPayments == .kzt(15_000))
        #expect(result.amount == .kzt(165_000))
    }

    @Test("Partial coverage: only the uncovered remainder counts")
    func partialCoverage() {
        var snapshot = DemoData.snapshot(.default)
        snapshot.setBalance(.kzt(140_000), for: DemoIDs.obligations)

        let result = sts.calculate(snapshot)

        #expect(result.uncoveredPayments == .kzt(10_000))
        #expect(result.amount == .kzt(170_000))
    }

    @Test("Payment from a deleted Space falls on free money")
    func deletedSource() {
        var snapshot = DemoData.snapshot(.default)
        snapshot.payments.append(ScheduledPayment(
            name: "Спортзал", category: .other, amount: .kzt(12_000),
            schedule: .monthly(day: 2), sourceSpaceID: UUID()
        ))

        #expect(sts.calculate(snapshot).amount == .kzt(168_000))
    }

    @Test("Free money in a foreign currency is converted and marked approximate")
    func foreignFreeMoney() {
        var snapshot = DemoData.snapshot(.default)
        snapshot.spaces.append(Space(name: "Доллары", symbol: "dollarsign", kind: .free, balance: .usd(100), sortOrder: 9))

        let result = sts.calculate(snapshot)

        #expect(result.freeBalance == .kzt(231_000))
        #expect(result.amount == .kzt(231_000))
        #expect(result.isApproximate)
        #expect(result.breakdown.first?.isApproximate == true)
    }

    @Test("Unconfirmed income never raises Safe to Spend")
    func unconfirmedIncomeIgnored() {
        var snapshot = DemoData.snapshot(.default)
        snapshot.incomes.append(Income(
            name: "Бонус", amount: .kzt(300_000),
            schedule: .once(CalendarDay(2026, 10, 30)), isConfirmed: false
        ))

        let result = sts.calculate(snapshot)
        #expect(result.amount == .kzt(180_000))
        #expect(result.period.end == CalendarDay(2026, 11, 9))
    }

    @Test("Fresh user: zero everywhere, no crash, period to month end")
    func fresh() {
        let snapshot = DemoData.snapshot(.fresh)
        let result = sts.calculate(snapshot)

        #expect(result.amount == .kzt(0))
        #expect(!result.isOverspent)
        #expect(result.period.days == 4)
        #expect(result.reserved.isEmpty)

        let forecast = projection.project(snapshot)
        #expect(forecast.habitDailySpend == .kzt(0))
        #expect(forecast.firstNegativeDay == nil)
    }

    @Test("Goal reached scenario does not change Safe to Spend")
    func goalReached() {
        let snapshot = DemoData.snapshot(.goalReached)
        #expect(sts.calculate(snapshot).amount == .kzt(180_000))
        #expect(snapshot.space(DemoIDs.cushion)?.progress == 1)
    }

    @Test("A reserve shortfall in the projection is paid from free money")
    func projectionShortfallFromFree() throws {
        let result = projection.project(DemoData.snapshot(.overspent))

        let rent = try #require(result.events(on: CalendarDay(2026, 11, 1)).first)
        #expect(rent.paidFromFree == .kzt(30_000))
        // 20 000 − 4 × 12 000 (28–31 Oct) − 30 000 (rent) − 12 000 (1 Nov habit)
        #expect(try #require(result.point(on: CalendarDay(2026, 11, 1))).free == .kzt(-70_000))
        #expect(result.firstNegativeDay == CalendarDay(2026, 10, 29))
    }
}
