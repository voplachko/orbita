import SwiftUI
import OrbitaEngine

// Shared pieces for the Spaces feature (F01).

/// Navigation inside the Spaces feature, used from Home and the Spaces tab.
enum SpaceRoute: Hashable {
    case detail(UUID)
    case incomeRules
    /// A shared group by its id (F05).
    case shared(UUID)
}

extension View {
    /// Registers Space destinations on the enclosing NavigationStack.
    func spaceDestinations() -> some View {
        navigationDestination(for: SpaceRoute.self) { route in
            switch route {
            case .detail(let id): SpaceDetailView(spaceID: id)
            case .incomeRules: IncomeRulesView()
            case .shared(let groupID): SharedSpaceDetailView(groupID: groupID)
            }
        }
    }
}

// MARK: - Texts

extension SpaceKind {
    var title: String {
        switch self {
        case .free: "Свободные деньги"
        case .obligations: "Обязательства"
        case .savings: "Накопления"
        case .goal: "Цель"
        case .travel: "Поездка"
        }
    }

    var explanation: String {
        switch self {
        case .free: "Деньги, которые входят в Safe to Spend."
        case .obligations: "Резерв под аренду, коммуналку и подписки."
        case .savings: "Подушка без конкретной даты."
        case .goal: "Сумма к дате: техника, подарок, курс."
        case .travel: "Бюджет поездки, можно в другой валюте."
        }
    }

    var defaultSymbol: String {
        switch self {
        case .free: "sparkles"
        case .obligations: "house"
        case .savings: "shield"
        case .goal: "star"
        case .travel: "airplane"
        }
    }
}

extension AllocationKind {
    /// "Пополнять до 150 000 ₸", "60 000 ₸ с каждого дохода", "10% каждого дохода".
    var summary: String {
        switch self {
        case .topUpTo(let amount): "Пополнять до \(amount.formatted())"
        case .fixed(let amount): "\(amount.formatted()) с каждого дохода"
        case .percent(let share): "\(PercentText.string(share)) каждого дохода"
        }
    }
}

enum PercentText {
    static func string(_ share: Decimal) -> String {
        let value = NSDecimalNumber(decimal: share * 100).doubleValue
        let rounded = (value * 10).rounded() / 10
        return rounded == rounded.rounded() ? "\(Int(rounded))%" : "\(rounded)%".replacingOccurrences(of: ".", with: ",")
    }
}

extension SpaceError {
    var message: String {
        switch self {
        case .spaceNotFound: "Space не найден."
        case .emptyName: "Введите название."
        case .nameTooLong(let max): "Название длиннее \(max) символов."
        case .duplicateName: "Space с таким названием уже есть."
        case .cannotModifySystemSpace: "Системный Space, в нём деньги для Safe to Spend."
        case .invalidKind: "Такой тип Space создать нельзя."
        case .destinationRequired: "Выберите, куда перенести остаток."
        case .invalidDestination: "Выберите другой Space для остатка."
        case .sameSpace: "Выберите разные Spaces."
        case .nonPositiveAmount: "Введите сумму больше нуля."
        case .insufficientFunds(let available): "Доступно только \(available.formatted())."
        case .unsupportedCurrency: "Эта валюта не поддерживается."
        case .invalidTarget: "Цель должна быть больше нуля."
        case .invalidRule: "Проверьте сумму или процент."
        }
    }
}

extension CurrencyCode {
    var flag: String {
        switch self {
        case .kzt: "🇰🇿"
        case .usd: "🇺🇸"
        case .eur: "🇪🇺"
        case .turkishLira: "🇹🇷"
        default: "🏳️"
        }
    }

    var displayName: String {
        switch self {
        case .kzt: "Тенге"
        case .usd: "Доллар США"
        case .eur: "Евро"
        case .turkishLira: "Турецкая лира"
        default: rawValue
        }
    }

    static let supported: [CurrencyCode] = [.kzt, .usd, .eur, .turkishLira]
}

/// Curated SF Symbols for Spaces (Docs/03_DESIGN_SYSTEM.md §6).
enum SpaceSymbols {
    static let all = [
        "star", "house", "shield", "airplane", "laptopcomputer", "gift",
        "heart", "car", "graduationcap", "pawprint", "bag", "fork.knife",
        "cross.case", "sparkles", "camera", "gamecontroller", "tshirt", "bicycle",
        "music.note", "book", "leaf", "figure.run", "iphone", "sofa",
    ]
}

// MARK: - Amount input

enum AmountInput {
    /// Accepts "200000", "200 000", "12,5", "12.50".
    static func parse(_ text: String, currency: CurrencyCode) -> Money? {
        let cleaned = text
            .replacingOccurrences(of: ",", with: ".")
            .filter { $0.isASCII && ($0.isNumber || $0 == ".") }
        guard !cleaned.isEmpty,
              cleaned.filter({ $0 == "." }).count <= 1,
              let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        return Money(value, currency)
    }

    /// Plain text for prefilling a field: "200000".
    static func text(_ money: Money) -> String {
        NSDecimalNumber(decimal: money.amount).stringValue
    }
}

/// A large amount field with the currency symbol.
struct AmountField: View {
    let title: String
    @Binding var text: String
    let currency: CurrencyCode
    var focused: FocusState<Bool>.Binding?
    /// Accessibility identifier of the text field (UI tests).
    var identifier: String?

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
            Text(title)
                .orbitFont(.caption)
                .foregroundStyle(.orbitTextSecondary)
            HStack(alignment: .firstTextBaseline, spacing: OrbitSpacing.xs) {
                field
                    .orbitFont(.screenTitle)
                    .monospacedDigit()
                    .keyboardType(.decimalPad)
                    .foregroundStyle(.orbitTextPrimary)
                Text(MoneyFormat.symbol(currency))
                    .orbitFont(.sectionTitle)
                    .foregroundStyle(.orbitTextSecondary)
            }
        }
        .padding(OrbitSpacing.m)
        .background(.orbitSurface, in: RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous)
                .strokeBorder(.orbitSeparator, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var field: some View {
        if let focused {
            TextField("0", text: $text)
                .focused(focused)
                .accessibilityIdentifier(identifier ?? "")
        } else {
            TextField("0", text: $text)
                .accessibilityIdentifier(identifier ?? "")
        }
    }
}

/// A row in a picker of Spaces: icon, name, balance.
struct SpacePickerLabel: View {
    let space: Space

    var body: some View {
        HStack(spacing: OrbitSpacing.s) {
            Image(systemName: space.symbol)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(space.name)
            Spacer()
            Text(space.balance.formatted(wholeUnitsOnly: true))
                .monospacedDigit()
                .foregroundStyle(.orbitTextSecondary)
        }
    }
}
