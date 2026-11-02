import SwiftUI
import OrbitaEngine

/// Profile tab: appearance, demo controls, rates.
struct ProfileView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            Form {
                Section {
                    HStack(spacing: OrbitSpacing.m) {
                        OrbitIllustration(art: .orbitaMark, cornerRadius: 14)
                            .frame(width: 56)
                        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                            Text(model.userName.isEmpty ? "Профиль" : model.userName)
                                .orbitFont(.sectionTitle)
                                .foregroundStyle(.orbitTextPrimary)
                            Text(model.usesOwnData ? "Ваши данные · на этом устройстве" : "Демо-профиль · Алматы")
                                .orbitFont(.secondary)
                                .foregroundStyle(.orbitTextSecondary)
                        }
                    }
                    .padding(.vertical, OrbitSpacing.xxs)
                }

                Section {
                    Button("Показать знакомство с Orbita") { model.replayOnboarding() }
                } footer: {
                    Text("Три экрана о том, как устроена Orbita, и выбор: демо или свои цифры.")
                }

                Section {
                    Picker("Тема", selection: $model.appearance) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.title).tag(appearance)
                        }
                    }
                    Toggle("Вибрация при запуске", isOn: $model.launchHapticsEnabled)
                } header: {
                    Text("Внешний вид")
                } footer: {
                    Text("Короткий тактильный отклик в такт анимации запуска.")
                }

                Section {
                    Picker("Сценарий", selection: scenarioBinding) {
                        ForEach(DemoScenario.allCases, id: \.self) { scenario in
                            Text(scenario.title).tag(scenario)
                        }
                    }
                    DatePicker("Сегодня", selection: todayBinding, displayedComponents: .date)
                        .environment(\.timeZone, OrbitCalendar.timeZone)
                        .environment(\.locale, OrbitCalendar.locale)
                    Button("Сбросить демо-данные", role: .destructive) {
                        model.resetDemo()
                    }
                } header: {
                    Text("Демо")
                } footer: {
                    Text(model.scenario.explanation)
                }

                Section {
                    ForEach(rateRows, id: \.code) { row in
                        LabeledContent(row.label, value: row.value)
                            .monospacedDigit()
                    }
                } header: {
                    Text("Курсы")
                } footer: {
                    Text("Демо-курсы, не рыночные данные. Выбраны для круглых сумм в демонстрации.")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Профиль")
        }
    }

    // MARK: Bindings

    private var scenarioBinding: Binding<DemoScenario> {
        Binding(get: { model.scenario }, set: { model.loadScenario($0) })
    }

    private var todayBinding: Binding<Date> {
        Binding(
            get: { model.demoToday.date },
            set: { model.setDemoToday(CalendarDay($0, timeZone: OrbitCalendar.timeZone)) }
        )
    }

    private struct RateRow {
        let code: CurrencyCode
        let label: String
        let value: String
    }

    private var rateRows: [RateRow] {
        let rates = model.snapshot.rates
        return rates.rates.keys
            .filter { $0 != rates.base }
            .sorted()
            .map { code in
                RateRow(
                    code: code,
                    label: "1 \(MoneyFormat.symbol(code))",
                    value: Money(rates.displayRate(from: code, to: rates.base), rates.base).formatted()
                )
            }
    }
}

extension DemoScenario {
    var title: String {
        switch self {
        case .default: "Алия · основной"
        case .overspent: "Перерасход"
        case .noIncome: "Без дохода"
        case .fresh: "Новый пользователь"
        case .goalReached: "Цель достигнута"
        }
    }

    var explanation: String {
        switch self {
        case .default: "Зарплата 650 000 ₸ девятого числа, аренда в резерве, общая поездка в Стамбул."
        case .overspent: "Резерва на обязательства не хватает — Safe to Spend 0 ₸."
        case .noIncome: "Доходов нет — расчёт до конца месяца."
        case .fresh: "Пустой профиль: пустые состояния экранов."
        case .goalReached: "Подушка достигла цели 1 000 000 ₸."
        }
    }
}

#Preview("Profile") {
    ProfileView().environment(AppModel.preview())
}
