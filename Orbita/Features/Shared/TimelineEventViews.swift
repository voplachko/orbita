import SwiftUI
import OrbitaEngine

/// How a projection event looks in lists and chips.
extension TimelineEvent {
    var title: String {
        switch kind {
        case .income(let income, _): income.name
        case .unconfirmedIncome(let income): income.name
        case .payment(let payment): payment.name
        case .purchase(let purchase): purchase.name
        }
    }

    var symbol: String {
        switch kind {
        case .income: return "arrow.down.left"
        case .unconfirmedIncome: return "clock"
        case .purchase: return "bag"
        case .payment(let payment): return Self.symbol(for: payment.category)
        }
    }

    private static func symbol(for category: PaymentCategory) -> String {
        switch category {
        case .rent: "house"
        case .utilities: "bolt"
        case .subscription: "repeat"
        case .loan: "banknote"
        case .insurance: "lock.shield"
        case .education: "graduationcap"
        case .other: "creditcard"
        }
    }

    /// Positive for incomes, negative for outflows.
    var signedAmount: Money {
        switch kind {
        case .income(let income, _): income.amount
        case .unconfirmedIncome(let income): income.amount
        case .payment(let payment): -payment.amount
        case .purchase(let purchase): -purchase.amount
        }
    }

    var isIncome: Bool {
        switch kind {
        case .income, .unconfirmedIncome: true
        case .payment, .purchase: false
        }
    }

    var isUnconfirmed: Bool {
        if case .unconfirmedIncome = kind { return true }
        return false
    }

    var subtitle: String {
        isUnconfirmed ? "\(day.dayMonth) · не подтверждён" : day.dayMonth
    }
}

/// Compact card for the horizontal "Ближайшее" strip on Home.
struct UpcomingEventCard: View {
    let event: TimelineEvent

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            Image(systemName: event.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(event.isIncome ? Color.orbitPositive : Color.orbitTextPrimary)
                .frame(width: 32, height: 32)
                .background(.orbitSurfaceSecondary, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(event.day.dayMonth)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
                Text(event.title)
                    .orbitFont(.secondary)
                    .foregroundStyle(.orbitTextPrimary)
                    .lineLimit(1)
                MoneyText(money: event.signedAmount, style: .secondary, weight: .semibold, signed: event.isIncome)
                    .foregroundStyle(event.isIncome ? Color.orbitPositive : Color.orbitTextPrimary)
            }
        }
        .frame(width: 150, alignment: .leading)
        .orbitCard()
        .overlay {
            if event.isUnconfirmed {
                RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                    .strokeBorder(Color.orbitTextSecondary, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Full-width row for event lists.
struct TimelineEventRow: View {
    let event: TimelineEvent

    var body: some View {
        HStack(spacing: OrbitSpacing.s) {
            Image(systemName: event.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(event.isIncome ? Color.orbitPositive : Color.orbitTextPrimary)
                .frame(width: 36, height: 36)
                .background(.orbitSurfaceSecondary, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(event.title)
                    .orbitFont(.body)
                    .foregroundStyle(.orbitTextPrimary)
                Text(event.subtitle)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            Spacer(minLength: OrbitSpacing.xs)
            MoneyText(money: event.signedAmount, style: .body, weight: .semibold, signed: event.isIncome)
                .foregroundStyle(event.isIncome ? Color.orbitPositive : Color.orbitTextPrimary)
                .opacity(event.isUnconfirmed ? 0.6 : 1)
        }
        .padding(.vertical, OrbitSpacing.xs)
        .accessibilityElement(children: .combine)
    }
}
