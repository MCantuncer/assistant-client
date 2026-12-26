import Foundation

/// When to eat: minutes from midnight of the day that starts at waking.
public enum MealTimes {
    static let mealMinutes = 30

    /// The first meal 45 minutes after waking, the last one ending 2.5 hours
    /// before sleep, the rest spread evenly. Meals never overlap the session,
    /// and one lands within three hours of it.
    public static func make(count: Int, wake: Int, sleep: Int, training: Range<Int>?) -> [Int] {
        let count = min(max(count, 2), 5)
        let bed = sleep <= wake ? sleep + 24 * 60 : sleep
        let first = wake + 45
        let last = max(bed - 150 - mealMinutes, first + 60 * (count - 1))
        let gap = Double(last - first) / Double(count - 1)
        var times = (0..<count).map { roundToQuarter(Double(first) + gap * Double($0)) }

        guard let training else { return times }
        for i in times.indices where times[i] < training.upperBound && times[i] + mealMinutes > training.lowerBound {
            times[i] = roundToQuarter(Double(training.upperBound + 15), rule: .up)
        }
        // A meal pushed past the session keeps an hour and a half to the next one.
        for i in times.indices.dropFirst() where times[i] - times[i - 1] < 90 && times[i - 1] >= training.upperBound {
            times[i] = min(times[i - 1] + 90, max(last, times[i - 1] + 60))
        }
        let nearby = (training.lowerBound - 180)...(training.upperBound + 180)
        if !times.contains(where: nearby.contains), let i = times.lastIndex(where: { $0 < training.lowerBound }) {
            times[i] = roundToQuarter(Double(training.lowerBound - 150))
        }
        return times
    }

    public static func names(count: Int) -> [String] {
        switch count {
        case ...2: ["Breakfast", "Dinner"]
        case 3: ["Breakfast", "Lunch", "Dinner"]
        case 4: ["Breakfast", "Lunch", "Snack", "Dinner"]
        default: ["Breakfast", "Morning Snack", "Lunch", "Afternoon Snack", "Dinner"]
        }
    }

    private static func roundToQuarter(_ minutes: Double, rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> Int {
        Int((minutes / 15).rounded(rule)) * 15
    }
}
