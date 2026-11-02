import SwiftUI
import OrbitaEngine

/// One option in "Хочу купить": verdict, the key numbers, an expandable calculation (F03).
struct ScenarioCard: View {
    let scenario: AffordScenario
    let result: AffordabilityResult
    let title: String
    var isRecommended = false

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .orbitFont(.body, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                Spacer(minLength: OrbitSpacing.xs)
                VerdictPill(verdict: scenario.verdict, isRecommended: isRecommended)
            }

            Text(headline)
                .orbitFont(.secondary)
                .foregroundStyle(scenario.isPossible ? Color.orbitTextPrimary : Color.orbitCritical)
                .fixedSize(horizontal: false, vertical: true)

            if scenario.verdict == .tight, let daily = scenario.newDailyLimit {
                Label {
                    Text("Придётся тратить до \(daily.formatted()) в день вместо привычных \(result.habitDailySpend.formatted())")
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .orbitFont(.caption)
                .foregroundStyle(.orbitTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            if !calculation.isEmpty {
                DisclosureGroup(isExpanded: $expanded) {
                    VStack(spacing: 0) {
                        ForEach(calculation, id: \.label) { row in
                            HStack {
                                Text(row.label)
                                    .foregroundStyle(row.isTotal ? Color.orbitTextPrimary : Color.orbitTextSecondary)
                                Spacer()
                                Text(row.value)
                                    .monospacedDigit()
                                    .foregroundStyle(.orbitTextPrimary)
                            }
                            .orbitFont(.caption, weight: row.isTotal ? .semibold : nil)
                            .padding(.vertical, OrbitSpacing.xxs)
                        }
                    }
                    .padding(.top, OrbitSpacing.xs)
                } label: {
                    Text("Расчёт")
                        .orbitFont(.caption, weight: .semibold)
                        .foregroundStyle(.orbitLink)
                }
                .tint(Color.orbitLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitCard()
        .overlay {
            if isRecommended {
                RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                    .strokeBorder(Color.orbitChart1, lineWidth: 2)
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Texts

    private var headline: String {
        if let blocker = scenario.blocker {
            switch blocker {
            case .missing(let amount):
                return "Не хватает \(amount.formatted())"
            case .belowMinimum:
                return "Лимит упадёт ниже \(result.minimumDailyLimit.formatted()) в день"
            case .noIncome:
                return "Нет подтверждённого дохода"
            }
        }
        switch scenario.kind {
        case .now, .afterNextIncome:
            let daily = scenario.newDailyLimit.map { $0.formatted() } ?? "—"
            return "Можно · лимит станет \(daily) в день"
        case .save:
            let perIncome = scenario.setAsidePerIncome?.formatted() ?? "—"
            let day = scenario.purchaseDay.map { "\($0.dayMonth) \($0.year)" } ?? "—"
            return "\(perIncome) с каждого дохода · покупка \(day)"
        }
    }

    private struct Row {
        let label: String
        let value: String
        var isTotal = false
    }

    private var calculation: [Row] {
        guard let available = scenario.available else { return [] }
        let price = result.priceInHome
        var rows: [Row] = []
        switch scenario.kind {
        case .now:
            rows.append(Row(label: "Safe to Spend сейчас", value: available.formatted()))
            rows.append(Row(label: "Покупка", value: (-price).formatted()))
        case .afterNextIncome:
            let day = scenario.purchaseDay?.dayMonth ?? ""
            rows.append(Row(label: "Свободные \(day), после распределения", value: available.formatted()))
            rows.append(Row(label: "Покупка", value: (-price).formatted()))
        case .save:
            rows.append(Row(label: "Свободные с каждого дохода", value: available.formatted()))
            if let setAside = scenario.setAsidePerIncome {
                rows.append(Row(label: "Отчисление на цель", value: (-setAside).formatted()))
            }
        }
        if let remainder = scenario.remainder {
            rows.append(Row(label: "Остаётся", value: remainder.formatted(), isTotal: true))
        }
        if let days = scenario.days, let daily = scenario.newDailyLimit {
            rows.append(Row(label: "На \(OrbitPlural.days(days)), в день", value: daily.formatted(), isTotal: true))
        }
        return rows
    }
}

private struct VerdictPill: View {
    let verdict: AffordVerdict
    let isRecommended: Bool

    var body: some View {
        Label(text, systemImage: symbol)
            .orbitFont(.caption, weight: .semibold)
            .foregroundStyle(foreground)
            .padding(.horizontal, OrbitSpacing.xs)
            .padding(.vertical, OrbitSpacing.xxs)
            .background(background, in: Capsule())
    }

    private var text: String {
        switch verdict {
        case .comfortable: isRecommended ? "Рекомендуем" : "Комфортно"
        case .tight: isRecommended ? "Рекомендуем" : "Впритык"
        case .notPossible: "Не получится"
        }
    }

    private var symbol: String {
        switch verdict {
        case .comfortable: "checkmark.circle.fill"
        case .tight: "exclamationmark.circle.fill"
        case .notPossible: "xmark.circle.fill"
        }
    }

    private var foreground: Color {
        switch verdict {
        case .comfortable: .orbitPositive
        case .tight: .orbitTextPrimary
        case .notPossible: .orbitCritical
        }
    }

    private var background: Color {
        switch verdict {
        case .comfortable: .orbitAccentSubtle
        case .tight: .orbitWarningBackground
        case .notPossible: .orbitCriticalBackground
        }
    }
}

#Preview("Scenario cards") {
    let result = AffordabilityEngine().evaluate(title: "MacBook", price: .kzt(600_000), savingMonths: 3, in: DemoData.snapshot(.default))
    ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 12) {
            ForEach(result.scenarios) { scenario in
                ScenarioCard(scenario: scenario, result: result, title: "\(scenario.kind)", isRecommended: scenario.kind == result.recommended)
            }
        }
        .padding()
    }
    .background(.orbitBackground)
}
