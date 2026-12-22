import Foundation

/// Streak rules (spec: Streaks).
/// - A day counts when it was closed in the evening review. Planned rest days count when closed.
/// - Today not yet closed does not break the streak; it is still open.
/// - The longest streak is kept and always shown.
public struct StreakSummary: Equatable, Sendable {
    public var current: Int
    public var best: Int
    /// The last seven days, oldest first, ending today.
    public var lastSeven: [Bool]
    public var nextMilestone: Int

    public static let milestones = [7, 21, 50, 100, 200, 365]
}

public enum StreakCalculator {
    public static func summary(closedDays: [Date], today: Date = .now, calendar: Calendar = .current) -> StreakSummary {
        let days = Set(closedDays.map { calendar.startOfDay(for: $0) })
        let start = calendar.startOfDay(for: today)

        // Current: walk back from today (or yesterday, if today is still open).
        var cursor = days.contains(start) ? start : calendar.date(byAdding: .day, value: -1, to: start)!
        var current = 0
        while days.contains(cursor) {
            current += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }

        // Best: longest run anywhere.
        var best = 0
        for day in days {
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day), !days.contains(prev) else { continue }
            var run = 1
            var next = calendar.date(byAdding: .day, value: 1, to: day)!
            while days.contains(next) {
                run += 1
                next = calendar.date(byAdding: .day, value: 1, to: next)!
            }
            best = max(best, run)
        }

        let lastSeven = (0..<7).reversed().map { offset in
            days.contains(calendar.date(byAdding: .day, value: -offset, to: start)!)
        }
        let next = StreakSummary.milestones.first { $0 > current } ?? (current + 100)
        return StreakSummary(current: current, best: max(best, current), lastSeven: lastSeven, nextMilestone: next)
    }

    /// Per-area streak: consecutive closed days where the area was done (or a rest day, for Train).
    public static func areaStreak(_ closes: [(day: Date, done: Bool)], today: Date = .now, calendar: Calendar = .current) -> Int {
        summary(closedDays: closes.filter(\.done).map(\.day), today: today, calendar: calendar).current
    }
}
