import Foundation

/// One morning weight.
public struct WeightPoint: Equatable, Sendable {
    public let date: Date
    public let kg: Double

    public init(date: Date, kg: Double) {
        self.date = date
        self.kg = kg
    }
}

/// Weight without the daily noise: averages of seven days, never a single reading.
public struct WeightTrend: Sendable {
    private let points: [WeightPoint]
    private let now: Date

    public init(_ points: [WeightPoint], now: Date) {
        self.points = points
        self.now = now
    }

    /// The average of the last seven days, from two readings on.
    public var current: Double? { average(daysAgo: 0) }

    public func count(lastDays days: Int) -> Int { readings(from: days, to: 0).count }

    /// Change per week, from the last seven days against the seven that ended two weeks ago.
    /// Falls back to the week before when that one has no readings.
    public var weeklyChange: Double? {
        guard let current else { return nil }
        if let earlier = average(daysAgo: 14) { return (current - earlier) / 2 }
        return average(daysAgo: 7).map { current - $0 }
    }

    private func average(daysAgo: Int) -> Double? {
        let kgs = readings(from: daysAgo + 7, to: daysAgo).map(\.kg)
        return kgs.count >= 2 ? kgs.reduce(0, +) / Double(kgs.count) : nil
    }

    private func readings(from start: Int, to end: Int) -> [WeightPoint] {
        points.filter { point in
            let age = now.timeIntervalSince(point.date) / 86_400
            return age >= Double(end) && age < Double(start)
        }
    }
}

/// Compares what happened with what was planned, and proposes one change at a time.
public enum PlanCheck {
    public enum Proposal: Equatable, Sendable {
        /// The deficit has done its work; the user chooses what comes next.
        case goalReached(weightKg: Double)
        /// Three kilograms change what the body needs.
        case newWeight(Double)
        /// Two weeks at maintenance after twelve weeks of eating less.
        case maintenanceBreak
        case needsWeighIns
        case onPace(weeklyKg: Double)
        case calories(change: Double, reason: Reason, weeklyKg: Double)
        /// Calories are at the floor, so walking takes over.
        case moreSteps(Int)
        /// Slower than planned while protein was often missed: the plan is fine, the days need to get easier.
        case holdNumbers(proteinDays: Int)
        /// The first flat check while building muscle changes nothing yet.
        case waitForGain
    }

    public enum Reason: Equatable, Sendable { case tooSlow, tooFast, gainingTooFast, noGain }

    public struct Input: Sendable {
        public var goal: TrainingGoal
        public var weighIns: [WeightPoint]
        public var now: Date
        public var startedAt: Date
        /// The last check, or the last change of the targets.
        public var checkedAt: Date?
        public var plannedWeeklyKg: Double
        public var targetKcal: Double
        public var floorKcal: Double
        /// The weight behind the current targets, or the one a new calculation was declined at.
        public var planWeightKg: Double
        public var goalWeightKg: Double?
        /// Days with the protein target hit, out of the last fourteen.
        public var proteinDays: Int
        /// Checks in a row without a gain.
        public var flatChecks = 0
        public var deficitSince: Date?
        /// Steps already added on top of the plan.
        public var extraSteps = 0

        public init(
            goal: TrainingGoal, weighIns: [WeightPoint], now: Date, startedAt: Date, plannedWeeklyKg: Double,
            targetKcal: Double, floorKcal: Double, planWeightKg: Double, proteinDays: Int
        ) {
            self.goal = goal
            self.weighIns = weighIns
            self.now = now
            self.startedAt = startedAt
            self.plannedWeeklyKg = plannedWeeklyKg
            self.targetKcal = targetKcal
            self.floorKcal = floorKcal
            self.planWeightKg = planWeightKg
            self.proteinDays = proteinDays
        }
    }

    public static let everyDays = 14
    /// Water moves the scale in the first two weeks, so the first check comes after four.
    static let firstAfterDays = 28
    static let minimumWeighIns = 4
    /// Five of seven days.
    static let proteinDaysNeeded = 10
    static let recalculationKg = 3.0
    static let deficitWeeks = 12
    static let extraStepsLimit = 3_000

    public static func proposal(_ input: Input) -> Proposal? {
        let trend = WeightTrend(input.weighIns, now: input.now)
        let losing = input.goal == .loseFat && input.plannedWeeklyKg < 0
        if let weight = trend.current {
            if losing, let goal = input.goalWeightKg, weight <= goal { return .goalReached(weightKg: weight) }
            if abs(weight - input.planWeightKg) >= recalculationKg { return .newWeight(weight) }
        }
        if losing, let since = input.deficitSince, days(since, input.now) >= Double(deficitWeeks * 7) { return .maintenanceBreak }

        // Other goals hold the weight, so there is no pace to correct.
        guard losing || input.goal == .buildMuscle else { return nil }
        let isDue = input.checkedAt.map { days($0, input.now) >= Double(everyDays) } ?? (days(input.startedAt, input.now) >= Double(firstAfterDays))
        guard isDue else { return nil }
        guard trend.count(lastDays: everyDays) >= minimumWeighIns, let weekly = trend.weeklyChange, let weight = trend.current else { return .needsWeighIns }
        return losing ? losingFat(input, weekly: weekly, weight: weight) : building(input, weekly: weekly, weight: weight)
    }

    private static func losingFat(_ input: Input, weekly: Double, weight: Double) -> Proposal {
        let step = calorieStep(input.targetKcal)
        if weekly < -0.01 * weight { return .calories(change: step, reason: .tooFast, weeklyKg: weekly) }
        // Within a quarter of the pace, or faster and still safe.
        if weekly <= input.plannedWeeklyKg * 0.75 { return .onPace(weeklyKg: weekly) }
        guard input.proteinDays >= proteinDaysNeeded else { return .holdNumbers(proteinDays: input.proteinDays) }
        let room = ((input.targetKcal - input.floorKcal) / 50).rounded(.down) * 50
        if room >= 50 { return .calories(change: -min(step, room), reason: .tooSlow, weeklyKg: weekly) }
        return input.extraSteps < extraStepsLimit ? .moreSteps(1_000) : .maintenanceBreak
    }

    private static func building(_ input: Input, weekly: Double, weight: Double) -> Proposal {
        if weekly > 0.005 * weight { return .calories(change: -100, reason: .gainingTooFast, weeklyKg: weekly) }
        if weekly >= input.plannedWeeklyKg * 0.25 { return .onPace(weeklyKg: weekly) }
        return input.flatChecks >= 1 ? .calories(change: 100, reason: .noGain, weeklyKg: weekly) : .waitForGain
    }

    static func calorieStep(_ target: Double) -> Double { target > 3_000 ? 150 : 100 }

    private static func days(_ start: Date, _ end: Date) -> Double { end.timeIntervalSince(start) / 86_400 }
}

/// What the checks changed on top of the first plan.
public struct PlanTuning: Equatable, Sendable {
    public var calories: Double
    public var steps: Int
    /// A break from the deficit.
    public var atMaintenance: Bool

    public init(calories: Double = 0, steps: Int = 0, atMaintenance: Bool = false) {
        self.calories = calories
        self.steps = steps
        self.atMaintenance = atMaintenance
    }
}
