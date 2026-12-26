import Foundation

/// The three goals for 12 weeks: an outcome, a training goal and a daily habit.
/// Titles and details are stored in English; titles with numbers come from `formats`.
public enum GoalWriter {
    static let weeks = 12

    /// Every format a goal title or detail can come from, the more specific ones first.
    public static let formats = [
        "Hit %@ g Protein",
        "Reach %@",
        "About %@ a week.",
        "Gain %@ to %@",
        "Add %@ to Your Main Lifts",
        "Add %@ to %@",
        "On the %@ days you chose.",
        "Walk %@ Steps"
    ]

    /// Goal text without parts that change.
    public static let fixedTexts = [
        "On 6 of 7 days.", "Complete 85% of Your Sessions", "A missed day is part of the plan.", "Keep Your Strength",
        "Every main lift at its week 3 weight or more.", "Slowly, so most of it is muscle.", "From your working weights in week 3.",
        "Add Reps to Your Main Moves", "From where you are in week 3.", "Train for 12 Weeks", "On 5 of 7 days."
    ]

    /// Joins lift names in a title. The app splits on it to show the names in its language.
    public static let liftSeparator = " and "

    static func goals(
        _ a: InterviewAnswers, body: BodyProfile, energy: EnergyPlan, nutrition: NutritionPlan, routines: [GeneratedPlan.RoutinePlan],
        weights: WeightText = WeightText()
    ) -> [GeneratedPlan.GoalPlan] {
        let gain = liftGain(a.trainingLevel)
        let protein = goal(Phrase("Hit %@ g Protein", "\(Int(nutrition.proteinG))"), "On 6 of 7 days.")
        let attendance = goal("Complete 85% of Your Sessions", "A missed day is part of the plan.")

        switch a.goal ?? .stayFit {
        case .loseFat where energy.weeklyChangeKg < 0:
            return [
                goal(Phrase("Reach %@", weights.whole(energy.weight(after: weeks, from: body.weightKg))),
                     Phrase("About %@ a week.", weights.weekly(energy.weeklyChangeKg))),
                goal("Keep Your Strength", "Every main lift at its week 3 weight or more."),
                protein
            ]
        case .buildMuscle:
            let range = weights.rangeParts(energy.weeklyChangeKg * Double(weeks))
            return [
                goal(Phrase("Gain %@ to %@", range.low, range.high), "Slowly, so most of it is muscle."),
                goal(Phrase("Add %@ to Your Main Lifts", gain), "From your working weights in week 3."),
                protein
            ]
        case .getStronger:
            let lifts = mainLifts(routines)
            return [
                goal(lifts.isEmpty ? Phrase("Add Reps to Your Main Moves") : Phrase("Add %@ to %@", gain, lifts.joined(separator: liftSeparator)),
                     "From where you are in week 3."),
                attendance,
                protein
            ]
        case .loseFat, .stayFit:
            return [
                goal("Train for 12 Weeks", Phrase("On the %@ days you chose.", "\(a.trainingDays.count)")),
                attendance,
                goal(Phrase("Walk %@ Steps", nutrition.stepGoal.formatted()), "On 5 of 7 days.")
            ]
        }
    }

    private static func goal(_ title: Phrase, _ detail: Phrase) -> GeneratedPlan.GoalPlan {
        GeneratedPlan.GoalPlan(title: title.english, detail: detail.english)
    }

    private static func goal(_ title: Phrase, _ detail: String) -> GeneratedPlan.GoalPlan { goal(title, Phrase(detail)) }
    private static func goal(_ title: String, _ detail: Phrase) -> GeneratedPlan.GoalPlan { goal(Phrase(title), detail) }
    private static func goal(_ title: String, _ detail: String) -> GeneratedPlan.GoalPlan { goal(Phrase(title), Phrase(detail)) }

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
        for item in routines.flatMap(\.items) where item.isMain {
            guard let lift = ExerciseLibrary.byKey(item.exerciseKey), lift.isWeighted, !names.contains(lift.name) else { continue }
            names.append(lift.name)
        }
        return Array(names.prefix(2))
    }
}
