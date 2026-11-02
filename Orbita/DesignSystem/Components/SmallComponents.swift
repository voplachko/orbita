import SwiftUI
import OrbitaEngine

// MARK: - GoalProgressRing

struct GoalProgressRing: View {
    let progress: Decimal
    var size: CGFloat = 56
    /// On the ink stage the track and fill colors invert.
    var onStage = false

    private var fraction: Double {
        min(max(NSDecimalNumber(decimal: progress).doubleValue, 0), 1)
    }

    var body: some View {
        let lineWidth = max(3, size / 10)
        ZStack {
            Circle()
                .stroke(onStage ? OrbitStage.line : Color.orbitSurfaceSecondary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    onStage ? OrbitStage.accent : Color.orbitChart1,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("Прогресс \(Int(fraction * 100)) процентов")
    }
}

// MARK: - InlineBanner

struct InlineBanner: View {
    enum Kind { case info, warning, critical }

    let kind: Kind
    let title: String
    var message: String?
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: OrbitSpacing.s) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(iconColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(title)
                    .orbitFont(.secondary, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                if let message {
                    Text(message)
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitTextSecondary)
                }
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .buttonStyle(.orbit(.ghost, fullWidth: false))
                        .padding(.leading, -OrbitSpacing.l)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(OrbitSpacing.m)
        .background(background, in: RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch kind {
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.circle.fill"
        case .critical: "exclamationmark.triangle.fill"
        }
    }

    private var iconColor: Color {
        switch kind {
        case .info: .orbitLink
        case .warning: .orbitTextPrimary
        case .critical: .orbitCritical
        }
    }

    private var background: Color {
        switch kind {
        case .info: .orbitSurfaceSecondary
        case .warning: .orbitWarningBackground
        case .critical: .orbitCriticalBackground
        }
    }
}

// MARK: - EmptyStateView

struct EmptyStateView: View {
    let art: OrbitArt
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: OrbitSpacing.l) {
            OrbitIllustration(art: art)
                .frame(width: 160)
            VStack(spacing: OrbitSpacing.xs) {
                Text(title)
                    .orbitFont(.sectionTitle)
                    .foregroundStyle(.orbitTextPrimary)
                Text(message)
                    .orbitFont(.body)
                    .foregroundStyle(.orbitTextSecondary)
            }
            .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.orbit(.primary))
            }
        }
        .padding(OrbitSpacing.screen)
        .frame(maxWidth: 420)
    }
}

// MARK: - SectionHeader

struct SectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .orbitFont(.sectionTitle)
                .foregroundStyle(.orbitTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .orbitFont(.secondary)
                    .foregroundStyle(.orbitLink)
                    .frame(minHeight: OrbitSize.minTapTarget)
            }
        }
    }
}

// MARK: - BreakdownRow

/// One line of the Safe to Spend "receipt".
struct BreakdownRow: View {
    let line: BreakdownLine

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: OrbitSpacing.s) {
            Text(title)
                .orbitFont(line.sign == .total ? .body : .secondary, weight: line.sign == .total ? .semibold : nil)
                .foregroundStyle(line.sign == .note ? Color.orbitTextSecondary : Color.orbitTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            MoneyText(
                money: line.amount,
                style: line.sign == .total ? .body : .secondary,
                weight: line.sign == .total ? .semibold : nil,
                approximate: line.isApproximate
            )
            .foregroundStyle(amountColor)
        }
        .padding(.vertical, OrbitSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var amountColor: Color {
        switch line.kind {
        case .shortfall: .orbitCritical
        default: line.sign == .note ? .orbitTextSecondary : .orbitTextPrimary
        }
    }

    private var title: String {
        let sign = line.sign == .minus ? "− " : ""
        switch line.kind {
        case .freeBalance:
            return "Свободные деньги"
        case .uncoveredPayments(let until):
            return sign + "Платежи до \(until.dayMonth), не покрытые резервом"
        case .plannedPurchase(_, let name, let day):
            return sign + "\(name), \(day.dayMonth)"
        case .noPlannedPurchases:
            return sign + "Запланированные покупки"
        case .safeToSpend:
            return "Можно потратить"
        case .shortfall:
            return "Не хватает на обязательства"
        case .dailyLimit(let days):
            return "В день · \(OrbitPlural.days(days))"
        case .unconfirmedIncomeNotCounted(_, let name, let day):
            return "\(name), \(day.dayMonth) — не учтён, пока не подтверждён"
        }
    }
}

#Preview("Small components") {
    ScrollView(.vertical, showsIndicators: false) {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Spaces", actionTitle: "Все") {}
            HStack {
                GoalProgressRing(progress: Decimal(string: "0.58")!, size: 56)
                GoalProgressRing(progress: Decimal(string: "0.12")!, size: 56, onStage: true)
                    .padding(8)
                    .background(OrbitStage.background)
            }
            InlineBanner(kind: .info, title: "Добавьте доход", message: "Для точного расчёта", actionTitle: "Добавить") {}
            InlineBanner(kind: .warning, title: "26 ноября свободные деньги закончатся")
            InlineBanner(kind: .critical, title: "Не хватает 30 000 ₸ на обязательства")
            ForEach(SafeToSpendCalculator().calculate(DemoData.snapshot(.default)).breakdown) { line in
                BreakdownRow(line: line)
            }
            EmptyStateView(art: .emptySpaces, title: "Создайте первый Space", message: "Разложите деньги по назначению", actionTitle: "Создать") {}
        }
        .padding()
    }
    .background(.orbitBackground)
}
