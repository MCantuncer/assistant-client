import Foundation

/// The one answer after the last set of an exercise: how many more reps were possible.
public enum RepsLeft: String, CaseIterable, Identifiable, Sendable {
    case none, oneOrTwo, threeOrMore
    public var id: String { rawValue }

    /// Effort on the usual ten-point scale, as stored with the set.
    public var rpe: Double {
        switch self {
        case .none: 10
        case .oneOrTwo: 8.5
        case .threeOrMore: 7
        }
    }

    public init(rpe: Double) {
        self = rpe >= 9.5 ? .none : rpe >= 7.5 ? .oneOrTwo : .threeOrMore
    }
}

/// Double progression: when every planned set reaches the top of the rep range
/// at the working weight, the next session adds the smallest step of weight.
public enum Progression {
    public struct LoggedSet: Equatable, Sendable {
        public var weightKg: Double
        public var reps: Int

        public init(weightKg: Double, reps: Int) {
            self.weightKg = weightKg
            self.reps = reps
        }
    }

    /// The new working weight after a session, or nil when it stays the same.
    /// - Parameters:
    ///   - quickReps: a lower rep count that is already enough, for new lifters on heavy lifts.
    ///   - repsLeft: three or more reps left at the top of the range moves up two steps.
    public static func nextWorkingWeight(
        current: Double?, increment: Double, plannedSets: Int, repHigh: Int, logged: [LoggedSet], quickReps: Int? = nil, repsLeft: RepsLeft? = nil
    ) -> Double? {
        guard let current, increment > 0, plannedSets > 0 else { return nil }
        let atWeight = logged.filter { $0.weightKg >= current }
        guard atWeight.count >= plannedSets, atWeight.allSatisfy({ $0.reps >= quickReps ?? repHigh }) else { return nil }
        let isEasy = repsLeft == .threeOrMore && atWeight.allSatisfy { $0.reps >= repHigh }
        return current + increment * (isEasy ? 2 : 1)
    }

    /// New lifters move a heavy lift up from the middle of the rep range, because early gains come fast.
    public static func quickReps(level: Experience?, isMain: Bool, repLow: Int, repHigh: Int) -> Int? {
        level == .new && isMain ? (repLow + repHigh + 1) / 2 : nil
    }

    /// A share of the weight, rounded down to a step and always at least one step lighter.
    public static func lowered(_ weightKg: Double, to share: Double, step: Double) -> Double {
        let step = max(step, 0.5)
        let lower = min((weightKg * share / step + 0.001).rounded(.down) * step, weightKg - step)
        return lower > 0 ? lower : weightKg
    }

    /// Heaviest weight lifted in a session; the working weight follows it if higher.
    public static func topWeight(_ logged: [LoggedSet]) -> Double? {
        logged.map(\.weightKg).max()
    }

    /// Estimated one-rep max (Epley), used to spot records.
    public static func estimatedMax(weightKg: Double, reps: Int) -> Double {
        guard reps > 0 else { return 0 }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }

    /// True when a set beats every earlier set of the exercise.
    public static func isRecord(_ set: LoggedSet, previous: [LoggedSet]) -> Bool {
        guard set.weightKg > 0 else { return false }
        let best = previous.map { estimatedMax(weightKg: $0.weightKg, reps: $0.reps) }.max() ?? 0
        return !previous.isEmpty && estimatedMax(weightKg: set.weightKg, reps: set.reps) > best
    }
}
