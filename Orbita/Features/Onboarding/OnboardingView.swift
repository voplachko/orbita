import SwiftUI
import OrbitaEngine

/// First launch: three pages that explain the idea, then a choice —
/// explore the demo or start with your own numbers.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var showsSetup = false
    @State private var pendingStart: PendingStart?

    struct PendingStart {
        let input: StarterInput
        let name: String
    }

    private let pages = IntroPage.all
    private var startPage: Int { pages.count }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < startPage {
                    Button("Пропустить") { go(to: startPage) }
                        .orbitFont(.secondary, weight: .semibold)
                        .foregroundStyle(.orbitTextSecondary)
                        .frame(minHeight: OrbitSize.minTapTarget)
                }
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .frame(height: OrbitSize.minTapTarget)

            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, intro in
                    IntroPageView(page: intro)
                        .tag(index)
                }
                StartChoiceView(
                    onDemo: { model.startWithDemo() },
                    onOwnData: { showsSetup = true }
                )
                .tag(startPage)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: OrbitSpacing.m) {
                PageDots(count: pages.count + 1, current: page)
                if page < startPage {
                    Button(page == startPage - 1 ? "Начать" : "Далее") { go(to: page + 1) }
                        .buttonStyle(.orbit(.primary))
                        .accessibilityIdentifier("onboarding.next")
                }
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .padding(.bottom, OrbitSpacing.m)
            .frame(minHeight: 110, alignment: .top)
        }
        .background(.orbitBackground)
        .sheet(isPresented: $showsSetup, onDismiss: applyPendingStart) {
            OwnDataSetupView { input, name in
                pendingStart = PendingStart(input: input, name: name)
            }
        }
    }

    private func go(to index: Int) {
        withAnimation(OrbitMotion.standard.animation(reduceMotion: reduceMotion)) {
            page = min(index, startPage)
        }
    }

    private func applyPendingStart() {
        guard let pendingStart else { return }
        self.pendingStart = nil
        model.startWithOwnData(pendingStart.input, name: pendingStart.name)
    }
}

// MARK: - Intro pages

struct IntroItem: Hashable {
    let symbol: String
    let title: String

    init(_ symbol: String, _ title: String) {
        self.symbol = symbol
        self.title = title
    }
}

struct IntroPage {
    enum Extra {
        case chips([IntroItem])
        case safeToSpendPreview
        case features([IntroItem])
    }

    let art: OrbitArt
    let title: String
    let text: String
    let extra: Extra

    static let all: [IntroPage] = [
        IntroPage(
            art: .orbitWelcome,
            title: "Деньги по назначению",
            text: "Разложите деньги по Spaces: аренда, подушка, поездка, свободные. У каждого тенге своё место — и сразу видно, что уже обещано.",
            extra: .chips([IntroItem("house", "Аренда"), IntroItem("shield", "Подушка"), IntroItem("airplane", "Поездка"), IntroItem("sparkles", "Свободные")])
        ),
        IntroPage(
            art: .orbitConnected,
            title: "Сколько можно потратить",
            text: "Не баланс, а честная цифра. Safe to Spend — свободные деньги до следующего дохода за вычетом платежей, которые резерв не покрывает. Её всегда можно раскрыть и проверить.",
            extra: .safeToSpendPreview
        ),
        IntroPage(
            art: .orbitFreedom,
            title: "Будущее, вместе и в любой валюте",
            text: "Orbita считает наперёд — без магии и кредитов, обычной арифметикой.",
            extra: .features([
                IntroItem("calendar.day.timeline.left", "Timeline — деньги на 90 дней вперёд"),
                IntroItem("cart.badge.questionmark", "«Хочу купить» — сейчас, после зарплаты или накопить"),
                IntroItem("person.2", "Общие Spaces — кто сколько внёс и кто кому должен"),
                IntroItem("globe", "Поездки — бюджет в местной валюте и в тенге"),
            ])
        ),
    ]
}

private struct IntroPageView: View {
    let page: IntroPage

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                OrbitIllustration(art: page.art)
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 360)
                VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                    Text(page.title)
                        .orbitFont(.screenTitle)
                        .foregroundStyle(.orbitTextPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(page.text)
                        .orbitFont(.body)
                        .foregroundStyle(.orbitTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                extra
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .padding(.top, OrbitSpacing.xs)
        }
    }

    @ViewBuilder
    private var extra: some View {
        switch page.extra {
        case .chips(let chips):
            FlowChips(chips: chips)
        case .safeToSpendPreview:
            HStack(spacing: OrbitSpacing.s) {
                VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                    Text("Можно потратить")
                        .orbitFont(.caption)
                        .foregroundStyle(OrbitStage.textSecondary)
                    Text(Money.kzt(180_000).formatted())
                        .orbitFont(.sectionTitle)
                        .monospacedDigit()
                        .foregroundStyle(OrbitStage.textPrimary)
                }
                Spacer()
                Text("≈ \(Money.kzt(15_000).formatted()) в день")
                    .orbitFont(.secondary, weight: .semibold)
                    .foregroundStyle(OrbitStage.accent)
            }
            .padding(OrbitSpacing.m)
            .background(OrbitStage.background, in: RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous))
            .accessibilityElement(children: .combine)
        case .features(let features):
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                ForEach(features, id: \.self) { feature in
                    Label {
                        Text(feature.title)
                            .orbitFont(.secondary)
                            .foregroundStyle(.orbitTextPrimary)
                    } icon: {
                        Image(systemName: feature.symbol)
                            .foregroundStyle(.orbitTextPrimary)
                            .frame(width: 24)
                    }
                }
            }
        }
    }
}

