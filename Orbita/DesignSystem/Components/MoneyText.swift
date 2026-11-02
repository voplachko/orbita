import SwiftUI
import OrbitaEngine

/// The only way to show an amount of money (Docs/07_AI_CODING_RULES.md §5).
///
/// Tabular digits, numeric content transition, spoken accessibility label.
struct MoneyText: View {
    let money: Money
    var style: OrbitTextStyle = .body
    var weight: Font.Weight?
    var approximate = false
    var signed = false
    var wholeUnitsOnly = false

    var body: some View {
        Text(money.formatted(approximate: approximate, signed: signed, wholeUnitsOnly: wholeUnitsOnly))
            .orbitFont(style, weight: weight)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(style == .hero ? 0.6 : 0.8)
            .contentTransition(.numericText(value: NSDecimalNumber(decimal: money.amount).doubleValue))
            .accessibilityLabel(MoneyFormat.spoken(money, approximate: approximate))
    }
}

#Preview("MoneyText") {
    VStack(alignment: .leading, spacing: 12) {
        MoneyText(money: .kzt(180_000), style: .hero)
        MoneyText(money: .kzt(15_000), style: .sectionTitle)
        MoneyText(money: Money("12840.50", .usd), style: .body)
        MoneyText(money: .kzt(306_000), style: .secondary, approximate: true)
        MoneyText(money: .kzt(-12_000), style: .caption)
        MoneyText(money: .kzt(20_000), style: .caption, signed: true)
    }
    .padding()
}
