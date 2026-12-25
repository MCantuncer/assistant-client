import Foundation

/// Sets, reps, rest and effort for one goal and level.
public struct TrainingScheme: Equatable, Sendable {
    public struct Work: Equatable, Sendable {
        public let sets: Int
        public let reps: ClosedRange<Int>
        public let restSeconds: Int
    }

    public let main: Work
    public let accessory: Work
    /// Reps to leave in the tank.
    public let repsLeft: ClosedRange<Int>
    /// Hard sets per muscle in the first week, and the number the plan grows toward.
    public let weeklySets: Int
    public let weeklySetsCeiling: Int

    /// The least that keeps a muscle growing.
    static let minimumWeeklySets = 4.0

    public static func make(goal: TrainingGoal, level: Experience) -> TrainingScheme {
        let (first, ceiling) = switch level {
        case .new: (6, 10)
        case .some: (10, 14)
        case .experienced: (12, 18)
        }
        let start = goal == .stayFit ? 6 : first
        let top = goal == .stayFit || goal == .loseFat ? start : ceiling

        // New lifters learn the movements first, whatever the goal.
        if level == .new || goal == .stayFit {
            return .init(main: .init(sets: 3, reps: 8...12, restSeconds: 120), accessory: .init(sets: 2, reps: 10...15, restSeconds: 90),
                         repsLeft: 2...3, weeklySets: start, weeklySetsCeiling: top)
        }
        if goal == .getStronger {
            return .init(main: .init(sets: 4, reps: 3...6, restSeconds: 210), accessory: .init(sets: 2, reps: 8...12, restSeconds: 120),
                         repsLeft: 2...2, weeklySets: start, weeklySetsCeiling: top)
        }
        // Losing fat keeps the loads of building muscle: heavy lifting is what holds on to it.
        return .init(main: .init(sets: 3, reps: 6...10, restSeconds: 150), accessory: .init(sets: 2, reps: 10...15, restSeconds: 90),
                     repsLeft: 1...2, weeklySets: start, weeklySetsCeiling: top)
    }

    /// Calves and core get half of the number for the big muscles.
    func weeklyTarget(_ muscle: Muscle) -> Double {
        muscle == .calves || muscle == .core ? Double(weeklySets) / 2 : Double(weeklySets)
    }

    func weeklyCeiling(_ muscle: Muscle) -> Double {
        muscle == .calves || muscle == .core ? Double(weeklySetsCeiling) / 2 : Double(weeklySetsCeiling)
    }
}
