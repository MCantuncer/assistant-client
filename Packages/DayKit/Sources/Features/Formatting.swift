import Domain
import Foundation

nonisolated enum Clock {
    static func timeText(_ minute: Int) -> String {
        let date = DayPlanner.at(minute, on: .now, calendar: .current)
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func isSameDay(_ a: Date, _ b: Date) -> Bool { Calendar.current.isDate(a, inSameDayAs: b) }

    static func startOfWeek(_ date: Date = .now) -> Date {
        Calendar.current.dateInterval(of: .weekOfYear, for: date)?.start ?? Calendar.current.startOfDay(for: date)
    }

    /// "in 25 min", "now", "2 h ago" style phrase for a block start.
    static func relative(_ start: Date, end: Date, now: Date = .now) -> String {
        if start <= now && end > now { return "Now" }
        let minutes = Int(start.timeIntervalSince(now) / 60)
        if minutes > 0 { return "In \(minutes.minutesText)" }
        return start.formatted(date: .omitted, time: .shortened)
    }

    static func weekday(_ date: Date = .now) -> Int { Calendar.current.component(.weekday, from: date) }

    static func isWorkday(_ date: Date = .now) -> Bool { !Calendar.current.isDateInWeekend(date) }
}

nonisolated extension Int {
    /// "1 h 20 min", "45 min".
    var minutesText: String {
        let h = self / 60, m = self % 60
        if h > 0 && m > 0 { return "\(h) h \(m) min" }
        if h > 0 { return "\(h) h" }
        return "\(m) min"
    }
}
