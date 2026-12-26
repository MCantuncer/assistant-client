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
        if start <= now && end > now { return String(localized: "Now") }
        let minutes = Int(start.timeIntervalSince(now) / 60)
        if minutes > 0 { return String(localized: "In \(minutes.minutesText)", comment: "A start time ahead: In 25 min") }
        return start.formatted(date: .omitted, time: .shortened)
    }

    /// "in 20 min", "in 2 h 50".
    static func countdown(to start: Date, now: Date = .now) -> String {
        let minutes = max(Int(start.timeIntervalSince(now) / 60), 0)
        if minutes < 1 { return String(localized: "now", comment: "Lowercase, after a title: starts now") }
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return String(localized: "in \(m) min") }
        return m == 0 ? String(localized: "in \(h) h") : String(localized: "in \(h) h \(m)", comment: "Hours and minutes: in 2 h 50")
    }

    /// "1 h 30", "45 min".
    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return String(localized: "\(m) min") }
        return m == 0 ? String(localized: "\(h) h") : String(localized: "\(h) h \(m)", comment: "Hours and minutes: 1 h 30")
    }

    /// "14:00–15:30" in the phone's time format.
    static func range(_ start: Date, _ end: Date) -> String {
        "\(start.formatted(date: .omitted, time: .shortened))–\(end.formatted(date: .omitted, time: .shortened))"
    }

    static func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    /// "Tue 22 – Mon 28 Dec" for the Week overline: seven days from `date`.
    static func weekRange(from date: Date = .now) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: date) ?? date
        let left = Calendar.current.isDate(date, equalTo: end, toGranularity: .month)
            ? date.formatted(.dateTime.weekday(.abbreviated).day())
            : date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "\(left) – \(end.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))"
    }

    /// "Tuesday, 22 Dec" for the header overline, in the phone's date format.
    static func headerDate(_ date: Date = .now) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }

    static func weekday(_ date: Date = .now) -> Int { Calendar.current.component(.weekday, from: date) }
}

nonisolated extension Int {
    /// "1 h 20 min", "45 min".
    var minutesText: String {
        let h = self / 60, m = self % 60
        if h > 0 && m > 0 { return String(localized: "\(h) h \(m) min") }
        if h > 0 { return String(localized: "\(h) h") }
        return String(localized: "\(m) min")
    }
}
