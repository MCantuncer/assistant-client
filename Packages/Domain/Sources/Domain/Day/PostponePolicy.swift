import Foundation

/// Postpone rules (spec: Postpone). Each area can be postponed once a day.
/// The sheet offers 10, 20 and 30 minutes; a stepper in 5 minute steps goes
/// further, up to a hard limit of 2 hours that is never written on screen.
public enum PostponePolicy {
    public static let quickOptions = [10, 20, 30]
    public static let step = 5
    public static let minimum = 5
    /// Hard limit. Never shown in the UI.
    public static let hardLimit = 120

    public static func canPostpone(_ area: Area, on day: Date, used: [(area: Area, day: Date)], calendar: Calendar = .current) -> Bool {
        !used.contains { $0.area == area && calendar.isDate($0.day, inSameDayAs: day) }
    }

    /// Clamps a requested delay into the allowed range, snapped to 5 minutes.
    public static func clamp(_ minutes: Int) -> Int {
        let snapped = Int((Double(minutes) / Double(step)).rounded()) * step
        return min(max(snapped, minimum), hardLimit)
    }

    public static func increment(_ minutes: Int) -> Int { clamp(minutes + step) }
    public static func decrement(_ minutes: Int) -> Int { clamp(minutes - step) }
}
