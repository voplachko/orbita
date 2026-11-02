import SwiftUI
import OrbitaEngine

// MARK: - Edit

/// Name, icon, target and date. Kind and currency don't change (F01).
struct EditSpaceSheet: View {
    let spaceID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var symbol = "star"
    @State private var goal = GoalInput()
    @State private var error: SpaceError?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") {
                    TextField("Название", text: $name)
                }
                Section("Иконка") {
                    SymbolGrid(selection: $symbol)
                }
                if let space = model.space(spaceID) {
                    GoalInputSection(goal: $goal, currency: space.currency)
                }
                if let error {
                    Section {
                        Label(error.message, systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.orbitCritical)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Изменить Space")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded, let space = model.space(spaceID) else { return }
        loaded = true
        name = space.name
        symbol = space.symbol
        goal = GoalInput(space: space, today: model.today)
    }

    private func save() {
        guard let space = model.space(spaceID) else { return dismiss() }
        do {
            let target = try goal.target(currency: space.currency)
            try model.updateSpace(spaceID, name: name, symbol: symbol, target: target, targetDate: goal.targetDay)
            dismiss()
        } catch let spaceError as SpaceError {
            error = spaceError
        } catch {}
    }
}

// MARK: - Delete

/// Deleting asks where the remaining money goes (F01 AC3).
struct DeleteSpaceSheet: View {
    let spaceID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var destinationID: UUID?
    @State private var error: SpaceError?

