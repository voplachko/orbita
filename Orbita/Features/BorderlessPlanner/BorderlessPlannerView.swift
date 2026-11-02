import SwiftUI
import OrbitaEngine

/// Trip budget by city, dates and style; sensitivity to the rate; travel Space (F06).
/// One screen: every change recalculates the result in place (AC3).
struct BorderlessPlannerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var destinationID = TripCostTable.destinations[0].id
    @State private var style: TripStyle = .comfort
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                    destinationPicker
                    datesCard
                    stylePicker
                    result
                }
                .padding(OrbitSpacing.screen)
            }
            .background(.orbitBackground)
            .navigationTitle("Поездка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onAppear(perform: load)
        }
    }

    // MARK: Inputs

    private var destination: TripDestination {
        TripCostTable.destination(destinationID) ?? TripCostTable.destinations[0]
    }

    private var destinationPicker: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Куда")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitSpacing.s) {
                    ForEach(TripCostTable.destinations) { option in
                        Button {
                            destinationID = option.id
                        } label: {
                            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                                Text(option.flag).font(.title2)
                                Text(option.city)
                                    .orbitFont(.body, weight: .semibold)
                                Text("\(option.country) · \(option.currency.rawValue)")
                                    .orbitFont(.caption)
                                    .foregroundStyle(destinationID == option.id ? OrbitStage.textSecondary : Color.orbitTextSecondary)
                            }
                            .foregroundStyle(destinationID == option.id ? OrbitStage.textPrimary : Color.orbitTextPrimary)
                            .frame(width: 128, alignment: .leading)
                            .padding(OrbitSpacing.m)
                            .background(
                                destinationID == option.id ? OrbitStage.background : Color.orbitSurface,
                                in: RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(destinationID == option.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, OrbitSpacing.screen)
            }
            .padding(.horizontal, -OrbitSpacing.screen)
        }
    }

    private var datesCard: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Когда")
            VStack(spacing: OrbitSpacing.xs) {
                DatePicker("Начало", selection: $startDate, in: model.today.date..., displayedComponents: .date)
                Divider().overlay(Color.orbitSeparator)
                DatePicker("Конец", selection: $endDate, in: startDate..., displayedComponents: .date)
            }
            .environment(\.timeZone, OrbitCalendar.timeZone)
            .environment(\.locale, OrbitCalendar.locale)
            .orbitFont(.body)
            .orbitCard()
            .onChange(of: startDate) { _, newValue in
                if endDate < newValue { endDate = newValue }
            }
        }
    }

    private var stylePicker: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Стиль")
            Picker("Стиль поездки", selection: $style) {
                ForEach(TripStyle.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: Result

    private var budgetResult: Result<TripBudget, TripError> {
        do {
            let budget = try TripPlanner.budget(
                for: destination,
                style: style,
                start: CalendarDay(startDate, timeZone: OrbitCalendar.timeZone),
                end: CalendarDay(endDate, timeZone: OrbitCalendar.timeZone),
                in: model.snapshot
            )
            return .success(budget)
        } catch let tripError as TripError {
            return .failure(tripError)
        } catch {
            return .failure(.unsupportedCurrency)
        }
    }

    @ViewBuilder
    private var result: some View {
        switch budgetResult {
        case .failure(let tripError):
            InlineBanner(kind: .critical, title: tripError.message)
        case .success(let budget):
            TripResultCard(budget: budget)
            if let perIncome = budget.perIncome, let inHome = budget.perIncomeInHome {
                InlineBanner(
                    kind: .info,
                    title: "≈ \(inHome.formatted()) с каждой из \(budget.incomesBefore) зарплат",
                    message: "Это \(perIncome.formatted()) по демо-курсу. Откладывать начнём с ближайшего дохода — Safe to Spend сегодня не изменится."
                )
            } else {
                InlineBanner(kind: .warning, title: "До поездки нет подтверждённых доходов", message: "Space создастся без автопополнения — пополняйте его вручную.")
            }
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .orbitFont(.secondary)
                    .foregroundStyle(.orbitCritical)
            }
            Button("Создать Space «\(spaceName(for: budget))»") { create(budget) }
                .buttonStyle(.orbit(.primary))
            Text("Без перелёта · примерная оценка · демо-курс. Orbita не прогнозирует курс и не советует, когда менять валюту.")
                .orbitFont(.caption)
                .foregroundStyle(.orbitTextSecondary)
        }
    }

    // MARK: Logic

    private func load() {
        guard !loaded else { return }
        loaded = true
        startDate = model.today.adding(days: 100).date
        endDate = model.today.adding(days: 105).date
    }

    private func spaceName(for budget: TripBudget) -> String {
        TripPlanner.suggestedName(for: budget, monthName: budget.start.monthName, in: model.snapshot)
    }

    private func create(_ budget: TripBudget) {
        do {
            try model.createTravelSpace(budget, name: spaceName(for: budget))
            model.selectedTab = .spaces
            dismiss()
        } catch let spaceError as SpaceError {
            error = spaceError.message
        } catch {}
    }
}

