import Foundation

/// "Find Your Weight": a few light sets that lead to a working weight, one question after each.
public enum WeightFinder {
    public enum Feel: String, CaseIterable, Identifiable, Sendable {
        /// Five or more reps left, two to four left, one or none left.
        case easy, good, hard
        public var id: String { rawValue }
    }

    public struct Step: Equatable, Sendable {
        public let weightKg: Double
        /// The search is over and this is the working weight.
        public let found: Bool
    }

    /// Reps to do in every search set.
    public static let reps = 8
    public static let maxSets = 4

    /// What to do after search set number `set` (1 is the first).
    public static func next(after weightKg: Double, feel: Feel, set: Int, increment: Double) -> Step {
        let step = max(increment, 0.5)
        switch feel {
        case .good:
            return Step(weightKg: weightKg, found: true)
        case .hard:
            let lighter = min((weightKg * 0.9 / step).rounded(.down) * step, weightKg - step)
            return Step(weightKg: max(lighter, 0), found: true)
        case .easy:
            guard set < maxSets else { return Step(weightKg: weightKg, found: true) }
            return Step(weightKg: max((weightKg * 1.2 / step).rounded() * step, weightKg + step), found: false)
        }
    }
}