    var body: some View {
        NavigationStack {
            Form {
                if let space = model.space(spaceID) {
                    Section {
                        Text("«\(space.name)» будет удалён вместе с правилом автопополнения. Платежи из него перейдут в выбранный Space.")
                    }
                    if !space.balance.isZero {
                        Section {
                            Picker("Перенести \(space.balance.formatted()) в", selection: $destinationID) {
                                ForEach(model.spaces.filter { $0.id != spaceID }) { other in
                                    SpacePickerLabel(space: other).tag(Optional(other.id))
                                }
                            }
                            .pickerStyle(.inline)
                        } header: {
                            Text("Куда перенести остаток")
                        }
                    }
                    if let error {
                        Section {
                            Label(error.message, systemImage: "exclamationmark.circle.fill")
                                .foregroundStyle(.orbitCritical)
                        }
                    }
                    Section {
                        Button("Удалить Space", role: .destructive, action: delete)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Удалить Space")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
            .onAppear {
                if destinationID == nil {
                    destinationID = model.snapshot.systemFreeSpace.id
                }
            }
        }
    }

    private func delete() {
        do {
            let hasMoney = !(model.space(spaceID)?.balance.isZero ?? true)
            try model.deleteSpace(spaceID, moveRemainderTo: hasMoney ? destinationID : nil)
            dismiss()
        } catch let spaceError as SpaceError {
            error = spaceError
        } catch {}
    }
}

// MARK: - Rule editor

/// Auto top-up of one Space from every confirmed income.
struct RuleEditorSheet: View {
    let spaceID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .fixed
    @State private var amountText = ""
    @State private var error: SpaceError?
    @State private var loaded = false

    enum Mode: String, CaseIterable, Identifiable {
        case fixed, topUp, percent
        var id: Self { self }
        var title: String {
            switch self {
            case .fixed: "Сумма"
            case .topUp: "До остатка"
            case .percent: "Процент"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let space = model.space(spaceID) {
                    Section {
                        Picker("Тип", selection: $mode) {
                            ForEach(Mode.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                    }

                    Section {
                        HStack {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                            Text(mode == .percent ? "%" : MoneyFormat.symbol(space.currency))
                                .foregroundStyle(.orbitTextSecondary)
                        }
                    } header: {
                        Text(header)
                    } footer: {
                        Text(footer(space))
                    }

                    if mode == .fixed, let suggestion = model.goalPlan(for: space)?.suggestedPerIncome {
                        Section {
                            Button("Подставить \(suggestion.formatted()) — чтобы успеть к цели") {
                                amountText = AmountInput.text(suggestion)
                            }
                        }
                    }

                    if let error {
                        Section {
                            Label(error.message, systemImage: "exclamationmark.circle.fill")
                                .foregroundStyle(.orbitCritical)
                        }
                    }

                    if model.rule(for: spaceID) != nil {
                        Section {
                            Button("Выключить автопополнение", role: .destructive) {
                                apply(nil)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Автопополнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { apply(currentKind) }
                }
            }
            .onAppear(perform: load)
        }
    }

    private var header: String {
        switch mode {
        case .fixed: "Сколько откладывать с каждого дохода"
        case .topUp: "Пополнять до суммы"
        case .percent: "Процент от каждого дохода"
        }
    }

    private func footer(_ space: Space) -> String {
        switch mode {
        case .fixed: "Если дохода не хватит на все правила, этот Space получит остаток."
        case .topUp: "Каждый доход доводит баланс «\(space.name)» до этой суммы. Удобно для резерва под платежи."
        case .percent: "Например, 10 — это 10% от каждого дохода."
        }
    }

    private var currentKind: AllocationKind? {
        guard let space = model.space(spaceID) else { return nil }
        switch mode {
        case .fixed:
            return AmountInput.parse(amountText, currency: space.currency).map { .fixed($0) }
        case .topUp:
            return AmountInput.parse(amountText, currency: space.currency).map { .topUpTo($0) }
        case .percent:
            return AmountInput.parse(amountText, currency: space.currency).map { .percent($0.amount / 100) }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let rule = model.rule(for: spaceID) else { return }
        switch rule.kind {
        case .fixed(let amount):
            mode = .fixed
            amountText = AmountInput.text(amount)
        case .topUpTo(let amount):
            mode = .topUp
            amountText = AmountInput.text(amount)
        case .percent(let share):
            mode = .percent
            amountText = NSDecimalNumber(decimal: share * 100).stringValue
        }
    }

    private func apply(_ kind: AllocationKind?) {
        if kind == nil, model.rule(for: spaceID) == nil, !amountText.isEmpty {
            error = .invalidRule
            return
        }
        do {
            try model.setRule(kind, for: spaceID)
            dismiss()
        } catch let spaceError as SpaceError {
            error = spaceError
        } catch {}
    }
}

// MARK: - Shared form pieces

/// Goal fields used by create and edit.
struct GoalInput: Equatable {
    var hasTarget = false
    var targetText = ""
    var hasDate = false
    var date = Date()

    init() {}

    init(space: Space, today: CalendarDay) {
        hasTarget = space.target != nil
        targetText = space.target.map(AmountInput.text) ?? ""
        hasDate = space.targetDate != nil
        date = (space.targetDate ?? today.adding(days: 90)).date
    }

    var targetDay: CalendarDay? {
        hasTarget && hasDate ? CalendarDay(date, timeZone: OrbitCalendar.timeZone) : nil
    }

    func target(currency: CurrencyCode) throws -> Money? {
        guard hasTarget else { return nil }
        guard let money = AmountInput.parse(targetText, currency: currency), money.isPositive else {
            throw SpaceError.invalidTarget
        }
        return money
    }
}

struct GoalInputSection: View {
    @Binding var goal: GoalInput
    let currency: CurrencyCode
    var minimumDate: Date = Date()

    var body: some View {
        Section {
            Toggle("Есть цель", isOn: $goal.hasTarget)
            if goal.hasTarget {
                HStack {
                    TextField("Сумма цели", text: $goal.targetText)
                        .keyboardType(.decimalPad)
                        .monospacedDigit()
                    Text(MoneyFormat.symbol(currency))
                        .foregroundStyle(.orbitTextSecondary)
                }
                Toggle("К дате", isOn: $goal.hasDate)
                if goal.hasDate {
                    DatePicker("Дата", selection: $goal.date, in: minimumDate..., displayedComponents: .date)
                        .environment(\.timeZone, OrbitCalendar.timeZone)
                        .environment(\.locale, OrbitCalendar.locale)
                }
            }
        } header: {
            Text("Цель")
        }
    }
}

/// Grid of curated SF Symbols.
struct SymbolGrid: View {
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: OrbitSpacing.xs), count: 6), spacing: OrbitSpacing.xs) {
            ForEach(SpaceSymbols.all, id: \.self) { symbol in
                Button {
                    selection = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: OrbitSize.minTapTarget)
                        .foregroundStyle(selection == symbol ? Color.orbitTextOnAccent : Color.orbitTextPrimary)
                        .background(
                            selection == symbol ? Color.orbitAccent : Color.orbitSurfaceSecondary,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(symbol)
                .accessibilityAddTraits(selection == symbol ? .isSelected : [])
            }
        }
        .padding(.vertical, OrbitSpacing.xxs)
    }
}

#Preview("Edit") {
    EditSpaceSheet(spaceID: DemoIDs.cushion).environment(AppModel.preview())
}

#Preview("Delete") {
    DeleteSpaceSheet(spaceID: DemoIDs.cushion).environment(AppModel.preview())
}

#Preview("Rule") {
    RuleEditorSheet(spaceID: DemoIDs.cushion).environment(AppModel.preview())
}
