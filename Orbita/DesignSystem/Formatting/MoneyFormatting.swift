import Foundation
import OrbitaEngine

/// Money formatting rules from Docs/03_DESIGN_SYSTEM.md §2.
///
/// - Thousands are grouped with a narrow no-break space (U+202F): `450 000 ₸`.
/// - Decimal separator is a comma (Russian UI).
/// - ₸ is shown without tiyn (rounded toward zero). Other currencies show
///   two decimals only when the amount has a fractional part.
/// - Negative values use the minus sign U+2212.
/// - Approximate values get an "≈ " prefix.
enum MoneyFormat {
    static let groupSeparator = "\u{202F}"
    static let minus = "\u{2212}"

    struct Options {
        var approximate = false
        /// Show "+" for positive values.
        var signed = false
        /// Never show minor units, even for USD/EUR (compact cards).
        var wholeUnitsOnly = false
    }

    static func string(_ money: Money, _ options: Options = Options()) -> String {
        let isNegative = money.amount < 0
        let absolute = isNegative ? -money.amount : money.amount

        let showFraction = !options.wholeUnitsOnly
            && money.currency != .kzt
            && hasFraction(absolute)
        let digits = showFraction ? 2 : 0
        let number = formatNumber(absolute, fractionDigits: digits)

        var result: String
        switch symbolPosition(money.currency) {
        case .prefix: result = symbol(money.currency) + number
        case .suffix: result = number + "\u{00A0}" + symbol(money.currency)
        }

        if isNegative && absolute != 0 {
            result = minus + result
        } else if options.signed && absolute != 0 {
            result = "+" + result
        }
        if options.approximate {
            result = "≈\u{00A0}" + result
        }
        return result
    }

    /// VoiceOver text: "сто восемьдесят тысяч тенге".
    static func spoken(_ money: Money, approximate: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.numberStyle = .spellOut
        let whole = (money.amount < 0 ? -money.amount : money.amount).wholePart
        let words = formatter.string(from: NSDecimalNumber(decimal: whole)) ?? "\(whole)"
        var parts: [String] = []
        if approximate { parts.append("примерно") }
        if money.amount < 0 { parts.append("минус") }
        parts.append(words)
        parts.append(currencyWord(money.currency))
        return parts.joined(separator: " ")
    }

    // MARK: - Private

    private enum SymbolPosition { case prefix, suffix }

    private static func symbolPosition(_ currency: CurrencyCode) -> SymbolPosition {
        currency == .usd ? .prefix : .suffix
    }

    static func symbol(_ currency: CurrencyCode) -> String {
        switch currency {
        case .kzt: "₸"
        case .usd: "$"
        case .eur: "€"
        case .turkishLira: "₺"
        default: currency.rawValue
        }
    }

    private static func currencyWord(_ currency: CurrencyCode) -> String {
        switch currency {
        case .kzt: "тенге"
        case .usd: "долларов"
        case .eur: "евро"
        case .turkishLira: "лир"
        default: currency.rawValue
        }
    }

    private static func hasFraction(_ value: Decimal) -> Bool {
        value != value.wholePart
    }

    private static func formatNumber(_ value: Decimal, fractionDigits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSize = 3
        formatter.groupingSeparator = groupSeparator
        formatter.decimalSeparator = ","
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        formatter.roundingMode = fractionDigits == 0 ? .down : .halfEven
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? "\(value)"
    }
}

extension Decimal {
    /// Integer part, rounded toward zero.
    var wholePart: Decimal {
        var input = self
        var result = Decimal()
        NSDecimalRound(&result, &input, 0, self < 0 ? .up : .down)
        return result
    }
}

extension Money {
    /// For charts only. Never use Double for money math.
    var chartValue: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }

    /// `450 000 ₸`, `$12 840,50`, `≈ 306 000 ₸`.
    func formatted(approximate: Bool = false, signed: Bool = false, wholeUnitsOnly: Bool = false) -> String {
        MoneyFormat.string(self, .init(approximate: approximate, signed: signed, wholeUnitsOnly: wholeUnitsOnly))
    }
}
