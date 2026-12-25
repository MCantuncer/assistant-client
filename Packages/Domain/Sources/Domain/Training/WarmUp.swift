import Foundation

/// Light sets before the first heavy lift. Shown, never logged.
public enum WarmUp {
    public struct Step: Equatable, Sendable {
        public let weightKg: Double
        public let reps: Int
    }

    public static func steps(for workingWeightKg: Double, increment: Double) -> [Step] {
        let step = max(increment, 0.5)
        var steps: [Step] = []
        for (share, reps) in [(0.5, 8), (0.7, 4), (0.85, 2)] {
            let weight = (workingWeightKg * share / step).rounded(.down) * step
            guard weight > (steps.last?.weightKg ?? 0), weight < workingWeightKg else { continue }
            steps.append(Step(weightKg: weight, reps: reps))
        }
        return steps
    }
}
