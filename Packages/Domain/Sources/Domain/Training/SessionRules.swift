import Foundation

/// How today's session differs from the plan: after a break, in a lighter week or after a short night.
public struct SessionRules: Equatable, Sendable {
    /// Below 1 in the first session after a break.
    public var weightFactor: Double = 1
    /// One set fewer per exercise, after a long break.
    public var fewerSets = false
    public var isLighterWeek = false
    /// Under six hours of sleep last night.
    public var isShortNight = false

    public init() {}

    public static let breakDays = 10
    public static let longBreakDays = 21
    static let shortNightMinutes = 6 * 60

    /// - Parameters:
    ///   - completed: start dates of every finished session.
    ///   - lighterWeekStart: when the user last accepted a lighter week.
    ///   - sleepMinutes: last night from Apple Health; 0 when unknown.
    public static func make(
        on day: Date, completed: [Date], level: Experience?, lighterWeekStart: Date?, sleepMinutes: Int = 0, calendar: Calendar = .current
    ) -> SessionRules {
        var rules = SessionRules()
        let today = calendar.startOfDay(for: day)
        let earlier = completed.map { calendar.startOfDay(for: $0) }.filter { $0 < today }.sorted()
        if let last = earlier.last {
            let gap = calendar.dateComponents([.day], from: last, to: today).day ?? 0
            if gap >= longBreakDays {
                rules.weightFactor = 0.8
                rules.fewerSets = true
            } else if gap >= breakDays {
                rules.weightFactor = 0.9
            }
        }
        rules.isLighterWeek = LighterWeek.contains(today, completed: earlier, level: level, accepted: lighterWeekStart, calendar: calendar)
        rules.isShortNight = sleepMinutes > 0 && sleepMinutes < shortNightMinutes
        return rules
    }

    public func sets(_ planned: Int, isMain: Bool) -> Int {
        var sets = planned
        if isLighterWeek { sets = (planned + 1) / 2 }
        if fewerSets { sets -= 1 }
        if isShortNight, !isMain { sets -= 1 }
        return max(sets, 1)
    }

    public func weight(_ planned: Double, step: Double) -> Double {
        weightFactor < 1 ? Progression.lowered(planned, to: weightFactor, step: step) : planned
    }

    /// A lighter week holds every weight, and so does a short night.
    public var allowsIncrease: Bool { !isLighterWeek && !isShortNight }
}

/// A week with the same weights and half the sets.
public enum LighterWeek {
    /// Every sixth week of steady training, or the seven days after the user accepted one.
    static let every = 6
    /// New lifters recover quickly, so theirs start later.
    static let firstWeeksWithoutForNew = 12

    static func contains(_ day: Date, completed: [Date], level: Experience?, accepted: Date?, calendar: Calendar) -> Bool {
        let accepted = accepted.map { calendar.startOfDay(for: $0) }
        let acceptedEnd = accepted.flatMap { calendar.date(byAdding: .day, value: 7, to: $0) }
        if let accepted, let acceptedEnd, day >= accepted, day < acceptedEnd { return true }

        guard let level, let first = completed.first else { return false }
        if level == .new, weeks(from: first, to: day, calendar) < firstWeeksWithoutForNew { return false }

        // Count from the last break or lighter week: both were rest.
        var anchor = first
        for (previous, next) in zip(completed, completed.dropFirst())
        where (calendar.dateComponents([.day], from: previous, to: next).day ?? 0) >= SessionRules.breakDays {
            anchor = next
        }
        if let last = completed.last, (calendar.dateComponents([.day], from: last, to: day).day ?? 0) >= SessionRules.breakDays { return false }
        if let acceptedEnd, acceptedEnd <= day { anchor = max(anchor, acceptedEnd) }
        return weeks(from: anchor, to: day, calendar) % every == every - 1
    }

    private static func weeks(from start: Date, to end: Date, _ calendar: Calendar) -> Int {
        guard let a = calendar.dateInterval(of: .weekOfYear, for: start)?.start,
              let b = calendar.dateInterval(of: .weekOfYear, for: end)?.start else { return 0 }
        return max(calendar.dateComponents([.weekOfYear], from: a, to: b).weekOfYear ?? 0, 0)
    }
}
