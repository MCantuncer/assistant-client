import Foundation

/// A first working weight from a lift the user already knows. Never from body weight.
public enum StartWeight {
    /// The lifts asked in onboarding.
    public static let askedLifts = ["back-squat", "bench-press", "romanian-deadlift", "overhead-press"]

    /// The asked lifts that this plan can contain, so nobody types a number that goes nowhere.
    public static func lifts(for a: InterviewAnswers) -> [ExerciseTemplate] {
        guard a.trainingLevel != .new else { return [] }
        let planned = Set(PlanBuilder.build(a).routines.flatMap(\.items).map(\.exerciseKey))
        return askedLifts.filter(planned.contains).compactMap(ExerciseLibrary.byKey)
    }

    /// The estimated maximum brought back to the plan's reps plus the reps to leave in the tank,
    /// 5% lighter for the first week, rounded down to a weight that exists.
    public static func from(_ lift: InterviewAnswers.KnownLift, reps: ClosedRange<Int>, repsLeft: Int, increment: Double) -> Double? {
        guard lift.weightKg > 0, lift.reps > 0, increment > 0 else { return nil }
        let max = Progression.estimatedMax(weightKg: lift.weightKg, reps: lift.reps)
        let middle = (reps.lowerBound + reps.upperBound) / 2
        let working = max / (1 + Double(middle + repsLeft) / 30)
        return floor(working * 0.95 / increment) * increment
    }
}
