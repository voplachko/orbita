import Foundation

/// An amount of money in a single currency.
///
/// Arithmetic between different currencies is a programmer error and traps.
/// Convert explicitly with `RateTable.convert(_:to:)` first.
public struct Money: Hashable, Codable, Sendable, CustomStringConvertible {
    public var amount: Decimal
    public var currency: CurrencyCode

    public init(_ amount: Decimal, _ currency: CurrencyCode) {
        self.amount = amount
        self.currency = currency
    }

    public static func zero(_ currency: CurrencyCode) -> Money {
        Money(0, currency)
    }

    /// Exact decimal from a string literal, e.g. `Money("12.40", .usd)`.
    /// Never build fractional `Decimal` from a `Double` literal.
    public init(_ string: String, _ currency: CurrencyCode) {
        guard let value = Decimal(string: string, locale: Locale(identifier: "en_US_POSIX")) else {
            preconditionFailure("Invalid decimal string: \(string)")
        }
        self.init(value, currency)
    }

    public static func kzt(_ value: Int) -> Money { Money(Decimal(value), .kzt) }
    public static func usd(_ value: Int) -> Money { Money(Decimal(value), .usd) }
    public static func eur(_ value: Int) -> Money { Money(Decimal(value), .eur) }
    public static func lira(_ value: Int) -> Money { Money(Decimal(value), .turkishLira) }

    public var isZero: Bool { amount == 0 }
    public var isNegative: Bool { amount < 0 }
    public var isPositive: Bool { amount > 0 }

    public var description: String { "\(amount) \(currency)" }

    // MARK: Hashable — hash a normalized value so 1.0 and 1 hash equally.

    public static func == (lhs: Money, rhs: Money) -> Bool {
        lhs.currency == rhs.currency && lhs.amount == rhs.amount
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(currency)
        var normalized = amount
        NSDecimalCompact(&normalized) // strip trailing zeros: 1.0 → 1
        hasher.combine(normalized.description)
    }

    // MARK: Rounding

    /// Rounded to the currency's minor units using the given mode.
    public func roundedToMinorUnits(_ mode: NSDecimalNumber.RoundingMode = .bankers) -> Money {
        Money(amount.orbitRounded(scale: currency.minorUnitDigits, mode), currency)
    }

    /// Rounded toward negative infinity to a multiple of `step` (e.g. 1 or 100).
    public func floored(toMultipleOf step: Decimal = 1) -> Money {
        precondition(step > 0, "step must be positive")
        let quotient = (amount / step).floored()
        return Money(quotient * step, currency)
    }

    /// Rounded toward positive infinity to a multiple of `step` (e.g. 1 000).
    public func ceiled(toMultipleOf step: Decimal = 1) -> Money {
        precondition(step > 0, "step must be positive")
        let quotient = -((-(amount / step)).floored())
        return Money(quotient * step, currency)
    }
}

// MARK: - Arithmetic

extension Money {
    private static func assertSameCurrency(_ lhs: Money, _ rhs: Money) {
        precondition(
            lhs.currency == rhs.currency,
            "Currency mismatch: \(lhs.currency) vs \(rhs.currency). Convert explicitly."
        )
    }

    public static func + (lhs: Money, rhs: Money) -> Money {
        assertSameCurrency(lhs, rhs)
        return Money(lhs.amount + rhs.amount, lhs.currency)
    }

    public static func - (lhs: Money, rhs: Money) -> Money {
        assertSameCurrency(lhs, rhs)
        return Money(lhs.amount - rhs.amount, lhs.currency)
    }

    public static prefix func - (value: Money) -> Money {
        Money(-value.amount, value.currency)
    }

    public static func += (lhs: inout Money, rhs: Money) { lhs = lhs + rhs }
    public static func -= (lhs: inout Money, rhs: Money) { lhs = lhs - rhs }

    public static func * (lhs: Money, rhs: Decimal) -> Money {
        Money(lhs.amount * rhs, lhs.currency)
    }

    public static func / (lhs: Money, rhs: Decimal) -> Money {
        precondition(rhs != 0, "Division by zero")
        return Money(lhs.amount / rhs, lhs.currency)
    }

    public static func < (lhs: Money, rhs: Money) -> Bool {
        assertSameCurrency(lhs, rhs)
        return lhs.amount < rhs.amount
    }

    public static func > (lhs: Money, rhs: Money) -> Bool { rhs < lhs }
    public static func <= (lhs: Money, rhs: Money) -> Bool { !(rhs < lhs) }
    public static func >= (lhs: Money, rhs: Money) -> Bool { !(lhs < rhs) }

    public static func min(_ lhs: Money, _ rhs: Money) -> Money { lhs <= rhs ? lhs : rhs }
    public static func max(_ lhs: Money, _ rhs: Money) -> Money { lhs >= rhs ? lhs : rhs }
}

extension Sequence where Element == Money {
    /// Sum of amounts; all elements must share `currency`.
    public func sum(in currency: CurrencyCode) -> Money {
        reduce(Money.zero(currency), +)
    }
}

// MARK: - Decimal helpers

extension Decimal {
    func orbitRounded(scale: Int, _ mode: NSDecimalNumber.RoundingMode) -> Decimal {
        var input = self
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, mode)
        return result
    }

    /// Largest integer ≤ self.
    ///
    /// `NSDecimalRound(.down)` semantics for negative numbers differ between
    /// Foundation implementations, so the result is normalized explicitly.
    func floored() -> Decimal {
        var result = orbitRounded(scale: 0, .down)
        while result > self { result -= 1 }
        while result + 1 <= self { result += 1 }
        return result
    }
}
