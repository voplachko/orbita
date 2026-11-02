import Foundation
import Testing
@testable import OrbitaEngine

/// Golden values from Docs/05_MOCK_ENGINE.md §7. They must match exactly.
/// If one fails, the engine is wrong — not the number. Change the doc first, then the test.
@Suite("Golden values · 05_MOCK_ENGINE §7")
struct GoldenTests {
    let snapshot = DemoData.snapshot(.default)
    let sts = SafeToSpendCalculator()
    let projection = ProjectionEngine()

    // MARK: 7.1 Safe to Spend on 2026-10-28

    @Test("7.1 Safe to Spend: 180 000 ₸, 15 000 ₸ a day until 9 November")
    func safeToSpendDefault() {
        let result = sts.calculate(snapshot)

        #expect(result.period.start == CalendarDay(2026, 10, 28))
        #expect(result.period.end == CalendarDay(2026, 11, 9))
        #expect(result.period.nextIncome?.income.id == DemoIDs.salary)
        #expect(result.period.days == 12)
        #expect(result.freeBalance == .kzt(180_000))
        #expect(result.uncoveredPayments == .kzt(0))
        #expect(result.plannedPurchases == .kzt(0))
        #expect(result.amount == .kzt(180_000))
        #expect(result.dailyLimit == .kzt(15_000))
        #expect(result.shortfall == .kzt(0))
        #expect(!result.isOverspent)
        #expect(!result.isApproximate)
    }

    @Test("7.1 Breakdown reads like the receipt in F02 AC2")
    func safeToSpendBreakdown() {
        let lines = sts.calculate(snapshot).breakdown

        #expect(lines.map(\.kind) == [
            .freeBalance,
            .uncoveredPayments(until: CalendarDay(2026, 11, 9)),
            .noPlannedPurchases,
            .safeToSpend,
            .dailyLimit(days: 12),
            .unconfirmedIncomeNotCounted(id: DemoIDs.freelance, name: "Фриланс", day: CalendarDay(2026, 11, 20)),
        ])
        #expect(lines.map(\.amount) == [
            .kzt(180_000), .kzt(0), .kzt(0), .kzt(180_000), .kzt(15_000), .usd(1_200),
        ])
    }

    @Test("7.1 Reserved Spaces explain what is not in Safe to Spend (F02 AC3)")
    func reservedSpaces() {
        let reserved = sts.calculate(snapshot).reserved

        #expect(reserved.map(\.space.id) == [DemoIDs.obligations, DemoIDs.cushion, DemoIDs.istanbul])
        #expect(reserved.map(\.amountInHome) == [.kzt(150_000), .kzt(120_000), .kzt(306_000)])
        #expect(reserved.map(\.isApproximate) == [false, false, true])
        #expect(reserved[0].paymentsCoveredInPeriod == 5)
    }

    // MARK: 7.2 Dinner moved to 2026-11-06

    @Test("7.2 Moving the dinner into the period: 160 000 ₸, 13 333 ₸ a day")
    func dinnerMovedIntoPeriod() {
        var moved = snapshot
        moved.purchases[0].date = CalendarDay(2026, 11, 6)

        let result = sts.calculate(moved)

        #expect(result.plannedPurchases == .kzt(20_000))
        #expect(result.amount == .kzt(160_000))
        #expect(result.dailyLimit == .kzt(13_333))
        #expect(result.breakdown.contains {
            $0.kind == .plannedPurchase(id: DemoIDs.birthdayDinner, name: "Ужин в честь дня рождения", day: CalendarDay(2026, 11, 6))
                && $0.amount == .kzt(20_000)
        })
    }

    // MARK: 7.3 Projection

    @Test("7.3 Habit is 12 000 ₸ a day")
    func habit() {
        #expect(HabitCalculator.dailySpend(snapshot) == .kzt(12_000))
    }

    @Test("7.3 Projection points")
    func projectionPoints() throws {
        let result = projection.project(snapshot)

        #expect(result.points.count == 90)
        #expect(result.points.first?.day == CalendarDay(2026, 10, 28))
        #expect(result.points.last?.day == CalendarDay(2027, 1, 25))

        #expect(try #require(result.point(on: CalendarDay(2026, 11, 8))).free == .kzt(36_000))
        #expect(try #require(result.point(on: CalendarDay(2026, 11, 9))).freeAfterIncome == .kzt(425_000))
        #expect(try #require(result.point(on: CalendarDay(2026, 12, 8))).free == .kzt(45_000))
        #expect(try #require(result.point(on: CalendarDay(2027, 1, 8))).free == .kzt(62_000))

        #expect(result.lowestPoint.day == CalendarDay(2026, 11, 8))
        #expect(result.lowestPoint.free == .kzt(36_000))
        #expect(result.firstNegativeDay == nil)
    }

    @Test("7.3 Salary on 9 November is split by the rules")
    func salaryAllocation() throws {
        let result = projection.project(snapshot)
        let salary = try #require(result.events(on: CalendarDay(2026, 11, 9)).first {
            if case .income = $0.kind { return true } else { return false }
        })
        guard case let .income(_, allocations) = salary.kind else {
            Issue.record("Expected an income event")
            return
        }

        #expect(allocations.map(\.spaceID) == [DemoIDs.obligations, DemoIDs.cushion, DemoIDs.istanbul, DemoIDs.free])
        #expect(allocations.map(\.debited) == [.kzt(150_000), .kzt(60_000), .kzt(51_000), .kzt(389_000)])
        #expect(allocations.map(\.credited) == [.kzt(150_000), .kzt(60_000), .usd(100), .kzt(389_000)])
        #expect(allocations.last?.isRemainder == true)
    }

    @Test("7.3 Obligations reserve runs to zero before each salary and never touches free money")
    func obligationsCoverPayments() throws {
        let result = projection.project(snapshot)

        let beforeSalary = try #require(result.point(on: CalendarDay(2026, 11, 8)))
        #expect(beforeSalary.balances[DemoIDs.obligations] == .kzt(0))

        let payments = result.events.filter { if case .payment = $0.kind { true } else { false } }
        #expect(!payments.isEmpty)
        #expect(payments.allSatisfy { $0.paidFromFree == .kzt(0) })
    }

    @Test("7.3 Unconfirmed freelance income is on the timeline but not in the forecast")
    func unconfirmedIncomeOnTimeline() throws {
        let result = projection.project(snapshot)
        let day = CalendarDay(2026, 11, 20)

        let events = result.events(on: day)
        #expect(events.contains { if case .unconfirmedIncome(let income) = $0.kind { income.id == DemoIDs.freelance } else { false } })

        // Free on 20.11 follows the ordinary curve: 425 000 − 20 000 (dinner) − 12 × 12 000.
        #expect(try #require(result.point(on: day)).free == .kzt(261_000))
    }
}
