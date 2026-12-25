import Foundation

/// The three goals for 12 weeks: an outcome, a training goal and a daily habit.
enum GoalWriter {
    static let weeks = 12

    static func goals(
        _ a: InterviewAnswers, body: BodyProfile, energy: EnergyPlan, nutrition: NutritionPlan, routines: [GeneratedPlan.RoutinePlan]
    ) -> [GeneratedPlan.GoalPlan] {
        let gain = liftGain(a.trainingLevel)
        let protein = GeneratedPlan.GoalPlan(title: "Hit \(Int(nutrition.proteinG)) g Protein", detail: "On 6 of 7 days.")
        let attendance = GeneratedPlan.GoalPlan(title: "Complete 85% of Your Sessions", detail: "A missed day is part of the plan.")

        switch a.goal ?? .stayFit {
        case .loseFat where energy.weeklyChangeKg < 0:
            return [
                .init(title: "Reach \(Int(energy.weight(after: weeks, from: body.weightKg).rounded())) kg",
                      detail: "About \(oneDecimal(-energy.weeklyChangeKg)) kg a week."),
                .init(title: "Keep Your Strength", detail: "Every main lift at its week 3 weight or more."),
                protein,
            ]
        case .buildMuscle:
            let change = energy.weeklyChangeKg * Double(weeks)
            let low = max(Int(change.rounded(.down)), 1)
            return [
                .init(title: "Gain \(low) to \(low + 1) kg", detail: "Slowly, so most of it is muscle."),
                .init(title: "Add \(gain) to Your Main Lifts", detail: "From your working weights in week 3."),
                protein,
            ]
        case .getStronger:
            let lifts = mainLifts(routines)
            return [
                .init(title: lifts.isEmpty ? "Add Reps to Your Main Moves" : "Add \(gain) to \(lifts.joined(separator: " and "))",
                      detail: "From where you are in week 3."),
                attendance,
                protein,
            ]
        case .loseFat, .stayFit:
            return [
                .init(title: "Train for 12 Weeks", detail: "On the \(a.trainingDays.count) days you chose."),
                attendance,
                .init(title: "Walk \(nutrition.stepGoal.formatted()) Steps", detail: "On 5 of 7 days."),
            ]
        }
    }

    static func oneDecimal(_ kg: Double) -> String { kg.formatted(.number.precision(.fractionLength(0...1))) }

    /// Newer lifters gain faster.
    private static func liftGain(_ level: Experience) -> String {
        switch level {
        case .new: "10%"
        case .some: "5%"
        case .experienced: "2.5%"
        }
    }

    private static func mainLifts(_ routines: [GeneratedPlan.RoutinePlan]) -> [String] {
        var names: [String] = []
        for item in routines.flatMap(\.items) where item.startWeightKg != nil {
            guard let lift = ExerciseLibrary.byKey(item.exerciseKey), lift.isMain, !names.contains(lift.name) else { continue }
            names.append(lift.name)
        }
        return Array(names.prefix(2))
    }
}
