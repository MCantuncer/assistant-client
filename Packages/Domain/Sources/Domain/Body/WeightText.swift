import Foundation

/// Weights in the user's unit: pounds in the United States, kilograms everywhere else.
public struct WeightText: Sendable {
    public let metric: Bool

    public init(metric: Bool = Locale.current.measurementSystem != .us) {
        self.metric = metric
    }

    private var unit: String { metric ? "kg" : "lb" }
    private func converted(_ kg: Double) -> Double { metric ? kg : kg * NumberEntry.poundsPerKg }

    /// "96 kg"
    public func whole(_ kg: Double) -> String { "\(Int(converted(kg).rounded())) \(unit)" }

    /// "0.5 kg", the size of a weekly change to the nearest 0.05.
    public func weekly(_ kg: Double) -> String {
        "\(((abs(converted(kg)) * 20).rounded() / 20).formatted(.number.precision(.fractionLength(0...2)))) \(unit)"
    }

    /// "2 to 3 kg"
    public func range(_ kg: Double) -> String {
        let parts = rangeParts(kg)
        return "\(parts.low) to \(parts.high)"
    }

    /// "2" and "3 kg": the ends of `range`, for sentences in other languages.
    public func rangeParts(_ kg: Double) -> (low: String, high: String) {
        let low = max(Int(converted(kg).rounded(.down)), 1)
        return ("\(low)", "\(low + 1) \(unit)")
    }
}
