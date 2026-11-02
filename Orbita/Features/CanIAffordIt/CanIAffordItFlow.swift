import SwiftUI
import OrbitaEngine

/// "Хочу купить": input → three scenarios → goal, purchase now or on a date (F03).
struct CanIAffordItFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var title: String
    @State private var amountText: String
    @State private var currency: CurrencyCode
    @State private var months = 3
    @State private var result: AffordabilityResult?
    @State private var showsGoal = false
    @State private var goalCreated = false
    @State private var showsPlanDate = false
    @State private var plannedDay: CalendarDay?
    @State private var warningCount = 0
    @State private var error: String?
    @FocusState private var amountFocused: Bool

    init(title: String = "", amount: Money? = nil) {
        _title = State(initialValue: title)
        _amountText = State(initialValue: amount.map(AmountInput.text) ?? "")
        _currency = State(initialValue: amount?.currency ?? .kzt)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    resultView(result)
                } else {
                    inputView
                }
            }
            .background(.orbitBackground)
            .navigationTitle("Хочу купить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if result == nil {
                        Button("Закрыть") { dismiss() }
                    } else {
                        Button("Изменить", systemImage: "chevron.left") { result = nil }
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
            .sheet(isPresented: $showsGoal, onDismiss: goalSheetDismissed) {
                CreateSpaceFlow(prefill: goalDraft) { _ in goalCreated = true }
            }
            .sheet(isPresented: $showsPlanDate, onDismiss: planDateDismissed) {
                PlanDateSheet(title: purchaseName, price: result?.priceInHome) { day in
                    plannedDay = day
                }
            }
        }
        .sensoryFeedback(.warning, trigger: warningCount)
    }

    // MARK: Input

    private var price: Money? {
        AmountInput.parse(amountText, currency: currency).flatMap { $0.isPositive ? $0 : nil }
    }

    private var purchaseName: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Покупка" : trimmed
    }

    private var inputView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                Text("Посмотрим, что будет, если купить сейчас, после дохода или накопить.")
                    .orbitFont(.body)
                    .foregroundStyle(.orbitTextSecondary)

                VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
                    Text("Что покупаем")
                        .orbitFont(.caption)
                        .foregroundStyle(.orbitTextSecondary)
                    TextField("Например, MacBook", text: $title)
                        .accessibilityIdentifier("afford.title")
                        .orbitFont(.body)
                        .padding(OrbitSpacing.m)
                        .background(.orbitSurface, in: RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous))
                        .submitLabel(.next)
                        .onSubmit { amountFocused = true }
                }

                AmountField(title: "Сколько стоит", text: $amountText, currency: currency, focused: $amountFocused, identifier: "afford.amount")

                Picker("Валюта", selection: $currency) {
                    ForEach(CurrencyCode.supported, id: \.self) { code in
                        Text("\(code.flag) \(code.rawValue)").tag(code)
                    }
                }
                .pickerStyle(.segmented)

                Button("Рассчитать", action: calculate)
                    .buttonStyle(.orbit(.primary))
                    .disabled(price == nil)
            }
            .padding(OrbitSpacing.screen)
        }
    }

    // MARK: Result

    private func resultView(_ result: AffordabilityResult) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                header(result)

                ForEach(result.scenarios) { scenario in
                    ScenarioCard(
                        scenario: scenario,
                        result: result,
                        title: title(for: scenario),
                        isRecommended: scenario.kind == result.recommended
                    )
                    if case .save = scenario.kind {
                        termPicker
                    }
                }

                if let day = result.scenario(.save(months: months))?.firstNegativeDayAtHabit,
                   result.scenario(.save(months: months))?.isPossible == true {
                    InlineBanner(
                        kind: .warning,
                        title: "Если тратить как обычно, \(day.dayMonth) свободные деньги закончатся",
                        message: "План с целью требует держаться дневного лимита."
                    )
                }

                if let error {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitCritical)
                }

                actions(result)

                Text("Orbita никогда не предлагает брать деньги из накоплений, обязательств или в кредит.")
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            .padding(OrbitSpacing.screen)
        }
        .onChange(of: months) { _, _ in recalculate() }
    }

    private func header(_ result: AffordabilityResult) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
            Text(purchaseName)
                .orbitFont(.screenTitle)
                .foregroundStyle(.orbitTextPrimary)
            HStack(spacing: OrbitSpacing.xs) {
                MoneyText(money: result.price, style: .sectionTitle)
                    .foregroundStyle(.orbitTextPrimary)
                if result.isApproximate {
                    MoneyText(money: result.priceInHome, style: .secondary, approximate: true)
                        .foregroundStyle(.orbitTextSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var termPicker: some View {
        Picker("Срок накопления", selection: $months) {
            ForEach(AffordabilityEngine.savingTerms, id: \.self) { term in
                Text("\(term) мес.").tag(term)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel("Срок накопления в месяцах")
    }

    @ViewBuilder
    private func actions(_ result: AffordabilityResult) -> some View {
        let canSave = result.scenario(.save(months: months))?.isPossible == true
        let canBuyNow = result.scenario(.now)?.isPossible == true
        VStack(spacing: OrbitSpacing.s) {
            if canBuyNow && result.recommended == .now {
                Button("Купить сейчас") { planPurchase(on: model.today) }
                    .buttonStyle(.orbit(.primary))
            }
            if canSave {
                Button("Создать цель «\(purchaseName)»") { showsGoal = true }
                    .buttonStyle(.orbit(result.recommended == .now ? .secondary : .primary))
            }
            if canBuyNow && result.recommended != .now {
                Button("Купить сейчас") { planPurchase(on: model.today) }
                    .buttonStyle(.orbit(.secondary))
            }
            Button("Запланировать на дату") { showsPlanDate = true }
                .buttonStyle(.orbit(.ghost))
        }
    }

    private func title(for scenario: AffordScenario) -> String {
        switch scenario.kind {
        case .now:
            return "Сейчас"
        case .afterNextIncome:
            guard let next = model.safeToSpend.period.nextIncome else { return "После дохода" }
            let income = next.income.name.lowercased() == "зарплата" ? "зарплаты" : "дохода «\(next.income.name)»"
            return "После \(income) \(next.day.dayMonth)"
        case .save(let months):
            return "Накопить за \(months) \(OrbitPlural.form(months, one: "месяц", few: "месяца", many: "месяцев"))"
        }
    }

    // MARK: Logic

    private var goalDraft: SpaceDraft? {
        guard let result else { return nil }
        return AffordabilityEngine().goalDraft(for: result, months: months)
    }

    private func calculate() {
        guard price != nil else { return }
        amountFocused = false
        error = nil
        recalculate()
    }

    private func recalculate() {
        guard let price else { return }
        let next = model.affordability(title: purchaseName, price: price, savingMonths: months)
        withAnimation(OrbitMotion.standard.animation(reduceMotion: reduceMotion)) { result = next }
        if next.recommended == nil { warningCount += 1 }
    }

    private func planDateDismissed() {
        guard let day = plannedDay else { return }
        plannedDay = nil
        planPurchase(on: day)
    }

    private func goalSheetDismissed() {
        guard goalCreated else { return }
        model.selectedTab = .spaces
        dismiss()
    }

    private func planPurchase(on day: CalendarDay) {
        guard let price = result?.priceInHome else { return }
        do {
            try model.planPurchase(name: purchaseName, amount: price, on: day)
            model.selectedTab = day == model.today ? .home : .timeline
            dismiss()
        } catch let purchaseError as PurchaseError {
            error = purchaseError.message
        } catch {}
    }
}

/// Choose a date for a planned purchase within the forecast horizon.
private struct PlanDateSheet: View {
    let title: String
    let price: Money?
    let onPlan: (CalendarDay) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                if let price {
                    HStack {
                        Text(title)
                        Spacer()
                        MoneyText(money: price, style: .body, weight: .semibold)
                    }
                    .foregroundStyle(.orbitTextPrimary)
                    .orbitCard()
                }
                DatePicker("Дата покупки", selection: $date, in: range, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.timeZone, OrbitCalendar.timeZone)
                    .environment(\.locale, OrbitCalendar.locale)
                Spacer()
                Button("Запланировать") {
                    onPlan(CalendarDay(date, timeZone: OrbitCalendar.timeZone))
                    dismiss()
                }
                .buttonStyle(.orbit(.primary))
            }
            .padding(OrbitSpacing.screen)
            .background(.orbitBackground)
            .navigationTitle("Когда покупаем")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
            .onAppear { date = model.today.adding(days: 1).date }
        }
        .presentationDetents([.large])
    }

    private var range: ClosedRange<Date> {
        let first = model.today.date
        let last = model.today.adding(days: model.snapshot.settings.projectionHorizonDays - 1).date
        return first...last
    }
}

extension PurchaseError {
    var message: String {
        switch self {
        case .emptyName: "Введите название покупки."
        case .nonPositiveAmount: "Введите сумму больше нуля."
        case .dateInPast: "Дата уже прошла."
        case .dateBeyondHorizon: "Можно запланировать не дальше чем на 90 дней."
        case .purchaseNotFound: "Покупка не найдена."
        }
    }
}

#Preview("Afford · input") {
    CanIAffordItFlow().environment(AppModel.preview())
}

#Preview("Afford · MacBook") {
    CanIAffordItFlow(title: "MacBook", amount: .kzt(600_000)).environment(AppModel.preview())
}
