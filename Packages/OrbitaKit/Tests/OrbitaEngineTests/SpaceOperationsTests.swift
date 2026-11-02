import Foundation
import Testing
@testable import OrbitaEngine

/// F01 Money Spaces — acceptance criteria that live in the engine.
@Suite("F01 · Space operations")
struct SpaceOperationsTests {
    let snapshot = DemoData.snapshot(.default)
    let sts = SafeToSpendCalculator()
    let projection = ProjectionEngine()

    // MARK: Transfers

    @Test("AC4 · 30 000 ₸ from free to the cushion → Safe to Spend 150 000 ₸")
    func transferLowersSafeToSpend() throws {
        let next = try SpaceOperations.transfer(amount: .kzt(30_000), from: DemoIDs.free, to: DemoIDs.cushion, in: snapshot)

        #expect(next.space(DemoIDs.free)?.balance == .kzt(150_000))
        #expect(next.space(DemoIDs.cushion)?.balance == .kzt(150_000))
        #expect(sts.calculate(next).amount == .kzt(150_000))
    }

    @Test("AC5 · 51 000 ₸ into the USD Space is exactly $100 at the demo rate")
    func crossCurrencyTransfer() throws {
        let quote = try SpaceOperations.quote(amount: .kzt(51_000), from: DemoIDs.free, to: DemoIDs.istanbul, in: snapshot)
        #expect(quote.debit == .kzt(51_000))
        #expect(quote.credit == .usd(100))
        #expect(quote.isConversion)

        let next = try SpaceOperations.transfer(amount: .kzt(51_000), from: DemoIDs.free, to: DemoIDs.istanbul, in: snapshot)
        #expect(next.space(DemoIDs.istanbul)?.balance == .usd(700))
        #expect(next.space(DemoIDs.free)?.balance == .kzt(129_000))
    }

    @Test("Display rate from USD to KZT is 510")
    func displayRate() throws {
        let quote = try SpaceOperations.quote(amount: .usd(10), from: DemoIDs.istanbul, to: DemoIDs.free, in: snapshot)
        #expect(quote.rate == 510)
        #expect(quote.credit == .kzt(5_100))
    }