private struct FlowChips: View {
    let chips: [IntroItem]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: OrbitSpacing.xs)], alignment: .leading, spacing: OrbitSpacing.xs) {
            ForEach(chips, id: \.self) { chip in
                Label(chip.title, systemImage: chip.symbol)
                    .orbitFont(.secondary, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                    .padding(.horizontal, OrbitSpacing.s)
                    .padding(.vertical, OrbitSpacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.orbitSurface, in: Capsule())
            }
        }
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Color.orbitChart1 : Color.orbitSeparator)
                    .frame(width: index == current ? 20 : 6, height: 6)
            }
        }
        .orbitAnimation(.standard, value: current)
        .accessibilityElement()
        .accessibilityLabel("Страница \(current + 1) из \(count)")
    }
}

// MARK: - Start choice

private struct StartChoiceView: View {
    let onDemo: () -> Void
    let onOwnData: () -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                OrbitIllustration(art: .orbitaMark, cornerRadius: OrbitRadius.card)
                    .frame(width: 88)
                VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                    Text("С чего начнём?")
                        .orbitFont(.screenTitle)
                        .foregroundStyle(.orbitTextPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Можно сначала посмотреть, как всё работает, — или сразу ввести свои цифры.")
                        .orbitFont(.body)
                        .foregroundStyle(.orbitTextSecondary)
                }

                ChoiceCard(
                    symbol: "sparkles",
                    title: "Посмотреть на примере",
                    text: "Алия, 27, Алматы: зарплата 650 000 ₸, аренда, подушка и поездка в Стамбул с друзьями. Нажимайте что угодно — это демо.",
                    isPrimary: true,
                    action: onDemo
                )
                .accessibilityIdentifier("onboarding.demo")

                ChoiceCard(
                    symbol: "pencil.and.list.clipboard",
                    title: "Ввести свои цифры",
                    text: "Две минуты: свободные деньги, зарплата и обязательные платежи. Остальное настроите потом.",
                    isPrimary: false,
                    action: onOwnData
                )

                Label("Orbita — концепт. Данные хранятся только на этом устройстве, к банку ничего не подключается.", systemImage: "lock.shield")
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .padding(.top, OrbitSpacing.l)
        }
    }
}

private struct ChoiceCard: View {
    let symbol: String
    let title: String
    let text: String
    let isPrimary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: OrbitSpacing.m) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isPrimary ? OrbitStage.accent : Color.orbitTextPrimary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
                    Text(title)
                        .orbitFont(.body, weight: .semibold)
                        .foregroundStyle(isPrimary ? OrbitStage.textPrimary : Color.orbitTextPrimary)
                    Text(text)
                        .orbitFont(.secondary)
                        .foregroundStyle(isPrimary ? OrbitStage.textSecondary : Color.orbitTextSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(isPrimary ? OrbitStage.textSecondary : Color.orbitTextSecondary)
                    .accessibilityHidden(true)
            }
            .padding(OrbitSpacing.l)
            .background(
                isPrimary ? OrbitStage.background : Color.orbitSurface,
                in: RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Own data setup

/// "Ввести свои цифры": the minimum to make Safe to Spend real.
struct OwnDataSetupView: View {
    let onDone: (StarterInput, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var freeText = ""
    @State private var hasSalary = true
    @State private var salaryText = ""
    @State private var salaryDay = 10
    @State private var obligationsText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Как к вам обращаться") {
                    TextField("Имя", text: $name)
                        .textContentType(.givenName)
                }

                Section {
                    amountRow("0", text: $freeText)
                } header: {
                    Text("Сколько денег можно тратить сейчас")
                } footer: {
                    Text("Без аренды и накоплений — только то, что свободно. Это станет вашим Space «Свободные».")
                }

                Section {
                    Toggle("Есть зарплата", isOn: $hasSalary)
                    if hasSalary {
                        amountRow("Сумма на руки", text: $salaryText)
                        Picker("Приходит", selection: $salaryDay) {
                            ForEach(1...31, id: \.self) { Text("\($0) числа").tag($0) }
                        }
                    }
                } footer: {
                    Text("Safe to Spend считается до следующей зарплаты.")
                }

                Section {
                    amountRow("0", text: $obligationsText)
                } header: {
                    Text("Обязательные платежи в месяц")
                } footer: {
                    Text("Аренда, коммуналка, подписки. С каждой зарплаты Orbita будет откладывать эту сумму в Space «Обязательства».")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Ваши цифры")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Назад") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово", action: done)
                        .disabled(hasSalary && salary == nil)
                }
            }
        }
    }

    private func amountRow(_ placeholder: String, text: Binding<String>) -> some View {
        HStack {
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .monospacedDigit()
            Text("₸").foregroundStyle(.orbitTextSecondary)
        }
    }

    private var salary: Money? {
        AmountInput.parse(salaryText, currency: .kzt).flatMap { $0.isPositive ? $0 : nil }
    }

    private func done() {
        let input = StarterInput(
            homeCurrency: .kzt,
            freeBalance: AmountInput.parse(freeText, currency: .kzt) ?? .kzt(0),
            salary: hasSalary ? salary : nil,
            salaryDay: hasSalary ? salaryDay : nil,
            monthlyObligations: AmountInput.parse(obligationsText, currency: .kzt).flatMap { $0.isPositive ? $0 : nil }
        )
        onDone(input, name)
        dismiss()
    }
}

#Preview("Onboarding") {
    OnboardingView().environment(AppModel.preview())
}

#Preview("Own data") {
    OwnDataSetupView { _, _ in }
}
