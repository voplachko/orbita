import SwiftUI
import OrbitaEngine

/// How much fits in a day column at the current zoom.
enum LaneDensity {
    /// Icon and compact amount.
    case full
    /// Icon only.
    case icons
    /// Dots.
    case dots

    init(dayWidth: CGFloat) {
        switch dayWidth {
        case 48...: self = .full
        case 26..<48: self = .icons
        default: self = .dots
        }
    }
}

/// One day: header (weekday, number) and its events as chips.
struct DayColumn: View {
    let day: CalendarDay
    let events: [TimelineEvent]
    let width: CGFloat
    let isToday: Bool
    let isIncomeDay: Bool
    let isDropTarget: Bool
    let density: LaneDensity
    /// Renders a chip; the lane supplies gestures for purchases.
    let chip: (TimelineEvent) -> AnyView

    var body: some View {
        VStack(spacing: OrbitSpacing.xxs) {
            header
            VStack(spacing: OrbitSpacing.xxs) {
                ForEach(events) { event in
                    chip(event)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(width: width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isDropTarget ? Color.orbitAccentSubtle : (isToday ? Color.orbitSurfaceSecondary : Color.clear))
                .padding(.horizontal, 1)
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            if density != .dots || day.day == 1 || isToday {
                Text(weekday)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.orbitTextSecondary)
                    .lineLimit(1)
            } else {
                Text(" ").font(.system(size: 10))
            }
            Text("\(day.day)")
                .font(.system(size: density == .dots ? 10 : 13, weight: isToday ? .bold : .semibold))
                .monospacedDigit()
                .foregroundStyle(isToday ? Color.orbitTextPrimary : Color.orbitTextSecondary)
            Circle()
                .fill(isIncomeDay ? Color.orbitPositive : Color.clear)
                .frame(width: 4, height: 4)
        }
        .frame(height: 36)
        .accessibilityHidden(true)
    }

    private var weekday: String {
        if day.day == 1 && density == .dots { return day.monthShort }
        return day.weekdayShort
    }
}

/// A single event in a day column.
struct EventChip: View {
    let event: TimelineEvent
    let density: LaneDensity
    var isPurchase: Bool { if case .purchase = event.kind { true } else { false } }
    var isLifted = false

    var body: some View {
        Group {
            switch density {
            case .full:
                VStack(spacing: 2) {
                    Image(systemName: event.symbol)
                        .font(.system(size: 12, weight: .semibold))
                    Text(MoneyFormat.compact(event.signedAmount))
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
            case .icons:
                Image(systemName: event.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 24)
            case .dots:
                Circle().frame(width: 6, height: 6)
                    .frame(maxWidth: .infinity, minHeight: 10)
            }
        }
        .foregroundStyle(foreground)
        .background(background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            if event.isUnconfirmed {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.orbitTextSecondary, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            } else if isPurchase {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.orbitChart1.opacity(0.6), lineWidth: 1)
            }
        }
        .padding(.horizontal, 2)
        .scaleEffect(isLifted ? 1.12 : 1)
        .shadow(color: isLifted ? Color.black.opacity(0.18) : .clear, radius: 8, y: 4)
        .accessibilityElement()
        .accessibilityLabel("\(event.title), \(event.day.dayMonth), \(MoneyFormat.spoken(event.signedAmount))")
    }

    private var foreground: Color {
        if event.isIncome { return .orbitPositive }
        if density == .dots { return .orbitTextSecondary }
        return .orbitTextPrimary
    }

    private var background: Color {
        guard density != .dots else { return .clear }
        if event.isIncome { return .orbitAccentSubtle }
        return isPurchase ? .orbitSurface : .orbitSurfaceSecondary
    }
}

/// Floating hint above a dragged purchase: where it lands and what happens to Safe to Spend.
struct DragPreviewBubble: View {
    let targetDay: CalendarDay
    let from: Money
    let to: Money?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(targetDay.dayMonth)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(OrbitStage.textSecondary)
            if let to, to != from {
                Text("STS: \(from.formatted()) → \(to.formatted())")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(to < from ? OrbitStage.critical : OrbitStage.accent)
            } else {
                Text("STS не меняется")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(OrbitStage.textPrimary)
            }
        }
        .padding(.horizontal, OrbitSpacing.s)
        .padding(.vertical, OrbitSpacing.xs)
        .background(OrbitStage.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .fixedSize()
        .allowsHitTesting(false)
    }
}

extension CalendarDay {
    /// "пн"
    var weekdayShort: String {
        var style = Date.FormatStyle().weekday(.abbreviated)
        style.locale = OrbitCalendar.locale
        style.timeZone = OrbitCalendar.timeZone
        return date.formatted(style)
    }

    /// "нояб."
    var monthShort: String {
        var style = Date.FormatStyle().month(.abbreviated)
        style.locale = OrbitCalendar.locale
        style.timeZone = OrbitCalendar.timeZone
        return date.formatted(style)
    }
}

extension MoneyFormat {
    /// Chip-sized amounts: "−130 тыс", "+650 тыс", "$1,2 тыс", "−990".
    static func compact(_ money: Money) -> String {
        let value = NSDecimalNumber(decimal: money.amount).doubleValue
        let magnitude = abs(value)
        let sign = value < 0 ? minus : "+"
        let prefix = money.currency == .kzt ? "" : symbol(money.currency)
        let number: String
        switch magnitude {
        case 1_000_000...:
            number = trimmed(magnitude / 1_000_000) + " млн"
        case 1_000...:
            number = trimmed(magnitude / 1_000) + " тыс"
        default:
            number = String(Int(magnitude))
        }
        return sign + prefix + number
    }

    private static func trimmed(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded >= 100 || rounded == rounded.rounded() { return String(Int(rounded.rounded())) }
        return String(format: "%.1f", rounded).replacingOccurrences(of: ".", with: ",")
    }
}
