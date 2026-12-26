import Foundation

/// Usual bed and wake times, in minutes from midnight, from recorded sleep.
public struct SleepSchedule: Equatable, Sendable {
    public let sleepTime: Int
    public let wakeTime: Int

    /// The median of at least five nights. Naps shorter than three hours do not count.
    public static func typical(_ samples: [DateInterval], calendar: Calendar = .current) -> SleepSchedule? {
        // A night belongs to the day it ends on; sleep that ends after 18:00 counts for the next day.
        let nights = Dictionary(grouping: samples) { calendar.startOfDay(for: $0.end.addingTimeInterval(6 * 3600)) }
        var beds: [Int] = [], wakes: [Int] = []
        for night in nights.values {
            guard let start = night.map(\.start).min(), let end = night.map(\.end).max(), end.timeIntervalSince(start) >= 3 * 3600 else { continue }
            // Counted from noon, so 23:30 and 00:30 are an hour apart.
            beds.append((minute(start, calendar) + 12 * 60) % (24 * 60))
            wakes.append(minute(end, calendar))
        }
        guard beds.count >= 5 else { return nil }
        func median(_ values: [Int]) -> Int { values.sorted()[values.count / 2] }
        func toFive(_ value: Int) -> Int { Int((Double(value) / 5).rounded()) * 5 % (24 * 60) }
        return SleepSchedule(sleepTime: toFive((median(beds) + 12 * 60) % (24 * 60)), wakeTime: toFive(median(wakes)))
    }

    private static func minute(_ date: Date, _ calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
