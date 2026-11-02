import Foundation

/// ISO 4217 currency code. Stored as an uppercase string, e.g. "KZT".
public struct CurrencyCode: RawRepresentable, Hashable, Codable, Sendable, Comparable,
    ExpressibleByStringLiteral, CustomStringConvertible
{
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue.uppercased()
    }

    public init(_ code: String) {
        self.init(rawValue: code)
    }

    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }

    public var description: String { rawValue }

    public static func < (lhs: CurrencyCode, rhs: CurrencyCode) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Number of minor-unit digits (ISO 4217). Defaults to 2.
    public var minorUnitDigits: Int {
        Self.zeroDecimalCurrencies.contains(rawValue) ? 0 : 2
    }

    private static let zeroDecimalCurrencies: Set<String> = ["JPY", "KRW", "VND", "CLP", "ISK"]
}

extension CurrencyCode {
    public static let kzt: CurrencyCode = "KZT"
    public static let usd: CurrencyCode = "USD"
    public static let eur: CurrencyCode = "EUR"
    public static let turkishLira: CurrencyCode = "TRY"
}
