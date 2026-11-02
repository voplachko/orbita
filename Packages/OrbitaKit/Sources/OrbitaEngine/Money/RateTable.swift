import Foundation

/// Exchange rates expressed as "1 unit of currency = N units of `base`".
///
/// Cross rates go through `base`. Converted amounts are rounded with banker's
/// rounding to the target currency's minor units (Docs/05_MOCK_ENGINE.md §3).
public struct RateTable: Hashable, Codable, Sendable {
    public var base: CurrencyCode
    public var rates: [CurrencyCode: Decimal]
    public var asOf: CalendarDay
    /// Demo rates are not market data; UI must label them as such.
    public var isDemo: Bool

    public init(base: CurrencyCode, rates: [CurrencyCode: Decimal], asOf: CalendarDay, isDemo: Bool) {
        self.base = base
        var rates = rates
        rates[base] = 1
        self.rates = rates
        self.asOf = asOf
        self.isDemo = isDemo
    }

    public func supports(_ currency: CurrencyCode) -> Bool {
        rates[currency] != nil
    }

    /// Units of `base` per one unit of `currency`.
    public func rate(of currency: CurrencyCode) -> Decimal {
        guard let rate = rates[currency] else {
            preconditionFailure("No rate for \(currency)")
        }
        return rate
    }

    public func convert(_ money: Money, to target: CurrencyCode) -> Money {
        if money.currency == target { return money }
        let inBase = money.amount * rate(of: money.currency)
        let converted = inBase / rate(of: target)
        return Money(converted, target).roundedToMinorUnits(.bankers)
    }

    /// The rate shown to users: 1 `from` = N `to`.
    public func displayRate(from: CurrencyCode, to: CurrencyCode) -> Decimal {
        rate(of: from) / rate(of: to)
    }
}

extension RateTable {
    /// Fixed demo rates. NOT market data — chosen for round demo numbers.
    public static let demo = RateTable(
        base: .kzt,
        rates: [
            .usd: 510,
            .eur: 590,
            .turkishLira: 12,
        ],
        asOf: CalendarDay(2026, 10, 28),
        isDemo: true
    )
}
