import SwiftUI
import OrbitaEngine

/// A change of Safe to Spend after an action: "180 000 → 160 000 ₸".
struct StsDelta: Equatable, Sendable {
    let from: Money
    let to: Money

    var isIncrease: Bool { to.amount > from.amount }
}

struct DeltaBadge: View {
    let delta: StsDelta
    /// True on the ink Hero card.
    var onStage = false

    var body: some View {
        HStack(spacing: OrbitSpacing.xxs) {
            Image(systemName: delta.isIncrease ? "arrow.up.right" : "arrow.down.right")
                .font(.caption.weight(.bold))
                .accessibilityHidden(true)
            Text("\(delta.from.formatted()) → \(delta.to.formatted())")
                .monospacedDigit()
        }
        .orbitFont(.caption)
        .foregroundStyle(foreground)
        .padding(.horizontal, OrbitSpacing.s)
        .padding(.vertical, OrbitSpacing.xxs + 2)
        .background(background, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Изменилось с \(MoneyFormat.spoken(delta.from)) на \(MoneyFormat.spoken(delta.to))")
    }

    private var foreground: Color {
        if onStage { return delta.isIncrease ? OrbitStage.accent : OrbitStage.critical }
        return delta.isIncrease ? .orbitPositive : .orbitCritical
    }

    private var background: Color {
        if onStage { return OrbitStage.raised }
        return delta.isIncrease ? .orbitAccentSubtle : .orbitCriticalBackground
    }
}

#Preview {
    VStack(spacing: 12) {
        DeltaBadge(delta: StsDelta(from: .kzt(180_000), to: .kzt(160_000)))
        DeltaBadge(delta: StsDelta(from: .kzt(150_000), to: .kzt(180_000)))
        DeltaBadge(delta: StsDelta(from: .kzt(180_000), to: .kzt(160_000)), onStage: true)
            .padding()
            .background(OrbitStage.background)
    }
    .padding()
}
