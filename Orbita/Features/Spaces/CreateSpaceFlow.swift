import SwiftUI
import OrbitaEngine

/// Creating a Space in ≤ 4 steps: type → name & icon → currency → goal & top-up (F01 AC9).
/// Every step has "Назад"; entered data survives going back.
struct CreateSpaceFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = Step.kind
    @State private var kind: SpaceKind = .goal
    @State private var name = ""
    @State private var symbol = SpaceKind.goal.defaultSymbol
    @State private var currency: CurrencyCode = .kzt
    @State private var goal = GoalInput()
    @State private var topUp = TopUpChoice.none
    @State private var error: SpaceError?

    private let onCreated: ((UUID) -> Void)?

    /// - Parameters:
    ///   - prefill: opens on the last step with these values (e.g. from "Хочу купить").
    ///     "Назад" still leads through every step.
    ///   - onCreated: called with the new Space id right before the flow dismisses.
    init(prefill: SpaceDraft? = nil, onCreated: ((UUID) -> Void)? = nil) {
        self.onCreated = onCreated
        guard let prefill else { return }
        var goal = GoalInput()
        goal.hasTarget = prefill.target != nil
        goal.targetText = prefill.target.map(AmountInput.text) ?? ""
        goal.hasDate = prefill.targetDate != nil
        if let day = prefill.targetDate { goal.date = day.date }
        _step = State(initialValue: .goal)
        _kind = State(initialValue: prefill.kind)
        _name = State(initialValue: prefill.name)
        _symbol = State(initialValue: prefill.symbol)
        _currency = State(initialValue: prefill.currency)
        _goal = State(initialValue: goal)
        _topUp = State(initialValue: prefill.rule == nil ? .none : .suggested)
    }

    enum Step: Int, CaseIterable {
        case kind, name, currency, goal

        var title: String {
            switch self {
            case .kind: "Тип"
            case .name: "Название"
            case .currency: "Валюта"
            case .goal: "Цель"
            }
        }
    }

    enum TopUpChoice: Hashable {
        case none, suggested
    }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .kind: kindStep
                case .name: nameStep
                case .currency: currencyStep
                case .goal: goalStep
                }
            }
            .background(.orbitBackground)
            .navigationTitle("Новый Space · \(step.rawValue + 1) из \(Step.allCases.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step == .kind {
                        Button("Отмена") { dismiss() }
                    } else {
                        Button("Назад", systemImage: "chevron.left") { go(-1) }
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
        }
    }

    // MARK: Steps

    private var kindStep: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: OrbitSpacing.s) {
                ForEach(SpaceOperations.creatableKinds, id: \.self) { option in
                    Button {
                        if kind != option {
                            kind = option
                            symbol = option.defaultSymbol
                            goal.hasTarget = option == .goal || option == .travel
                        }
                        go(1)
                    } label: {
                        HStack(spacing: OrbitSpacing.m) {
                            Image(systemName: option.defaultSymbol)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.orbitTextPrimary)
                                .frame(width: 44, height: 44)
                                .background(.orbitSurfaceSecondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                                Text(option.title)
                                    .orbitFont(.body, weight: .semibold)
                                    .foregroundStyle(.orbitTextPrimary)
                                Text(option.explanation)
                                    .orbitFont(.secondary)
                                    .foregroundStyle(.orbitTextSecondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.orbitTextSecondary)
                        }
                        .orbitCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(OrbitSpacing.screen)
        }
    }

    private var nameStep: some View {
        Form {
            Section("Название") {
                TextField(kind.title, text: $name)
                    .submitLabel(.next)
                    .onSubmit(validateNameAndContinue)
            }
            Section("Иконка") {
                SymbolGrid(selection: $symbol)
            }
            errorSection
            Section {
                Button("Далее", action: validateNameAndContinue)
                    .buttonStyle(.orbit(.primary))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .formChrome()
    }

    private var currencyStep: some View {
        Form {
            Section {
                Picker("Валюта", selection: $currency) {
                    ForEach(CurrencyCode.supported, id: \.self) { code in
                        Text("\(code.flag)  \(code.displayName) · \(MoneyFormat.symbol(code))").tag(code)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("Валюту Space нельзя поменять после создания. Переводы из ₸ пересчитываются по курсу.")
            }
            Section {
                Button("Далее") { go(1) }
                    .buttonStyle(.orbit(.primary))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .formChrome()
    }

    private var goalStep: some View {
        Form {
            GoalInputSection(goal: $goal, currency: currency)

            if let suggestion {
                Section {
                    Picker("Автопополнение", selection: $topUp) {
                        Text("Не нужно").tag(TopUpChoice.none)
                        Text("\(suggestion.perIncome.formatted()) с каждого дохода").tag(TopUpChoice.suggested)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Автопополнение")
                } footer: {
                    Text("Так вы успеете к цели: \(suggestion.incomes) \(OrbitPlural.form(suggestion.incomes, one: "доход", few: "дохода", many: "доходов")) до даты.")
                }
            }

            errorSection

            Section {
                Button("Создать Space", action: create)
                    .buttonStyle(.orbit(.primary))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .formChrome()
    }

    @ViewBuilder
    private var errorSection: some View {
        if let error {
            Section {
                Label(error.message, systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(.orbitCritical)
            }
        }
    }

    // MARK: Logic

    /// Suggested per-income amount for the goal, computed on a draft Space.
    private var suggestion: (perIncome: Money, incomes: Int)? {
        guard let target = try? goal.target(currency: currency), let day = goal.targetDay else { return nil }
        let draft = Space(name: name, symbol: symbol, kind: kind, balance: .zero(currency), target: target, targetDate: day)
        guard let plan = model.goalPlan(for: draft), let perIncome = plan.suggestedPerIncome else { return nil }
        return (perIncome, plan.incomesUntilTarget)
    }

    private func go(_ delta: Int) {
        error = nil
        guard let next = Step(rawValue: step.rawValue + delta) else { return }
        withAnimation(OrbitMotion.standard.animation(reduceMotion: reduceMotion)) { step = next }
    }

    private func validateNameAndContinue() {
        do {
            name = try SpaceOperations.validateName(name, in: model.snapshot)
            go(1)
        } catch let spaceError as SpaceError {
            error = spaceError
        } catch {}
    }

    private func create() {
        do {
            let target = try goal.target(currency: currency)
            let rule: AllocationKind? = topUp == .suggested ? suggestion.map { .fixed($0.perIncome) } : nil
            let draft = SpaceDraft(
                name: name,
                symbol: symbol,
                kind: kind,
                currency: currency,
                target: target,
                targetDate: goal.targetDay,
                rule: rule
            )
            let id = try model.createSpace(draft)
            onCreated?(id)
            dismiss()
        } catch let spaceError as SpaceError {
            error = spaceError
        } catch {}
    }
}

private extension View {
    func formChrome() -> some View {
        scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
    }
}

#Preview("Create Space") {
    CreateSpaceFlow().environment(AppModel.preview())
}
