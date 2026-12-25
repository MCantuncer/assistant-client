import Foundation

/// Daily protein, fat, carbohydrate, water and steps.
public struct NutritionPlan: Equatable, Sendable {
    public let proteinG: Double
    public let fatG: Double
    public let carbsG: Double
    public let waterRestDayMl: Double
    public let waterTrainingDayMl: Double
    public let stepGoal: Int

    public static func make(
        body: BodyProfile, goal: TrainingGoal, pace: Pace, targetKcal: Double, movement: Movement, averageSteps: Int?, extraSteps: Int = 0
    ) -> NutritionPlan {
        let protein = round5(proteinPerKg(goal: goal, pace: pace) * body.referenceWeightKg)
        let fat = round5(max(targetKcal * 0.25 / 9, 0.6 * body.referenceWeightKg))
        let carbs = round5(max(targetKcal - protein * 4 - fat * 9, 0) / 4)
        let water: Double = body.sex == .male ? 2_000 : 1_600
        return NutritionPlan(
            proteinG: protein, fatG: fat, carbsG: carbs,
            waterRestDayMl: water, waterTrainingDayMl: water + 500,
            stepGoal: stepGoal(goal: goal, average: averageSteps ?? movement.typicalSteps) + extraSteps
        )
    }

    /// Grams per kilogram of reference weight.
    public static func proteinPerKg(goal: TrainingGoal, pace: Pace) -> Double {
        switch goal {
        case .loseFat: pace == .fast ? 2.2 : 2.0
        case .buildMuscle, .getStronger: 1.8
        case .stayFit: 1.6
        }
    }

    /// A thousand more than the user walks now, up to 8,000 (10,000 to lose fat).
    /// Someone already above the cap keeps their own average.
    public static func stepGoal(goal: TrainingGoal, average: Int) -> Int {
        let cap = goal == .loseFat ? 10_000 : 8_000
        let rounded = Int((Double(average) / 500).rounded()) * 500
        return max(min(rounded + 1_000, cap), min(rounded, 15_000))
    }

    static func round5(_ grams: Double) -> Double { (grams / 5 + 1e-6).rounded() * 5 }
}
