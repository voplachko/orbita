import Foundation
import OrbitaEngine

/// Calendar conversions and Russian date strings.
/// Orbita's calendar is Asia/Almaty (Docs/05_MOCK_ENGINE.md §1).
enum OrbitCalendar {
    static let timeZone = TimeZone(identifier: "Asia/Almaty") ?? .current
    static let locale = Locale(identifier: "ru_RU")

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        return calendar
    }
}

extension CalendarDay {
    /// Noon in Almaty — safe against off-by-one-day issues in any time zone.
    var date: Date {
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        return OrbitCalendar.calendar.date(from: components) ?? Date()
    }

    /// "9 ноября"
    var dayMonth: String {
        format(Date.FormatStyle().day().month(.wide))
    }

    /// "9 нояб." — for chips and compact rows
    var dayMonthShort: String {
        format(Date.FormatStyle().day().month(.abbreviated))
    }

    /// "среда, 28 октября"
    var weekdayDayMonth: String {
        format(Date.FormatStyle().weekday(.wide).day().month(.wide))
    }

    private func format(_ style: Date.FormatStyle) -> String {
        var style = style
        style.locale = OrbitCalendar.locale
        style.timeZone = OrbitCalendar.timeZone
        return date.formatted(style)
    }
}

enum OrbitPlural {
    /// Russian plural: 1 день, 2 дня, 5 дней.
    static func days(_ n: Int) -> String {
        "\(n) " + form(n, one: "день", few: "дня", many: "дней")
    }

    static func payments(_ n: Int) -> String {
        "\(n) " + form(n, one: "платёж", few: "платежа", many: "платежей")
    }

    static func form(_ n: Int, one: String, few: String, many: String) -> String {
        let n10 = abs(n) % 10
        let n100 = abs(n) % 100
        if n10 == 1 && n100 != 11 { return one }
        if (2...4).contains(n10) && !(12...14).contains(n100) { return few }
        return many
    }
}
