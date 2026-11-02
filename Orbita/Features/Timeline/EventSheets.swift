import SwiftUI
import OrbitaEngine

// MARK: - Event detail

/// Details of a timeline event. Planned purchases can be moved or removed
/// here — the accessible alternative to dragging (F04 AC8).
struct EventDetailSheet: View {
    let event: TimelineEvent

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var newDate = Date()
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: OrbitSpacing.m) {
                        Image(systemName: event.symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(event.isIncome ? Color.orbitPositive : Color.orbitTextPrimary)
                            .frame(width: 44, height: 44)
                            .background(.orbitSurfaceSecondary, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                            Text(event.title)
                                .orbitFont(.body, weight: .semibold)
                            Text(event.subtitle)
                                .orbitFont(.secondary)
                                .foregroundStyle(.orbitTextSecondary)
                        }
                        Spacer()
                        MoneyText(money: event.signedAmount, style: .body, weight: .semibold, signed: event.isIncome)
                    }
                    .accessibilityElement(children: .combine)
                }

                details

                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.orbitCritical)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle(kindTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .onAppear { newDate = event.day.date }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var kindTitle: String {
        switch event.kind {
        case .income: "Доход"
        case .unconfirmedIncome: "Ожидаемый доход"
        case .payment: "Платёж"
        case .purchase: "Покупка"
        }
    }

    @ViewBuilder
    private var details: some View {
        switch event.kind {
        case .income(_, let lines):
            Section("Как распределится") {
                ForEach(lines, id: \.spaceID) { line in
                    if let space = model.space(line.spaceID) {
                        HStack {
                            Label(space.name, systemImage: space.symbol)
                            Spacer()
                            MoneyText(money: line.credited, style: .secondary, weight: .semibold)
                        }
                    }
                }
            }

        case .unconfirmedIncome:
            Section {
                Text("Доход не подтверждён, поэтому не входит ни в прогноз, ни в Safe to Spend. Когда деньги придут, они попадут в «Свободные».")
                    .foregroundStyle(.orbitTextSecondary)
            }

        case .payment(let payment):
            Section {
                LabeledContent("Откуда", value: model.space(payment.sourceSpaceID)?.name ?? "Свободные")
                LabeledContent("Повторяется", value: scheduleText(payment.schedule))
                if event.paidFromFree.isPositive {
                    Label("Резерва не хватит: \(event.paidFromFree.formatted()) возьмём из «Свободных»", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orbitCritical)
                }
            }

        case .purchase(let purchase):
            Section {
                DatePicker("Дата", selection: $newDate, in: dateRange, displayedComponents: .date)
                    .environment(\.timeZone, OrbitCalendar.timeZone)
                    .environment(\.locale, OrbitCalendar.locale)
                Button("Перенести на эту дату") { move(purchase) }
                    .disabled(CalendarDay(newDate, timeZone: OrbitCalendar.timeZone) == purchase.date)
            } header: {
                Text("Перенести на дату")
            } footer: {
                Text("На шкале покупку можно перетащить: удерживайте её и тяните.")
            }
            Section {
                Button("Удалить покупку", role: .destructive) { remove(purchase) }
            }
        }
    }

    private var dateRange: ClosedRange<Date> {
        model.today.date...model.today.adding(days: model.snapshot.settings.projectionHorizonDays - 1).date
    }

    private func scheduleText(_ schedule: Schedule) -> String {
        switch schedule {
        case .monthly(let day): "Каждый месяц, \(day) числа"
        case .everyNDays(let n, _): "Каждые \(OrbitPlural.days(n))"
        case .once(let day): "Один раз, \(day.dayMonth)"
        }
    }

    private func move(_ purchase: PlannedPurchase) {
        do {
            try model.movePurchase(purchase.id, to: CalendarDay(newDate, timeZone: OrbitCalendar.timeZone))
            dismiss()
        } catch let purchaseError as PurchaseError {
            error = purchaseError.message
        } catch {}
    }

    private func remove(_ purchase: PlannedPurchase) {
        do {
            try model.removePurchase(purchase.id)
            dismiss()
        } catch let purchaseError as PurchaseError {
            error = purchaseError.message
        } catch {}
    }
}

// MARK: - Add purchase

/// A one-off planned purchase from free money.
struct AddPurchaseSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amountText = ""
    @State private var date = Date()
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Что") {
                    TextField("Например, подарок маме", text: $name)
                }
                Section("Сколько") {
                    HStack {
                        TextField("0", text: $amountText)
                            .keyboardType(.decimalPad)
                            .monospacedDigit()
                        Text(MoneyFormat.symbol(model.snapshot.homeCurrency))
                            .foregroundStyle(.orbitTextSecondary)
                    }
                }
                Section {
                    DatePicker("Когда", selection: $date, in: dateRange, displayedComponents: .date)
                        .environment(\.timeZone, OrbitCalendar.timeZone)
                        .environment(\.locale, OrbitCalendar.locale)
                } footer: {
                    Text("Покупка спишется из «Свободных». Если дата до ближайшего дохода, Safe to Spend уменьшится сразу.")
                }
                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.orbitCritical)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Запланировать покупку")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить", action: add)
                }
            }
            .onAppear { date = model.today.adding(days: 7).date }
        }
    }

    private var dateRange: ClosedRange<Date> {
        model.today.date...model.today.adding(days: model.snapshot.settings.projectionHorizonDays - 1).date
    }

    private func add() {
        guard let amount = AmountInput.parse(amountText, currency: model.snapshot.homeCurrency) else {
            error = PurchaseError.nonPositiveAmount.message
            return
        }
        do {
            try model.planPurchase(name: name, amount: amount, on: CalendarDay(date, timeZone: OrbitCalendar.timeZone))
            dismiss()
        } catch let purchaseError as PurchaseError {
            error = purchaseError.message
        } catch {}
    }
}

#Preview("Event · purchase") {
    let model = AppModel.preview()
    let event = model.projection.events.first { if case .purchase = $0.kind { true } else { false } }!
    return EventDetailSheet(event: event).environment(model)
}

#Preview("Event · salary") {
    let model = AppModel.preview()
    let event = model.projection.nextIncomeEvent!
    return EventDetailSheet(event: event).environment(model)
}

#Preview("Add purchase") {
    AddPurchaseSheet().environment(AppModel.preview())
}