/// Ink card: total in local currency, ≈ home, breakdown, ±5% range.
private struct TripResultCard: View {
    let budget: TripBudget

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.m) {
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text("\(budget.destination.flag) \(budget.destination.city) · \(OrbitPlural.days(budget.days)), \(budget.style.title.lowercased())")
                    .orbitFont(.secondary)
                    .foregroundStyle(OrbitStage.textSecondary)
                MoneyText(money: budget.total, style: .hero)
                    .foregroundStyle(OrbitStage.textPrimary)
                MoneyText(money: budget.totalInHome, style: .body, weight: .semibold, approximate: true)
                    .foregroundStyle(OrbitStage.accent)
            }

            VStack(spacing: OrbitSpacing.xs) {
                ForEach(budget.lines) { line in
                    HStack {
                        Label(line.category.title(nights: budget.nights, days: budget.days), systemImage: line.category.symbol)
                            .foregroundStyle(OrbitStage.textSecondary)
                        Spacer()
                        MoneyText(money: line.amount, style: .secondary)
                            .foregroundStyle(OrbitStage.textPrimary)
                    }
                    .orbitFont(.secondary)
                }
            }

            Rectangle().fill(OrbitStage.line).frame(height: 1)

            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text("Если курс изменится на ±5%")
                    .orbitFont(.caption)
                    .foregroundStyle(OrbitStage.textSecondary)
                Text("\(budget.low.formatted()) – \(budget.high.formatted())")
                    .orbitFont(.body, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(OrbitStage.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(OrbitSpacing.l)
        .background(OrbitStage.background, in: RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Texts

extension TripStyle {
    var title: String {
        switch self {
        case .economy: "Эконом"
        case .comfort: "Комфорт"
        case .premium: "Премиум"
        }
    }
}

extension TripCategory {
    func title(nights: Int, days: Int) -> String {
        switch self {
        case .accommodation: "Жильё · \(nights) \(OrbitPlural.form(nights, one: "ночь", few: "ночи", many: "ночей"))"
        case .food: "Еда"
        case .transport: "Транспорт"
        case .activities: "Развлечения"
        case .buffer: "Запас 10%"
        }
    }

    var symbol: String {
        switch self {
        case .accommodation: "bed.double"
        case .food: "fork.knife"
        case .transport: "tram"
        case .activities: "ticket"
        case .buffer: "shield"
        }
    }
}

extension TripError {
    var message: String {
        switch self {
        case .startInPast: "Дата начала уже прошла."
        case .endBeforeStart: "Конец поездки раньше начала."
        case .tooLong(let maxDays): "Поездка длиннее \(maxDays) дней — сократите даты."
        case .unsupportedCurrency: "Для этого направления нет курса."
        }
    }
}

extension CalendarDay {
    /// "февраль" (nominative)
    var monthName: String {
        var style = Date.FormatStyle().month(.wide)
        style.locale = OrbitCalendar.locale
        style.timeZone = OrbitCalendar.timeZone
        // Standalone month names come from the calendar, not from day+month patterns.
        let symbols = OrbitCalendar.calendar.standaloneMonthSymbols
        return symbols.indices.contains(month - 1) ? symbols[month - 1] : date.formatted(style)
    }
}

#Preview("Planner") {
    BorderlessPlannerView().environment(AppModel.preview())
}
