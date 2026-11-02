import Foundation

/// Source of "today". Injected everywhere; the engine never reads the system clock.
///
/// Named `DayClock` to avoid clashing with the standard library's `Clock`.
public protocol DayClock: Sendable {
    var today: CalendarDay { get }
}

/// Fixed date — for tests and the demo mode ("сдвинуть сегодня").
public struct FixedDayClock: DayClock {
    public var today: CalendarDay

    public init(_ today: CalendarDay) {
        self.today = today
    }
}

/// Real date in the user's region. Orbita's default calendar is Asia/Almaty.
public struct SystemDayClock: DayClock {
    public var timeZone: TimeZone

    public init(timeZone: TimeZone = TimeZone(identifier: "Asia/Almaty") ?? .current) {
        self.timeZone = timeZone
    }

    public var today: CalendarDay {
        CalendarDay(Date(), timeZone: timeZone)
    }
}
