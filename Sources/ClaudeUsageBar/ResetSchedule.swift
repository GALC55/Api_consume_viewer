import Foundation

/// User-configured weekly reset time. claude.ai shows different reset times per
/// account (e.g. "Mon 7:00 PM"), so we let the user pin it manually.
struct ResetSchedule {
    /// Calendar weekday (1 = Sunday … 7 = Saturday). Default 2 = Monday.
    var weekday: Int = 2
    /// 0–23 local hour. Default 19 (7 PM) to match the user's claude.ai display.
    var hour: Int = 19

    static let weekdayKey = "reset.weekday"
    static let hourKey = "reset.hour"

    static func load(from defaults: UserDefaults = .standard) -> ResetSchedule {
        var s = ResetSchedule()
        if let w = defaults.object(forKey: weekdayKey) as? Int { s.weekday = w }
        if let h = defaults.object(forKey: hourKey) as? Int { s.hour = h }
        return s
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(weekday, forKey: Self.weekdayKey)
        defaults.set(hour, forKey: Self.hourKey)
    }

    func nextOccurrence(after now: Date = Date()) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        cal.firstWeekday = 2
        let next = cal.nextDate(
            after: now,
            matching: DateComponents(hour: hour, minute: 0, second: 0, weekday: weekday),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(7 * 86400)
        return next
    }

    func currentPeriodStart(now: Date = Date()) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        cal.firstWeekday = 2
        let prev = cal.nextDate(
            after: now,
            matching: DateComponents(hour: hour, minute: 0, second: 0, weekday: weekday),
            matchingPolicy: .nextTime,
            direction: .backward
        ) ?? now.addingTimeInterval(-7 * 86400)
        return prev
    }
}

let weekdayNamesES: [(Int, String)] = [
    (2, "Lunes"), (3, "Martes"), (4, "Miércoles"),
    (5, "Jueves"), (6, "Viernes"), (7, "Sábado"), (1, "Domingo"),
]
