import Foundation
import Domain
import SwiftData

/// Saves a generated plan into SwiftData, replacing any earlier plan.
/// Logged history (sessions, sets, meals, closes) is never touched.
public enum PlanStore {
    public static func apply(_ plan: GeneratedPlan, answers: InterviewAnswers, to context: ModelContext) throws {
        let profile = try context.fetch(FetchDescriptor<Profile>()).first ?? {
            let p = Profile()
            context.insert(p)
            return p
        }()
        profile.goals = answers.goals
        profile.trainingDaysPerWeek = answers.daysPerWeek
        profile.equipmentSet = answers.equipment
        profile.sessionMinutes = answers.sessionMinutes
        profile.trainingTime = plan.trainingTime
        profile.trainingTimes = plan.trainingTimes
        profile.bodyWeightKg = answers.bodyWeightKg
        profile.tracksProtein = answers.tracksProtein
        profile.tracksCalories = answers.tracksCalories
        profile.mealsPerDay = answers.mealsPerDay
        profile.proteinTargetG = plan.proteinTargetG
        profile.calorieTarget = plan.calorieTarget
        profile.waterTargetMl = plan.waterTargetMl
        profile.workStart = answers.workStart
        profile.workEnd = answers.workEnd
        profile.wakeTime = answers.wakeTime
        profile.sleepTime = answers.sleepTime

        try context.delete(model: Routine.self)
        try context.delete(model: RoutineExercise.self)
        try context.delete(model: PlannedMeal.self)
        try context.delete(model: Allocation.self)
        try context.delete(model: Goal.self)

        // Keep exercises (and their working weights) that already exist.
        var exercises = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0) })
        for (index, r) in plan.routines.enumerated() {
            let routine = Routine(name: r.name, focus: r.focus, weekdays: r.weekdays, order: index)
            context.insert(routine)
            for (i, item) in r.items.enumerated() {
                guard let t = ExerciseLibrary.byKey(item.exerciseKey) else { continue }
                let exercise = exercises[t.key] ?? {
                    let e = Exercise(key: t.key, name: t.name, muscles: t.muscles, cues: t.cues, steps: t.steps,
                                     workingWeightKg: item.startWeightKg, incrementKg: t.increment)
                    context.insert(e)
                    exercises[t.key] = e
                    return e
                }()
                let re = RoutineExercise(order: i, exercise: exercise, sets: item.sets, repLow: item.repLow, repHigh: item.repHigh, restSeconds: item.restSeconds)
                context.insert(re)
                re.routine = routine
            }
        }

        for (i, m) in plan.meals.enumerated() {
            context.insert(PlannedMeal(name: m.name, detail: m.detail, time: m.time, proteinG: m.proteinG, kcal: m.kcal, order: i))
        }
        for (i, a) in plan.allocations.enumerated() {
            context.insert(Allocation(kind: a.kind, weeklyMinutes: a.weeklyMinutes, blockMinutes: a.blockMinutes, order: i))
        }
        let target = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: .now) ?? .now
        for (i, g) in plan.goals.enumerated() {
            context.insert(Goal(title: g.title, detail: g.detail, targetDate: target, order: i))
        }

        profile.onboardingDone = true
        try context.save()
    }
}
