import Foundation
import Testing
@testable import OrbitaEngine

@Suite("CalendarDay")
struct CalendarDayTests {
    @Test("Epoch round-trip over several years")
    func roundTrip() {
        var day = CalendarDay(2023, 1, 1)
        let end = CalendarDay(2029, 1, 1)
        var previous = day.daysSinceEpoch - 1
        while day < end {
            #expect(CalendarDay(daysSinceEpoch: day.daysSinceEpoch) == day)
            #expect(day.daysSinceEpoch == previous + 1)
            previous = day.daysSinceEpoch
            day = day.adding(days: 1)
        }
    }

    @Test("Known dates")
    func knownDates() {
        #expect(CalendarDay(1970, 1, 1).daysSinceEpoch == 0)
        #expect(CalendarDay(2026, 10, 28).days(to: CalendarDay(2026, 11, 9)) == 12)
        #expect(CalendarDay(2026, 12, 31).adding(days: 1) == CalendarDay(2027, 1, 1))
        #expect(CalendarDay(2028, 2, 28).adding(days: 1) == CalendarDay(2028, 2, 29))
        #expect(CalendarDay(2026, 10, 28).firstDayOfNextMonth == CalendarDay(2026, 11, 1))
    }

    @Test("ISO parsing and Codable")
    func iso() throws {
        #expect(CalendarDay(iso: "2026-11-09") == CalendarDay(2026, 11, 9))
        #expect(CalendarDay(iso: "2026-02-30") == nil)
        #expect(CalendarDay(2026, 3, 5).iso == "2026-03-05")

        let data = try JSONEncoder().encode([CalendarDay(2026, 11, 9)])
        #expect(String(decoding: data, as: UTF8.self) == "[\"2026-11-09\"]")
        #expect(try JSONDecoder().decode([CalendarDay].self, from: data) == [CalendarDay(2026, 11, 9)])
    }

    @Test("Ranges are iterable")
    func ranges() {
        let range = CalendarDay(2026, 10, 30)..<CalendarDay(2026, 11, 2)
        #expect(Array(range) == [CalendarDay(2026, 10, 30), CalendarDay(2026, 10, 31), CalendarDay(2026, 11, 1)])
    }
}

@Suite("Schedule")
struct ScheduleTests {
    @Test("Monthly on the 31st falls on the last day of short months")
    func monthlyClamps() {
        let schedule = Schedule.monthly(day: 31)
        #expect(schedule.occurs(on: CalendarDay(2027, 2, 28)))
        #expect(schedule.occurs(on: CalendarDay(2026, 11, 30)))
        #expect(!schedule.occurs(on: CalendarDay(2026, 12, 30)))
        #expect(schedule.occurs(on: CalendarDay(2026, 12, 31)))
    }

    @Test("Next occurrence is strictly after the date")
    func nextOccurrence() {
        let salary = Schedule.monthly(day: 9)
        #expect(salary.nextOccurrence(after: CalendarDay(2026, 10, 28)) == CalendarDay(2026, 11, 9))
        #expect(salary.nextOccurrence(after: CalendarDay(2026, 11, 9)) == CalendarDay(2026, 12, 9))
        #expect(Schedule.once(CalendarDay(2026, 1, 1)).nextOccurrence(after: CalendarDay(2026, 10, 28)) == nil)
    }

    @Test("Every N days from an anchor")
    func everyNDays() {
        let biweekly = Schedule.everyNDays(14, anchor: CalendarDay(2026, 10, 30))
        #expect(!biweekly.occurs(on: CalendarDay(2026, 10, 16)))
        #expect(biweekly.occurs(on: CalendarDay(2026, 10, 30)))
        #expect(biweekly.occurs(on: CalendarDay(2026, 11, 13)))
        #expect(!biweekly.occurs(on: CalendarDay(2026, 11, 12)))
    }
}

@Suite("Money and rates")
struct MoneyTests {
    let rates = RateTable.demo

    @Test("Demo conversions are exact")
    func conversions() {
        #expect(rates.convert(.usd(100), to: .kzt) == .kzt(51_000))
        #expect(rates.convert(.kzt(51_000), to: .usd) == .usd(100))
        #expect(rates.convert(.lira(36_960), to: .kzt) == .kzt(443_520))
        #expect(rates.convert(.usd(1), to: .eur) == Money("0.86", .eur)) // 510 / 590 = 0.8644…
    }

    @Test("Banker's rounding to minor units")
    func bankersRounding() {
        #expect(Money("10.125", .usd).roundedToMinorUnits() == Money("10.12", .usd))
        #expect(Money("10.135", .usd).roundedToMinorUnits() == Money("10.14", .usd))
    }

    @Test("Floor and ceil to a step, including negatives")
    func floorCeil() {
        #expect(Money.kzt(13_333).floored(toMultipleOf: 100) == .kzt(13_300))
        #expect((Money.kzt(160_000) / 12).floored() == .kzt(13_333))
        #expect(Money("-1.5", .kzt).floored() == .kzt(-2))
        #expect(Money.kzt(-1_000).floored() == .kzt(-1_000))
        #expect(Money.kzt(600_000).ceiled(toMultipleOf: 1_000) == .kzt(600_000))
        #expect((Money.kzt(600_000) / 7).ceiled(toMultipleOf: 1_000) == .kzt(86_000))
    }

    @Test("Equal values hash equally")
    func hashing() {
        #expect(Set([Money("1.0", .kzt), Money("1", .kzt)]).count == 1)
    }

    @Test("Progress is clamped to 0…1")
    func progress() {
        let space = Space(name: "Подушка", symbol: "shield", kind: .savings, balance: .kzt(120_000), target: .kzt(1_000_000))
        #expect(space.progress == Decimal(string: "0.12"))
    }
}

@Suite("Demo data")
struct DemoDataTests {
    @Test("History is deterministic and totals exactly 360 000 ₸")
    func history() {
        let a = DemoData.snapshot(.default).history
        let b = DemoData.snapshot(.default).history
        #expect(a == b)

        let total = a.map { -$0.amount }.sum(in: .kzt)
        #expect(total == .kzt(360_000))
        #expect(a.allSatisfy { $0.day < DemoData.anchorDay && $0.day >= DemoData.anchorDay.adding(days: -30) })
    }

    @Test("Every scenario has exactly one system free Space")
    func systemFree() {
        for scenario in DemoScenario.allCases {
            let spaces = DemoData.snapshot(scenario).spaces
            #expect(spaces.filter { $0.isSystem && $0.kind == .free }.count == 1)
        }
    }
}

@Suite("Persistence")
struct SnapshotCodingTests {
    @Test("FinancialSnapshot survives a JSON round-trip")
    func roundTrip() throws {
        let snapshot = DemoData.snapshot(.default)
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(FinancialSnapshot.self, from: data)
        #expect(decoded == snapshot)
        #expect(SafeToSpendCalculator().calculate(decoded).amount == .kzt(180_000))
    }
}
