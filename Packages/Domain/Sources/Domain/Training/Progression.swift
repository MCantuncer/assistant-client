import Foundation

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
    public static func nextWorkingWeight(current: Double?, increment: Double, plannedSets: Int, repHigh: Int, logged: [LoggedSet]) -> Double? {
        guard let current, increment > 0, plannedSets > 0 else { return nil }
        let atWeight = logged.filter { $0.weightKg >= current }
        guard atWeight.count >= plannedSets, atWeight.allSatisfy({ $0.reps >= repHigh }) else { return nil }
        return current + increment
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