    @Test("Transfers are validated")
    func transferValidation() {
        #expect(throws: SpaceError.insufficientFunds(available: .kzt(180_000))) {
            try SpaceOperations.transfer(amount: .kzt(200_000), from: DemoIDs.free, to: DemoIDs.cushion, in: snapshot)
        }
        #expect(throws: SpaceError.sameSpace) {
            try SpaceOperations.transfer(amount: .kzt(1), from: DemoIDs.free, to: DemoIDs.free, in: snapshot)
        }
        #expect(throws: SpaceError.nonPositiveAmount) {
            try SpaceOperations.transfer(amount: .kzt(0), from: DemoIDs.free, to: DemoIDs.cushion, in: snapshot)
        }
        #expect(throws: SpaceError.unsupportedCurrency) {
            try SpaceOperations.transfer(amount: .usd(10), from: DemoIDs.free, to: DemoIDs.cushion, in: snapshot)
        }
    }

    // MARK: Create

    @Test("AC7 · Goal 600 000 ₸ by 9 January 2027 → 200 000 ₸ from each of 3 salaries")
    func goalPlan() throws {
        let id = DemoIDs.make(500)
        let next = try SpaceOperations.create(
            SpaceDraft(name: "MacBook", symbol: "laptopcomputer", kind: .goal, currency: .kzt,
                       target: .kzt(600_000), targetDate: CalendarDay(2027, 1, 9)),
            id: id,
            in: snapshot
        )
        let space = try #require(next.space(id))
        let plan = try #require(GoalPlanner.plan(for: space, in: next))

        #expect(plan.remaining == .kzt(600_000))
        #expect(plan.incomesUntilTarget == 3)
        #expect(plan.suggestedPerIncome == .kzt(200_000))
        #expect(!plan.isReached)
        #expect(space.balance == .kzt(0))
        #expect(space.sortOrder == 4)
    }

    @Test("A goal with an auto top-up matches golden 7.4 C: free runs out on 26 November")
    func goalWithRule() throws {
        let next = try SpaceOperations.create(
            SpaceDraft(name: "MacBook", symbol: "laptopcomputer", kind: .goal, currency: .kzt,
                       target: .kzt(600_000), targetDate: CalendarDay(2027, 1, 9),
                       rule: .fixed(.kzt(200_000))),
            in: snapshot
        )

        // Current Safe to Spend does not change — the first set-aside is on the next salary.
        #expect(sts.calculate(next).amount == .kzt(180_000))

        let forecast = projection.project(next)
        #expect(try #require(forecast.point(on: CalendarDay(2026, 11, 9))).freeAfterIncome == .kzt(225_000))
        #expect(forecast.firstNegativeDay == CalendarDay(2026, 11, 26))
    }

    @Test("AC10 · Names are trimmed, required, ≤ 32 characters and unique ignoring case")
    func nameValidation() {
        #expect(throws: SpaceError.duplicateName) {
            try SpaceOperations.validateName("  подушка ", in: snapshot)
        }
        #expect(throws: SpaceError.emptyName) {
            try SpaceOperations.validateName("   ", in: snapshot)
        }
        #expect(throws: SpaceError.nameTooLong(max: 32)) {
            try SpaceOperations.validateName(String(repeating: "я", count: 33), in: snapshot)
        }
        #expect((try? SpaceOperations.validateName("  Отпуск ", in: snapshot)) == "Отпуск")
        // Renaming a Space to its own name is fine.
        #expect((try? SpaceOperations.validateName("Подушка", excluding: DemoIDs.cushion, in: snapshot)) == "Подушка")
    }

    @Test("Free Spaces can't be created; targets must match the currency")
    func createValidation() {
        #expect(throws: SpaceError.invalidKind) {
            try SpaceOperations.create(SpaceDraft(name: "Ещё свободные", symbol: "sparkles", kind: .free, currency: .kzt), in: snapshot)
        }
        #expect(throws: SpaceError.invalidTarget) {
            try SpaceOperations.create(SpaceDraft(name: "Цель", symbol: "star", kind: .goal, currency: .kzt, target: .usd(100)), in: snapshot)
        }
        #expect(throws: SpaceError.invalidRule) {
            try SpaceOperations.create(SpaceDraft(name: "Цель", symbol: "star", kind: .goal, currency: .kzt, rule: .percent(2)), in: snapshot)
        }
    }

    // MARK: Delete

    @Test("AC2 · The system free Space can't be deleted")
    func deleteSystem() {
        #expect(throws: SpaceError.cannotModifySystemSpace) {
            try SpaceOperations.delete(DemoIDs.free, moveRemainderTo: DemoIDs.cushion, in: snapshot)
        }
    }

    @Test("AC3 · Deleting a Space with money requires a destination; money and rule move")
    func deleteWithMoney() throws {
        #expect(throws: SpaceError.destinationRequired) {
            try SpaceOperations.delete(DemoIDs.cushion, moveRemainderTo: nil, in: snapshot)
        }

        let next = try SpaceOperations.delete(DemoIDs.cushion, moveRemainderTo: DemoIDs.free, in: snapshot)
        #expect(next.space(DemoIDs.cushion) == nil)
        #expect(next.space(DemoIDs.free)?.balance == .kzt(300_000))
        #expect(!next.rules.contains { $0.spaceID == DemoIDs.cushion })
        #expect(sts.calculate(next).amount == .kzt(300_000))
    }

    @Test("Deleting the obligations reserve moves its payments to free money")
    func deleteReserve() throws {
        let next = try SpaceOperations.delete(DemoIDs.obligations, moveRemainderTo: DemoIDs.free, in: snapshot)

        #expect(next.payments.allSatisfy { $0.sourceSpaceID == DemoIDs.free })
        // 180 000 + 150 000 moved − 150 000 of payments now uncovered
        #expect(sts.calculate(next).amount == .kzt(180_000))
    }

    @Test("Foreign-currency remainder is converted on delete")
    func deleteForeign() throws {
        let next = try SpaceOperations.delete(DemoIDs.istanbul, moveRemainderTo: DemoIDs.free, in: snapshot)
        #expect(next.space(DemoIDs.free)?.balance == .kzt(486_000)) // 180 000 + 600 × 510
    }

    // MARK: Update

    @Test("Update keeps kind and currency, validates name and target")
    func update() throws {
        let next = try SpaceOperations.update(
            DemoIDs.cushion, name: "Подушка безопасности", symbol: "shield.lefthalf.filled",
            target: .kzt(1_500_000), targetDate: nil, in: snapshot
        )
        let cushion = try #require(next.space(DemoIDs.cushion))
        #expect(cushion.name == "Подушка безопасности")
        #expect(cushion.kind == .savings)
        #expect(cushion.target == .kzt(1_500_000))

        #expect(throws: SpaceError.duplicateName) {
            try SpaceOperations.update(DemoIDs.cushion, name: "Стамбул", symbol: "shield", target: nil, targetDate: nil, in: snapshot)
        }
    }

    // MARK: Goals

    @Test("AC8 · A reached goal is detected")
    func goalReached() throws {
        let reached = DemoData.snapshot(.goalReached)
        let plan = try #require(GoalPlanner.plan(for: reached.space(DemoIDs.cushion)!, in: reached))
        #expect(plan.isReached)
        #expect(plan.remaining == .kzt(0))
        #expect(plan.suggestedPerIncome == nil)
    }

    @Test("Income count is (start, end]")
    func incomeCount() {
        let today = CalendarDay(2026, 10, 28)
        #expect(GoalPlanner.incomeCount(after: today, through: CalendarDay(2026, 11, 8), in: snapshot) == 0)
        #expect(GoalPlanner.incomeCount(after: today, through: CalendarDay(2026, 11, 9), in: snapshot) == 1)
        #expect(GoalPlanner.incomeCount(after: today, through: CalendarDay(2027, 2, 5), in: snapshot) == 3)
    }

    // MARK: Rules

    @Test("AC6 · Preview of the next salary comes from the projection")
    func rulesPreview() throws {
        let event = try #require(projection.project(snapshot).nextIncomeEvent)
        #expect(event.day == CalendarDay(2026, 11, 9))
        guard case let .income(_, lines) = event.kind else {
            Issue.record("Expected income")
            return
        }
        #expect(lines.map(\.debited) == [.kzt(150_000), .kzt(60_000), .kzt(51_000), .kzt(389_000)])
    }

    @Test("Setting, replacing and removing a rule")
    func setRule() throws {
        var next = try AllocationRuleOperations.setRule(.fixed(.kzt(80_000)), for: DemoIDs.cushion, in: snapshot)
        #expect(next.rules.count == 3)
        #expect(next.rules.first { $0.spaceID == DemoIDs.cushion }?.kind == .fixed(.kzt(80_000)))

        next = try AllocationRuleOperations.setRule(nil, for: DemoIDs.cushion, in: next)
        #expect(next.rules.count == 2)

        next = try AllocationRuleOperations.setRule(.percent(Decimal(string: "0.1")!), for: DemoIDs.cushion, in: next)
        #expect(next.rules.last?.spaceID == DemoIDs.cushion)
        #expect(next.rules.last?.order == 4)

        #expect(throws: SpaceError.invalidRule) {
            try AllocationRuleOperations.setRule(.fixed(.kzt(1)), for: DemoIDs.free, in: snapshot)
        }
    }

    @Test("Reordering changes the allocation order")
    func reorder() throws {
        // Cushion first, then obligations, then Istanbul
        let next = AllocationRuleOperations.reorder(
            [DemoIDs.ruleCushion, DemoIDs.ruleObligations, DemoIDs.ruleIstanbul],
            in: snapshot
        )
        #expect(AllocationRuleOperations.orderedRules(in: next).map(\.id)
                == [DemoIDs.ruleCushion, DemoIDs.ruleObligations, DemoIDs.ruleIstanbul])
        #expect(next.rules.map(\.order).sorted() == [1, 2, 3])
    }
}
