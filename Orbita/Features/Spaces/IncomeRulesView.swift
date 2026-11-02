import SwiftUI
import OrbitaEngine

/// Order of income allocation and a preview of the next income (F01 AC6).
struct IncomeRulesView: View {
    @Environment(AppModel.self) private var model
    @State private var editedSpace: EditedSpace?

    private struct EditedSpace: Identifiable {
        let id: UUID
    }

    var body: some View {
        List {
            preview

            Section {
                ForEach(model.orderedRules) { rule in
                    if let space = model.space(rule.spaceID) {
                        Button {
                            editedSpace = EditedSpace(id: space.id)
                        } label: {
                            RuleRow(space: space, summary: rule.kind.summary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onMove(perform: move)

                HStack(spacing: OrbitSpacing.s) {
                    Image(systemName: "sparkles")
                        .frame(width: 28)
                        .accessibilityHidden(true)
                    Text("Остаток → Свободные")
                        .foregroundStyle(.orbitTextSecondary)
                }
            } header: {
                Text("Порядок распределения")
            } footer: {
                Text("Правила применяются сверху вниз. Если дохода не хватает, нижние получат меньше. Удерживайте строку, чтобы поменять порядок.")
            }

            let withoutRule = model.spaces.filter { $0.kind != .free && model.rule(for: $0.id) == nil }
            if !withoutRule.isEmpty {
                Section("Без автопополнения") {
                    ForEach(withoutRule) { space in
                        Button {
                            editedSpace = EditedSpace(id: space.id)
                        } label: {
                            RuleRow(space: space, summary: "Настроить")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .background(.orbitBackground)
        .navigationTitle("Распределение дохода")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(item: $editedSpace) { edited in
            RuleEditorSheet(spaceID: edited.id)
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let event = model.projection.nextIncomeEvent,
           case let .income(income, lines) = event.kind {
            Section {
                ForEach(lines, id: \.spaceID) { line in
                    if let space = model.space(line.spaceID) {
                        HStack {
                            Label(space.name, systemImage: space.symbol)
                                .foregroundStyle(.orbitTextPrimary)
                            Spacer()
                            MoneyText(money: line.credited, style: .body, weight: .semibold)
                                .foregroundStyle(line.isRemainder ? Color.orbitPositive : Color.orbitTextPrimary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("\(income.name) \(income.amount.formatted()) · \(event.day.dayMonth)")
            } footer: {
                Text("Так распределится ближайший доход по текущим правилам.")
            }
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ids = model.orderedRules.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        model.reorderRules(ids)
    }
}

private struct RuleRow: View {
    let space: Space
    let summary: String

    var body: some View {
        HStack(spacing: OrbitSpacing.s) {
            Image(systemName: space.symbol)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(space.name)
                    .foregroundStyle(.orbitTextPrimary)
                Text(summary)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview("Income rules") {
    NavigationStack {
        IncomeRulesView()
    }
    .environment(AppModel.preview())
}
