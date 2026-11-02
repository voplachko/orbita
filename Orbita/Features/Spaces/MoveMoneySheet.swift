import SwiftUI
import OrbitaEngine

/// Transfer between Spaces, including across currencies (F01 AC4, AC5).
struct MoveMoneySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var sourceID: UUID
    @State private var destinationID: UUID?
    @State private var amountText = ""
    @State private var completed: TransferQuote?
    @FocusState private var amountFocused: Bool

    init(initialSourceID: UUID, initialDestinationID: UUID?) {
        _sourceID = State(initialValue: initialSourceID)
        _destinationID = State(initialValue: initialDestinationID)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let completed {
                    success(completed)
                } else {
                    form
                }
            }
            .background(.orbitBackground)
            .navigationTitle("Перевод")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if completed == nil {
                        Button("Отмена") { dismiss() }
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: completed != nil)
    }

    // MARK: Form

    private var source: Space? { model.space(sourceID) }

    private var amount: Money? {
        source.flatMap { AmountInput.parse(amountText, currency: $0.currency) }
    }

    /// nil while the amount is empty; otherwise a quote or a validation error.
    private var quoteResult: Result<TransferQuote, SpaceError>? {
        guard let amount, let destinationID else { return nil }
        do {
            return .success(try model.quote(amount: amount, from: sourceID, to: destinationID))
        } catch let error as SpaceError {
            return .failure(error)
        } catch {
            return nil
        }
    }

    private var form: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                VStack(spacing: OrbitSpacing.s) {
                    spacePicker(title: "Откуда", selection: $sourceID.optional, excluding: nil)
                    Image(systemName: "arrow.down")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.orbitTextSecondary)
                        .accessibilityHidden(true)
                    spacePicker(title: "Куда", selection: $destinationID, excluding: sourceID)
                }

                if let source {
                    AmountField(title: "Сумма в \(source.currency.rawValue)", text: $amountText, currency: source.currency, focused: $amountFocused)
                    HStack {
                        Text("Доступно \(source.balance.formatted())")
                        Spacer()
                        Button("Всё") { amountText = AmountInput.text(source.balance) }
                            .disabled(!source.balance.isPositive)
                    }
                    .orbitFont(.secondary)
                    .foregroundStyle(.orbitTextSecondary)
                }

                quoteView

                Button("Перевести", action: confirm)
                    .buttonStyle(.orbit(.primary))
                    .disabled(!canConfirm)
            }
            .padding(OrbitSpacing.screen)
        }
        .onAppear { amountFocused = true }
    }

    @ViewBuilder
    private var quoteView: some View {
        switch quoteResult {
        case .success(let quote) where quote.isConversion:
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                HStack(spacing: OrbitSpacing.xxs) {
                    Text("Поступит")
                    MoneyText(money: quote.credit, style: .secondary, weight: .semibold, approximate: true)
                        .foregroundStyle(.orbitTextPrimary)
                }
                Text(rateText(quote))
            }
            .orbitFont(.secondary)
            .foregroundStyle(.orbitTextSecondary)
        case .failure(let error):
            Label(error.message, systemImage: "exclamationmark.circle.fill")
                .orbitFont(.secondary)
                .foregroundStyle(.orbitCritical)
        default:
            EmptyView()
        }
    }

    private func rateText(_ quote: TransferQuote) -> String {
        guard let rate = quote.rate else { return "" }
        let rates = model.snapshot.rates
        let rateMoney = Money(rate, quote.credit.currency).roundedToMinorUnits()
        let label = rates.isDemo ? "демо-курс" : "курс"
        return "\(label) 1 \(MoneyFormat.symbol(quote.debit.currency)) = \(rateMoney.formatted())"
    }

    private var canConfirm: Bool {
        if case .success = quoteResult { return true }
        return false
    }

    private func confirm() {
        guard case .success(let quote) = quoteResult, let destinationID else { return }
        do {
            try model.transfer(amount: quote.debit, from: sourceID, to: destinationID)
            amountFocused = false
            withAnimation { completed = quote }
        } catch {
            // The quote was valid a moment ago; the form re-validates on next change.
        }
    }

    private func spacePicker(title: String, selection: Binding<UUID?>, excluding excluded: UUID?) -> some View {
        Picker(selection: selection) {
            if selection.wrappedValue == nil {
                Text("Выберите Space").tag(UUID?.none)
            }
            ForEach(model.spaces.filter { $0.id != excluded }) { space in
                SpacePickerLabel(space: space).tag(Optional(space.id))
            }
        } label: {
            Text(title)
        }
        .pickerStyle(.navigationLink)
        .orbitFont(.body)
        .foregroundStyle(.orbitTextPrimary)
        .orbitCard(padding: OrbitSpacing.m)
    }

    // MARK: Success

    private func success(_ quote: TransferQuote) -> some View {
        VStack(spacing: OrbitSpacing.l) {
            Spacer()
            OrbitIllustration(art: .transferSuccess)
                .frame(width: 120)
            VStack(spacing: OrbitSpacing.xs) {
                Text("Переведено")
                    .orbitFont(.sectionTitle)
                    .foregroundStyle(.orbitTextPrimary)
                MoneyText(money: quote.credit, style: .screenTitle)
                    .foregroundStyle(.orbitTextPrimary)
                if let destination = destinationID.flatMap(model.space) {
                    Text("в «\(destination.name)»")
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitTextSecondary)
                }
            }
            Spacer()
            Button("Готово") { dismiss() }
                .buttonStyle(.orbit(.primary))
        }
        .padding(OrbitSpacing.screen)
    }
}

extension Binding where Value == UUID {
    /// Adapts a non-optional selection for a picker that uses optional tags.
    var optional: Binding<UUID?> {
        Binding<UUID?>(
            get: { wrappedValue },
            set: { if let newValue = $0 { wrappedValue = newValue } }
        )
    }
}

#Preview("Move money") {
    MoveMoneySheet(initialSourceID: DemoIDs.free, initialDestinationID: DemoIDs.istanbul)
        .environment(AppModel.preview())
}
