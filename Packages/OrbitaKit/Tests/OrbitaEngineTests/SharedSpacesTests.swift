import Foundation
import Testing
@testable import OrbitaEngine

/// Golden 7.5 and F05 acceptance criteria.
@Suite("F05 · Shared Spaces")
struct SharedSpacesTests {
    let snapshot = DemoData.snapshot(.default)

    private var group: SharedGroup { snapshot.sharedGroups[0] }

    private func transfers(_ group: SharedGroup) -> [String] {
        SharedLedger.settlement(group).map { transfer in
            let from = group.member(transfer.fromID)!.name
            let to = group.member(transfer.toID)!.name
            return "\(from) → \(to) \(transfer.amount.amount)"
        }
    }

    @Test("AC1 · $1 840 of $3 200, contributions per member")
    func collected() {
        let totals = SharedLedger.contributions(of: group, in: snapshot)
        #expect(totals[DemoIDs.memberAliya] == .usd(600))
        #expect(totals[DemoIDs.memberDana] == .usd(520))
        #expect(totals[DemoIDs.memberArman] == .usd(400))
        #expect(totals[DemoIDs.memberTimur] == .usd(320))
        #expect(SharedLedger.collected(group, in: snapshot) == .usd(1_840))
        #expect(group.orderedMembers.map(\.name) == ["Алия", "Дана", "Арман", "Тимур"])
    }

    @Test("7.5 · Positions and minimum transfers")
    func goldenSettlement() {
        let positions = SharedLedger.positions(group)
        #expect(positions[DemoIDs.memberAliya] == .usd(260))
        #expect(positions[DemoIDs.memberArman] == .usd(20))
        #expect(positions[DemoIDs.memberDana] == .usd(-140))
        #expect(positions[DemoIDs.memberTimur] == .usd(-140))

        #expect(transfers(group) == ["Дана → Алия 140", "Тимур → Алия 120", "Тимур → Арман 20"])
    }

    @Test("AC3 · Dinner $80 paid by Timur, split equally")
    func dinnerByTimur() throws {
        let next = try SharedOperations.addExpense(
            groupID: DemoIDs.istanbulGroup, title: "Ужин", payerID: DemoIDs.memberTimur,
            amount: .usd(80), split: .equal, in: snapshot
        )
        let updated = next.sharedGroups[0]
        let positions = SharedLedger.positions(updated)
        #expect(positions[DemoIDs.memberAliya] == .usd(240))
        #expect(positions[DemoIDs.memberArman] == .usd(0))
        #expect(positions[DemoIDs.memberDana] == .usd(-160))
        #expect(positions[DemoIDs.memberTimur] == .usd(-80))
        #expect(transfers(updated) == ["Дана → Алия 160", "Тимур → Алия 80"])
    }

