import SwiftUI
import OrbitaEngine

/// The signature Safe to Spend card (Docs/03_DESIGN_SYSTEM.md §1.3, F02).
/// Always an ink "stage" — in both light and dark themes.
struct HeroBalanceCard: View {
    let result: SafeToSpendResult
    var delta: StsDelta?
    var onTap: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text(result.isOverspent ? "Перерасход" : "Можно потратить")
                        .orbitFont(.secondary)
                        .foregroundStyle(result.isOverspent ? OrbitStage.critical : OrbitStage.textSecondary)
                    Spacer(minLength: OrbitSpacing.xs)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(OrbitStage.textSecondary)
                        .accessibilityHidden(true)
                }

                MoneyText(money: result.amount, style: .hero, approximate: result.isApproximate)
                    .foregroundStyle(OrbitStage.textPrimary)

                subtitle

                if let delta {
                    DeltaBadge(delta: delta, onStage: true)
                        .transition(OrbitMotion.transition(reduceMotion: reduceMotion))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(OrbitSpacing.l)
            .background {
                ZStack(alignment: .topTrailing) {
                    OrbitStage.background
                    OrbitRingsDecoration()
                        .frame(width: 180, height: 180)
                        .offset(x: 60, y: -50)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous))
        }
        .buttonStyle(.plain)
        .orbitAnimation(.emphasis, value: delta)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Дважды коснитесь, чтобы увидеть расчёт")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("hero.safeToSpend")
    }

    @ViewBuilder
    private var subtitle: some View {
        if result.isOverspent {
            HStack(spacing: OrbitSpacing.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .accessibilityHidden(true)
                Text("Не хватает \(result.shortfall.formatted()) на обязательства")
            }
            .orbitFont(.secondary)
            .foregroundStyle(OrbitStage.critical)
        } else {
            HStack(spacing: OrbitSpacing.xxs) {
                Text("≈\u{00A0}\(result.dailyLimit.formatted()) в день")
                    .foregroundStyle(OrbitStage.accent)
                    .monospacedDigit()
                Text("· \(periodText)")
                    .foregroundStyle(OrbitStage.textSecondary)
            }
            .orbitFont(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    private var periodText: String {
        if result.period.endsAtIncome {
            return "до \(result.period.end.dayMonth)"
        }
        return "до конца месяца"
    }

    private var accessibilityText: String {
        if result.isOverspent {
            return "Перерасход. Не хватает \(MoneyFormat.spoken(result.shortfall)) на обязательства"
        }
        let amount = MoneyFormat.spoken(result.amount, approximate: result.isApproximate)
        let daily = MoneyFormat.spoken(result.dailyLimit)
        return "Можно потратить \(amount). \(daily) в день, \(periodText)"
    }
}

/// Two thin tilted orbits — the brand motif drawn in code.
struct OrbitRingsDecoration: View {
    var color: Color = OrbitStage.textPrimary

    var body: some View {
        ZStack {
            Ellipse()
                .stroke(color.opacity(0.10), lineWidth: 1)
                .rotationEffect(.degrees(-24))
            Ellipse()
                .stroke(color.opacity(0.07), lineWidth: 1)
                .scaleEffect(x: 1.25, y: 0.7)
                .rotationEffect(.degrees(18))
            Circle()
                .fill(OrbitStage.accent.opacity(0.85))
                .frame(width: 10, height: 10)
                .offset(x: -62, y: 22)
        }
    }
}

#Preview("Hero · normal") {
    HeroBalanceCard(result: SafeToSpendCalculator().calculate(DemoData.snapshot(.default)))
        .padding()
}

#Preview("Hero · overspent") {
    HeroBalanceCard(result: SafeToSpendCalculator().calculate(DemoData.snapshot(.overspent)))
        .padding()
}

#Preview("Hero · delta, AX3") {
    HeroBalanceCard(
        result: SafeToSpendCalculator().calculate(DemoData.snapshot(.default)),
        delta: StsDelta(from: .kzt(180_000), to: .kzt(160_000))
    )
    .padding()
    .dynamicTypeSize(.accessibility3)
}
