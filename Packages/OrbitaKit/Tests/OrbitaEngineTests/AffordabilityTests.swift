import Foundation
import Testing
@testable import OrbitaEngine

/// Golden 7.4 and F03 acceptance criteria.
@Suite("F03 · Can I Afford It")
struct AffordabilityTests {
    let snapshot = DemoData.snapshot(.default)
    let engine = AffordabilityEngine()

    private func evaluate(_ price: Money, months: Int = 3, title: String = "Покупка", in snapshot: FinancialSnapshot? = nil) -> AffordabilityResult {
        engine.evaluate(title: title, price: price, savingMonths: months, in: snapshot ?? self.snapshot)
    }

    // MARK: Golden 7.4 — MacBook 600 000 ₸

    @Test("7.4 A · Now: missing 420 000 ₸")
    func macbookNow() throws {
        let a = try #require(evaluate(.kzt(600_000), title: "MacBook").scenario(.now))
        #expect(a.verdict == .notPossible)
        #expect(a.blocker == .missing(.kzt(420_000)))
        #expect(a.available == .kzt(180_000))
    }

    @Test("7.4 B · After the 9 November salary: 425 000 available, missing 175 000 ₸")
    func macbookAfterSalary() throws {
        let b = try #require(evaluate(.kzt(600_000)).scenario(.afterNextIncome))
        #expect(b.verdict == .notPossible)
        #expect(b.purchaseDay == CalendarDay(2026, 11, 9))
        #expect(b.available == .kzt(425_000))
        #expect(b.blocker == .missing(.kzt(175_000)))
    }

    @Test("7.4 C · Save over 3 months: 200 000 per salary, 6 300 a day, tight, buy on 9 January")
    func macbookSave() throws {
        let result = evaluate(.kzt(600_000), months: 3, title: "MacBook")
        let c = try #require(result.scenario(.save(months: 3)))

        #expect(c.setAsidePerIncome == .kzt(200_000))
        #expect(c.available == .kzt(389_000))
        #expect(c.remainder == .kzt(189_000))
        #expect(c.days == 30)
        #expect(c.newDailyLimit == .kzt(6_300))
        #expect(c.verdict == .tight)
        #expect(c.purchaseDay == CalendarDay(2027, 1, 9))
        #expect(c.firstNegativeDayAtHabit == CalendarDay(2026, 11, 26))

        // F03 AC2 — C is recommended: the first possible scenario.
        #expect(result.recommended == .save(months: 3))
        #expect(result.habitDailySpend == .kzt(12_000))
    }

    @Test("AC3 · Six months: 100 000 per salary")
    func sixMonths() throws {
        let c = try #require(evaluate(.kzt(600_000), months: 6).scenario(.save(months: 6)))
        #expect(c.setAsidePerIncome == .kzt(100_000))
        #expect(c.newDailyLimit == .kzt(9_633)) // 289 000 / 30
        #expect(c.purchaseDay == CalendarDay(2027, 4, 9))
    }

    // MARK: Other purchases

    @Test("AC4 · Headphones 120 000 ₸ now: tight, 5 000 ₸ a day")
    func headphones() throws {
        let a = try #require(evaluate(.kzt(120_000)).scenario(.now))
        #expect(a.verdict == .tight)
        #expect(a.newDailyLimit == .kzt(5_000))
        #expect(a.remainder == .kzt(60_000))
    }

    @Test("AC5 · Coffee machine 30 000 ₸ now: comfortable, 12 500 ₸ a day, recommended")
    func coffeeMachine() throws {
        let result = evaluate(.kzt(30_000))
        let a = try #require(result.scenario(.now))
        #expect(a.verdict == .comfortable)
        #expect(a.newDailyLimit == .kzt(12_500))
        #expect(result.recommended == .now)
    }

    @Test("Below the minimum daily limit is not possible")
    func belowMinimum() throws {
        let a = try #require(evaluate(.kzt(130_000)).scenario(.now)) // 50 000 / 12 = 4 166
        #expect(a.verdict == .notPossible)
        #expect(a.blocker == .belowMinimum)
    }

    @Test("A price in dollars is converted to tenge")
    func foreignPrice() throws {
        let result = evaluate(.usd(100))
        #expect(result.priceInHome == .kzt(51_000))
        #expect(result.isApproximate)
        #expect(result.scenario(.now)?.remainder == .kzt(129_000))
    }

    @Test("Without income only A can work")
    func noIncome() throws {
        let result = evaluate(.kzt(600_000), in: DemoData.snapshot(.noIncome))
        #expect(result.scenario(.afterNextIncome)?.blocker == .noIncome)
        #expect(result.scenario(.save(months: 3))?.blocker == .noIncome)
        #expect(result.recommended == nil)
    }

    @Test("AC7 · Goal draft for scenario C")
    func goalDraft() throws {
        let result = evaluate(.kzt(600_000), months: 3, title: "  MacBook ")
        let draft = try #require(engine.goalDraft(for: result, months: 3))
        #expect(draft.name == "MacBook")
        #expect(draft.kind == .goal)
        #expect(draft.target == .kzt(600_000))
        #expect(draft.targetDate == CalendarDay(2027, 1, 9))
        #expect(draft.rule == .fixed(.kzt(200_000)))

        // Creating it leaves today's Safe to Spend untouched (AC7).
        let next = try SpaceOperations.create(draft, in: snapshot)
        #expect(SafeToSpendCalculator().calculate(next).amount == .kzt(180_000))
    }

    @Test("AC6 · No scenario ever touches savings or obligations")
    func neverUsesReserves() {
        let result = evaluate(.kzt(250_000))
        // A would be possible only with the cushion (120 000) — it must still say "missing".
        #expect(result.scenario(.now)?.blocker == .missing(.kzt(70_000)))
    }
}

@Suite("Planned purchases")
struct PurchaseOperationsTests {
    let snapshot = DemoData.snapshot(.default)

    @Test("Buying today lowers Safe to Spend")
    func buyToday() throws {
        let next = try PurchaseOperations.add(name: "Кофемашина", amount: .kzt(30_000), on: snapshot.today, in: snapshot)
        let sts = SafeToSpendCalculator().calculate(next)
        #expect(sts.amount == .kzt(150_000))
        #expect(sts.dailyLimit == .kzt(12_500))
    }

    @Test("Moving the dinner into the period equals golden 7.2")
    func moveDinner() throws {
        let next = try PurchaseOperations.move(DemoIDs.birthdayDinner, to: CalendarDay(2026, 11, 6), in: snapshot)
        #expect(SafeToSpendCalculator().calculate(next).amount == .kzt(160_000))
    }

    @Test("Dates and amounts are validated")
    func validation() {
        #expect(throws: PurchaseError.dateInPast) {
            try PurchaseOperations.add(name: "X", amount: .kzt(1), on: CalendarDay(2026, 10, 27), in: snapshot)
        }
        #expect(throws: PurchaseError.dateBeyondHorizon) {
            try PurchaseOperations.add(name: "X", amount: .kzt(1), on: CalendarDay(2027, 1, 26), in: snapshot)
        }
        #expect(throws: PurchaseError.nonPositiveAmount) {
            try PurchaseOperations.add(name: "X", amount: .kzt(0), on: snapshot.today, in: snapshot)
        }
        #expect(throws: PurchaseError.emptyName) {
            try PurchaseOperations.add(name: " ", amount: .kzt(1), on: snapshot.today, in: snapshot)
        }
        #expect(throws: PurchaseError.purchaseNotFound) {
            try PurchaseOperations.remove(UUID(), in: snapshot)
        }
    }
}