    @Test("AC4 · Shares must add up to 100%, exact amounts to the expense")
    func splitValidation() {
        let half = Decimal(string: "0.5")!
        let four = Decimal(string: "0.4")!
        #expect(throws: SharedError.sharesUnbalanced(remaining: Decimal(string: "0.1")!)) {
            try SharedOperations.addExpense(
                groupID: DemoIDs.istanbulGroup, title: "Такси", payerID: DemoIDs.memberAliya, amount: .usd(50),
                split: .shares([DemoIDs.memberAliya: half, DemoIDs.memberDana: four]), in: snapshot
            )
        }
        #expect(throws: SharedError.exactUnbalanced(remaining: .usd(10))) {
            try SharedOperations.addExpense(
                groupID: DemoIDs.istanbulGroup, title: "Такси", payerID: DemoIDs.memberAliya, amount: .usd(50),
                split: .exact([DemoIDs.memberAliya: .usd(20), DemoIDs.memberDana: .usd(20)]), in: snapshot
            )
        }
        #expect(throws: SharedError.emptyTitle) {
            try SharedOperations.addExpense(
                groupID: DemoIDs.istanbulGroup, title: "  ", payerID: DemoIDs.memberAliya, amount: .usd(50),
                split: .equal, in: snapshot
            )
        }
    }

    @Test("Shares and exact splits work")
    func customSplits() throws {
        let next = try SharedOperations.addExpense(
            groupID: DemoIDs.istanbulGroup, title: "Такси", payerID: DemoIDs.memberDana, amount: .usd(50),
            split: .exact([DemoIDs.memberDana: .usd(30), DemoIDs.memberTimur: .usd(20)]), in: snapshot
        )
        // Dana −140 + 50 − 30 = −120; Timur −140 − 20 = −160
        let positions = SharedLedger.positions(next.sharedGroups[0])
        #expect(positions[DemoIDs.memberDana] == .usd(-120))
        #expect(positions[DemoIDs.memberTimur] == .usd(-160))
    }

    @Test("Rounding leftovers go to the payer")
    func rounding() throws {
        let expense = GroupExpense(title: "Музей", payerID: DemoIDs.memberAliya, amount: .usd(100), day: snapshot.today)
        let three = Array(group.orderedMembers.prefix(3))
        let shares = try SharedLedger.shares(of: expense, members: three)
        #expect(shares[DemoIDs.memberDana] == Money("33.33", .usd))
        #expect(shares[DemoIDs.memberAliya] == Money("33.34", .usd))
        #expect(shares.values.sum(in: .usd) == .usd(100))
    }

    @Test("AC5 · Contributions never change debts")
    func contributionsAreSeparate() throws {
        let next = try SharedOperations.addContribution(
            groupID: DemoIDs.istanbulGroup, memberID: DemoIDs.memberDana, amount: .usd(200), in: snapshot
        )
        #expect(SharedLedger.collected(next.sharedGroups[0], in: next) == .usd(2_040))
        #expect(transfers(next.sharedGroups[0]) == transfers(group))
        // Another member's contribution doesn't touch my money.
        #expect(SafeToSpendCalculator().calculate(next).amount == .kzt(180_000))
    }

    @Test("My contribution moves money from free into the shared Space")
    func myContribution() throws {
        let next = try SharedOperations.addContribution(
            groupID: DemoIDs.istanbulGroup, memberID: DemoIDs.memberAliya, amount: .usd(100), in: snapshot
        )
        #expect(next.space(DemoIDs.istanbul)?.balance == .usd(700))
        #expect(next.space(DemoIDs.free)?.balance == .kzt(129_000))
        #expect(SharedLedger.collected(next.sharedGroups[0], in: next) == .usd(1_940))
        #expect(SafeToSpendCalculator().calculate(next).amount == .kzt(129_000))

        #expect(throws: SharedError.insufficientFunds(available: .kzt(180_000))) {
            try SharedOperations.addContribution(
                groupID: DemoIDs.istanbulGroup, memberID: DemoIDs.memberAliya, amount: .usd(1_000), in: snapshot
            )
        }
    }

    @Test("AC6 · Settle up clears debts and records the transfers")
    func settleUp() throws {
        let next = try SharedOperations.settleUp(groupID: DemoIDs.istanbulGroup, in: snapshot)
        let settled = next.sharedGroups[0]
        #expect(SharedLedger.settlement(settled).isEmpty)
        #expect(settled.settleUps.count == 1)
        #expect(settled.settleUps[0].transfers.count == 3)
        #expect(settled.settleUps[0].day == snapshot.today)

        #expect(throws: SharedError.nothingToSettle) {
            try SharedOperations.settleUp(groupID: DemoIDs.istanbulGroup, in: next)
        }

        // New expenses after the settle-up count again.
        let later = try SharedOperations.addExpense(
            groupID: DemoIDs.istanbulGroup, title: "Кофе", payerID: DemoIDs.memberArman, amount: .usd(20),
            split: .equal, in: next
        )
        #expect(SharedLedger.settlement(later.sharedGroups[0]).count == 3)
    }

    @Test("Deleting the shared Space removes its group")
    func deleteRemovesGroup() throws {
        let next = try SpaceOperations.delete(DemoIDs.istanbul, moveRemainderTo: DemoIDs.free, in: snapshot)
        #expect(next.sharedGroups.isEmpty)
    }
}
