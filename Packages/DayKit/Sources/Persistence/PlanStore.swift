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
        let guessedWeights = profile.planVersion < 2
        write(plan, answers, to: profile)

        try context.delete(model: Routine.self)
        try context.delete(model: RoutineExercise.self)
        try context.delete(model: PlannedMeal.self)
        try context.delete(model: Allocation.self)
        try context.delete(model: Goal.self)

        // Keep exercises (and their working weights) that already exist. Weights guessed from body
        // weight by the first plans go away, unless the lift was trained with them.
        let trained = Set(try context.fetch(FetchDescriptor<SetLog>()).map(\.exerciseKey))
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
                exercise.name = t.name
                exercise.muscles = t.muscles
                exercise.cues = t.cues
                exercise.steps = t.steps
                exercise.incrementKg = t.increment
                if !trained.contains(t.key), guessedWeights || item.startWeightKg != nil { exercise.workingWeightKg = item.startWeightKg }
                let re = RoutineExercise(order: i, exercise: exercise, sets: item.sets, repLow: item.repLow, repHigh: item.repHigh,
                                         restSeconds: item.restSeconds, isMain: item.isMain)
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

    private static func write(_ plan: GeneratedPlan, _ answers: InterviewAnswers, to profile: Profile) {
        profile.sexRaw = answers.sex?.rawValue ?? ""
        profile.birthYear = answers.birthYear ?? 0
        profile.heightCm = answers.heightCm ?? 0
        if let weight = answers.weightKg { profile.bodyWeightKg = weight }
        profile.movementRaw = answers.movement?.rawValue ?? ""
        profile.averageSteps = answers.averageSteps ?? 0
        profile.goals = [answers.goal ?? .stayFit]
        profile.paceRaw = answers.effectivePace.rawValue
        profile.hasHealthLimit = answers.hasHealthLimit ?? false
        profile.experienceRaw = answers.experience?.rawValue ?? ""
        profile.trainingDaysPerWeek = answers.trainingDays.count
        profile.trainingTime = plan.trainingTime
        profile.trainingTimes = plan.trainingTimes
        profile.sessionMinutes = answers.sessionMinutes
        profile.equipmentSet = answers.equipment
        profile.carefulJointsRaw = Joint.allCases.filter(answers.carefulJoints.contains).map(\.rawValue)
        profile.planVersion = 2
        profile.eatingRaw = (answers.eating ?? .everything).rawValue
        profile.mealsPerDay = plan.meals.count
        profile.proteinTargetG = plan.nutrition.proteinG
        profile.fatTargetG = plan.nutrition.fatG
        profile.carbsTargetG = plan.nutrition.carbsG
        profile.calorieTarget = plan.energy.targetKcal
        profile.waterTargetMl = plan.nutrition.waterRestDayMl
        profile.waterTrainingDayMl = plan.nutrition.waterTrainingDayMl
        profile.stepGoal = plan.nutrition.stepGoal
        profile.workDaysRaw = PlanBuilder.ordered(answers.workDays)
        profile.workStart = answers.workStart
        profile.workEnd = answers.workEnd
        profile.wakeTime = answers.wakeTime
        profile.sleepTime = answers.sleepTime
    }

    /// The answers behind the saved plan, so changing one does not mean typing all of them again.
    /// Questions the saved plan never asked stay unanswered.
    public static func savedAnswers(in context: ModelContext) throws -> InterviewAnswers? {
        guard let profile = try context.fetch(FetchDescriptor<Profile>()).first else { return nil }
        var a = InterviewAnswers()
        a.weightKg = profile.bodyWeightKg
        a.sessionMinutes = profile.sessionMinutes
        a.equipment = profile.equipmentSet
        a.workStart = profile.workStart
        a.workEnd = profile.workEnd
        a.wakeTime = profile.wakeTime
        a.sleepTime = profile.sleepTime
        a.workDays = profile.workDays
        let weekdays = Set(try context.fetch(FetchDescriptor<Routine>()).flatMap(\.weekdays))
        if (2...6).contains(weekdays.count) { a.trainingDays = weekdays }
        let kinds = try context.fetch(FetchDescriptor<Allocation>(sortBy: [SortDescriptor(\.order)]))
        if !kinds.isEmpty { a.focusKinds = kinds.map { .init(name: $0.kind, weeklyHours: $0.weeklyMinutes / 60) } }

        guard profile.hasBodyNumbers else { return a }
        a.sex = Sex(rawValue: profile.sexRaw)
        a.birthYear = profile.birthYear
        a.heightCm = profile.heightCm
        a.movement = Movement(rawValue: profile.movementRaw)
        a.averageSteps = profile.averageSteps > 0 ? profile.averageSteps : nil
        a.goal = profile.goal
        a.pace = Pace(rawValue: profile.paceRaw) ?? .steady
        a.hasHealthLimit = profile.hasHealthLimit
        a.experience = Experience(rawValue: profile.experienceRaw)
        a.carefulJoints = Set(profile.carefulJointsRaw.compactMap(Joint.init(rawValue:)))
        a.eating = profile.eating
        a.mealsPerDay = profile.mealsPerDay
        a.trainingTimes = Set(InterviewAnswers.TrainingTime.allCases.filter { profile.trainingTimes.contains(PlanBuilder.trainingMinute($0, a)) })
        if a.trainingTimes.isEmpty { a.trainingTimes = [.evening] }
        return a
    }
}
