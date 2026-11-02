import SwiftUI
import OrbitaEngine

// MARK: - Add expense

/// A shared expense: payer, amount, split equally / by shares / exact (F05 AC3, AC4).
struct AddExpenseSheet: View {
    let groupID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amountText = ""
    @State private var payerID: UUID?
    @State private var mode: Mode = .equal
    @State private var shareTexts: [UUID: String] = [:]
    @State private var exactTexts: [UUID: String] = [:]
    @State private var error: String?

    enum Mode: CaseIterable, Identifiable {
        case equal, shares, exact
        var id: Self { self }
        var title: String {
            switch self {
            case .equal: "Поровну"
            case .shares: "Долями"
            case .exact: "Точно"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let group = model.sharedGroup(groupID) {
                    Section {
                        TextField("Например, ужин", text: $title)
                        HStack {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                            Text(MoneyFormat.symbol(group.currency))
                                .foregroundStyle(.orbitTextSecondary)
                        }
                        Picker("Платил(а)", selection: $payerID) {
                            ForEach(group.orderedMembers) { member in
                                Text(member.isMe ? "\(member.name) (вы)" : member.name).tag(Optional(member.id))
                            }
                        }
                    }

                    Section {
                        Picker("Разделить", selection: $mode) {
                            ForEach(Mode.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)

                        if mode != .equal {
                            ForEach(group.orderedMembers) { member in
                                HStack {
                                    MemberAvatar(member: member, size: 24)
                                    Text(member.name)
                                    Spacer()
                                    TextField("0", text: binding(for: member.id))
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .monospacedDigit()
                                        .frame(maxWidth: 100)
                                    Text(mode == .shares ? "%" : MoneyFormat.symbol(group.currency))
                                        .foregroundStyle(.orbitTextSecondary)
                                }
                            }
                        }
                    } header: {
                        Text("Как делим")
                    } footer: {
                        Text(splitFooter(group))
                            .foregroundStyle(isSplitValid(group) ? Color.orbitTextSecondary : Color.orbitCritical)
                    }

                    if let error {
                        Section {
                            Label(error, systemImage: "exclamationmark.circle.fill")
                                .foregroundStyle(.orbitCritical)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Общий расход")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(!canSave)
                }
            }
            .onAppear {
                if payerID == nil { payerID = model.sharedGroup(groupID)?.me?.id }
            }
        }
    }

    // MARK: Split

    private func binding(for memberID: UUID) -> Binding<String> {
        Binding(
            get: { (mode == .shares ? shareTexts : exactTexts)[memberID] ?? "" },
            set: { value in
                if mode == .shares { shareTexts[memberID] = value } else { exactTexts[memberID] = value }
            }
        )
    }

    private var amount: Money? {
        guard let group = model.sharedGroup(groupID) else { return nil }
        return AmountInput.parse(amountText, currency: group.currency).flatMap { $0.isPositive ? $0 : nil }
    }

    private func split(_ group: SharedGroup) -> ExpenseSplit {
        switch mode {
        case .equal:
            return .equal
        case .shares:
            var fractions: [UUID: Decimal] = [:]
            for member in group.members {
                if let value = AmountInput.parse(shareTexts[member.id] ?? "", currency: group.currency), value.isPositive {
                    fractions[member.id] = value.amount / 100
                }
            }
            return .shares(fractions)
        case .exact:
            var amounts: [UUID: Money] = [:]
            for member in group.members {
                if let value = AmountInput.parse(exactTexts[member.id] ?? "", currency: group.currency), value.isPositive {
                    amounts[member.id] = value
                }
            }
            return .exact(amounts)
        }
    }

    /// Remaining share or amount; nil for equal split or unknown amount.
    private func remainingText(_ group: SharedGroup) -> String? {
        switch split(group) {
        case .equal:
            return nil
        case .shares(let fractions):
            let left = 1 - fractions.values.reduce(Decimal(0), +)
            return left == 0 ? nil : PercentText.string(left)
        case .exact(let amounts):
            guard let amount else { return nil }
            let left = amount - amounts.values.sum(in: group.currency)
            return left.isZero ? nil : left.formatted()
        }
    }

    private func isSplitValid(_ group: SharedGroup) -> Bool {
        guard let amount, let payerID else { return mode == .equal }
        let expense = GroupExpense(title: "check", payerID: payerID, amount: amount, split: split(group), day: model.today)
        return (try? SharedLedger.shares(of: expense, members: group.members)) != nil
    }

    private func splitFooter(_ group: SharedGroup) -> String {
        switch mode {
        case .equal:
            if let amount {
                let each = (amount / Decimal(max(group.members.count, 1))).floored(toMultipleOf: Decimal(string: "0.01")!)
                return "По \(each.formatted()) с человека. Копейки от округления достаются плательщику."
            }
            return "Сумма делится на всех участников."
        case .shares, .exact:
            if let remaining = remainingText(group) {
                return "Не распределено \(remaining)"
            }
            return mode == .shares ? "Доли дают 100%." : "Суммы совпадают с расходом."
        }
    }

    private var canSave: Bool {
        guard let group = model.sharedGroup(groupID) else { return false }
        return !title.trimmingCharacters(in: .whitespaces).isEmpty && amount != nil && isSplitValid(group)
    }

    private func save() {
        guard let group = model.sharedGroup(groupID), let amount, let payerID else { return }
        do {
            try model.addExpense(groupID: groupID, title: title, payerID: payerID, amount: amount, split: split(group))
            dismiss()
        } catch let sharedError as SharedError {
            error = sharedError.message
        } catch {}
    }
}

// MARK: - Add contribution

/// Money toward the group goal. For the current user it really moves from «Свободные».
struct AddContributionSheet: View {
    let groupID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var memberID: UUID?
    @State private var amountText = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                if let group = model.sharedGroup(groupID) {
                    Section {
                        Picker("Кто вносит", selection: $memberID) {
                            ForEach(group.orderedMembers) { member in
                                Text(member.isMe ? "\(member.name) (вы)" : member.name).tag(Optional(member.id))
                            }
                        }
                        HStack {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                            Text(MoneyFormat.symbol(group.currency))
                                .foregroundStyle(.orbitTextSecondary)
                        }
                    } footer: {
                        Text(footer(group))
                    }
                    if let error {
                        Section {
                            Label(error, systemImage: "exclamationmark.circle.fill")
                                .foregroundStyle(.orbitCritical)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.orbitBackground)
            .navigationTitle("Взнос в цель")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Внести", action: save)
                        .disabled(amount == nil || memberID == nil)
                }
            }
            .onAppear {
                if memberID == nil { memberID = model.sharedGroup(groupID)?.me?.id }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var amount: Money? {
        guard let group = model.sharedGroup(groupID) else { return nil }
        return AmountInput.parse(amountText, currency: group.currency).flatMap { $0.isPositive ? $0 : nil }
    }

    private func footer(_ group: SharedGroup) -> String {
        guard let memberID, group.member(memberID)?.isMe == true else {
            return "Взнос другого участника — симуляция: ваши деньги не меняются."
        }
        let free = model.snapshot.systemFreeSpace
        if let amount {
            let needed = model.snapshot.rates.convert(amount, to: free.currency)
            return "Спишется ≈ \(needed.formatted()) из «Свободных» · доступно \(free.balance.formatted()). Safe to Spend уменьшится."
        }
        return "Деньги перейдут из «Свободных» · доступно \(free.balance.formatted())."
    }

    private func save() {
        guard let amount, let memberID else { return }
        do {
            try model.addContribution(groupID: groupID, memberID: memberID, amount: amount)
            dismiss()
        } catch let sharedError as SharedError {
            error = sharedError.message
        } catch {}
    }
}

#Preview("Add expense") {
    AddExpenseSheet(groupID: DemoIDs.istanbulGroup).environment(AppModel.preview())
}

#Preview("Add contribution") {
    AddContributionSheet(groupID: DemoIDs.istanbulGroup).environment(AppModel.preview())
}
