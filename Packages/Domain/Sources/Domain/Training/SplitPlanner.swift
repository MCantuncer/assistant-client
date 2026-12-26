import Foundation

/// Which kind of session goes on which day.
struct SplitPlanner {
    struct Day: Equatable {
        let name: String
        let focus: String
        /// The two heavy lifts of the day.
        let mains: [Pattern]
        /// Always wanted when time allows, right after the heavy lifts.
        let basics: [Pattern]
        /// Added where a muscle still needs sets.
        let extras: [Pattern]
    }

    static let fullA = Day(name: "Full Body A", focus: "Squat, press, row", mains: [.squat, .horizontalPush], basics: [.horizontalPull, .legCurl],
                           extras: [.sideDelt, .biceps, .triceps, .calves, .core])
    static let fullB = Day(name: "Full Body B", focus: "Hinge, overhead, pull", mains: [.hinge, .verticalPull], basics: [.verticalPush, .lunge],
                           extras: [.horizontalPull, .chestFly, .rearDelt, .triceps, .biceps, .core, .calves])
    static let fullC = Day(name: "Full Body C", focus: "Legs, row, incline press", mains: [.squat, .horizontalPull], basics: [.inclinePush, .glute],
                           extras: [.legCurl, .sideDelt, .biceps, .triceps, .calves, .core])
    /// The one full-body day beside an upper and a lower day.
    static let single = Day(name: "Full Body", focus: fullC.focus, mains: fullC.mains, basics: fullC.basics, extras: fullC.extras)
    static let upper = Day(name: "Upper", focus: "Chest, back, shoulders, arms", mains: [.horizontalPush, .horizontalPull],
                           basics: [.verticalPull, .verticalPush], extras: [.inclinePush, .rearDelt, .sideDelt, .biceps, .triceps, .chestFly])
    static let lower = Day(name: "Lower", focus: "Legs and core", mains: [.squat, .hinge], basics: [.legCurl, .lunge],
                           extras: [.legExtension, .glute, .calves, .core])
    static let push = Day(name: "Push", focus: "Chest, shoulders, triceps", mains: [.horizontalPush, .verticalPush], basics: [.inclinePush, .triceps],
                          extras: [.sideDelt, .chestFly])
    static let pull = Day(name: "Pull", focus: "Back, rear shoulders, biceps", mains: [.verticalPull, .horizontalPull], basics: [.rearDelt, .biceps],
                          extras: [.core])
    static let legs = Day(name: "Legs", focus: "Quads, hamstrings, glutes, calves", mains: [.squat, .hinge], basics: [.legCurl, .lunge],
                          extras: [.legExtension, .glute, .calves, .core])

    /// Sessions for the chosen weekdays, in the order of `PlanBuilder.ordered`.
    static func plan(_ weekdays: [Int]) -> (name: String, days: [Day]) {
        switch weekdays.count {
        case ...2:
            return touches(weekdays, 0, 1) || touches(weekdays, 1, 0) ? ("Upper / Lower", [upper, lower]) : ("Full Body", [fullA, fullB])
        case 3:
            // Full-body sessions need a rest day between them, so a pair that touches is split in halves.
            for first in 0..<3 where touches(weekdays, first, (first + 1) % 3) {
                var days = [single, single, single]
                days[first] = upper
                days[(first + 1) % 3] = lower
                return ("Upper / Lower + Full Body", days)
            }
            return ("Full Body", [fullA, fullB, fullC])
        case 4: return ("Upper / Lower", [upper, lower, upper, lower])
        case 5: return ("Upper / Lower + Push / Pull / Legs", [upper, lower, push, pull, legs])
        default: return ("Push / Pull / Legs", [push, pull, legs, push, pull, legs])
        }
    }

    private static func touches(_ days: [Int], _ a: Int, _ b: Int) -> Bool {
        guard days.indices.contains(a), days.indices.contains(b) else { return false }
        return days[a] % 7 + 1 == days[b]
    }
}
