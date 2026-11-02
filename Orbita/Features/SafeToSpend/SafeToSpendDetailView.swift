import SwiftUI
import OrbitaEngine

/// The explained calculation behind the Hero card (F02, Docs/04_SCREEN_MAP.md §3).
struct SafeToSpendDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var result: SafeToSpendResult { model.safeToSpend }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                    summary
                    receipt
                    notes
                    reserved
                }
                .padding(.horizontal, OrbitSpacing.screen)
                .padding(.bottom, OrbitSpacing.xl)
            }
            .background(.orbitBackground)
            .navigationTitle("Safe to Spend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Sections

    private var summary: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
            MoneyText(money: result.amount, style: .hero, approximate: result.isApproximate)
                .foregroundStyle(result.isOverspent ? Color.orbitCritical : Color.orbitTextPrimary)
            Text(explanation)
                .orbitFont(.secondary)
                .foregroundStyle(.orbitTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, OrbitSpacing.m)
    }

    private var explanation: String {
        if result.isOverspent {
            return "Свободных денег не хватает, чтобы покрыть платежи до \(result.period.end.dayMonth). Переведите недостающую сумму в «Свободные» или в резерв."
        }
        let until = result.period.endsAtIncome
            ? "до \(result.period.end.dayMonth)"
            : "до конца месяца"
        return "По текущему плану эта сумма не зарезервирована под обязательства и накопления. Её можно потратить \(until)."
    }

    private var receipt: some View {
        let lines = result.breakdown.filter { !isNote($0) }
        return VStack(spacing: 0) {
            ForEach(lines) { line in
                if line.kind == .safeToSpend {
                    Divider().overlay(Color.orbitSeparator)
                        .padding(.vertical, OrbitSpacing.xxs)
                }
                BreakdownRow(line: line)
            }
            if result.isApproximate {
                Text(rateNote)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, OrbitSpacing.xs)
            }
        }
        .orbitCard()
        .accessibilityIdentifier("sts.receipt")
    }

    @ViewBuilder
    private var notes: some View {
        let unconfirmed = result.breakdown.filter(isNote)
        ForEach(unconfirmed) { line in
            if case let .unconfirmedIncomeNotCounted(_, name, day) = line.kind {
                InlineBanner(
                    kind: .info,
                    title: "\(name) \(line.amount.formatted()) не учтён",
                    message: "Ожидается \(day.dayMonth). Безопасная сумма вырастет, когда доход подтвердится."
                )
            }
        }
    }

    private var reserved: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Что не входит и почему")
            if result.reserved.isEmpty {
                Text("Все деньги свободные — ничего не зарезервировано.")
                    .orbitFont(.secondary)
                    .foregroundStyle(.orbitTextSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(result.reserved.enumerated()), id: \.element.space.id) { index, item in
                        if index > 0 {
                            Divider().overlay(Color.orbitSeparator)
                        }
                        ReservedRow(item: item, periodEnd: result.period.end)
                    }
                }
                .orbitCard()
            }
        }
    }

    // MARK: Helpers

    private func isNote(_ line: BreakdownLine) -> Bool {
        if case .unconfirmedIncomeNotCounted = line.kind { return true }
        return false
    }

    private var rateNote: String {
        let rates = model.snapshot.rates
        let label = rates.isDemo ? "Демо-курс" : "Курс"
        return "≈ — пересчитано в ₸. \(label) на \(rates.asOf.dayMonth)."
    }
}

private struct ReservedRow: View {
    let item: ReservedSpace
    let periodEnd: CalendarDay

    var body: some View {
        HStack(spacing: OrbitSpacing.s) {
            Image(systemName: item.space.symbol)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.orbitTextPrimary)
                .frame(width: 32, height: 32)
                .background(.orbitSurfaceSecondary, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(item.space.name)
                    .orbitFont(.body)
                    .foregroundStyle(.orbitTextPrimary)
                Text(reason)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            Spacer(minLength: OrbitSpacing.xs)
            MoneyText(money: item.amountInHome, style: .secondary, weight: .semibold, approximate: item.isApproximate)
                .foregroundStyle(.orbitTextPrimary)
        }
        .padding(.vertical, OrbitSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var reason: String {
        switch item.space.kind {
        case .obligations:
            if item.paymentsCoveredInPeriod > 0 {
                return "Покрывает \(OrbitPlural.payments(item.paymentsCoveredInPeriod)) до \(periodEnd.dayMonth)"
            }
            return "Резерв под обязательства"
        case .savings: return "Накопления"
        case .goal: return "Цель"
        case .travel: return item.space.isShared ? "Общая поездка" : "Поездка"
        case .free: return "Свободные"
        }
    }
}

#Preview("Detail · default") {
    SafeToSpendDetailView().environment(AppModel.preview(.default))
}

#Preview("Detail · overspent") {
    SafeToSpendDetailView().environment(AppModel.preview(.overspent))
}
