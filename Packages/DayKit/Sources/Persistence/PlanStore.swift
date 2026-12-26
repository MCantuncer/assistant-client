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
        let before = (goal: profile.goal, level: profile.trainingLevel, isTrained: profile.planVersion >= 2)
        write(plan, answers, to: profile)
        // Extra sets belong to a goal and a level: another one starts from its own first week.
        if !before.isTrained || before.goal != profile.goal || before.level != profile.trainingLevel {
            profile.setGrowthRounds = 0
            profile.setsGrownAt = .now
        }
        startChecks(plan, profile, isNew: !before.isTrained || before.goal != profile.goal || profile.planStartedAt == nil)
        if !before.isTrained, let weight = answers.weightKg { context.insert(WeighIn(date: .now, weightKg: weight)) }
        let sets = grownSets(plan, rounds: profile.setGrowthRounds, sessionMinutes: profile.sessionMinutes)
        let swaps = Swap.all(profile)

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
                let key = swaps.first { $0.routine == r.name && $0.planned == item.exerciseKey }.map(\.chosen).flatMap { chosen in
                    let others = Set(r.items.map(\.exerciseKey))
                    return ExerciseLibrary.alternatives(to: item.exerciseKey, in: others, equipment: profile.equipmentSet,
                                                        level: profile.trainingLevel, avoiding: profile.carefulJoints)
                        .contains { $0.key == chosen } ? chosen : nil
                } ?? item.exerciseKey
                guard let t = ExerciseLibrary.byKey(key) else { continue }
                let start = key == item.exerciseKey ? item.startWeightKg : nil
                let exercise = exercises[t.key] ?? {
                    let e = Exercise(t, workingWeightKg: start)
                    context.insert(e)
                    exercises[t.key] = e
                    return e
                }()
                exercise.name = t.name
                exercise.muscles = t.muscles
                exercise.cues = t.cues
                exercise.steps = t.steps
                exercise.incrementKg = t.increment
                if !trained.contains(t.key), guessedWeights || start != nil { exercise.workingWeightKg = start }
                let re = RoutineExercise(order: i, exercise: exercise, sets: sets[r.name + item.exerciseKey] ?? item.sets, repLow: item.repLow,
                                         repHigh: item.repHigh, restSeconds: item.restSeconds, isMain: item.isMain)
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
        // The plan comes from the answers alone; what the checks corrected goes on top.
        if profile.tuning != PlanTuning() { try refreshTargets(in: context) }
        try context.save()
    }

    private static func startChecks(_ plan: GeneratedPlan, _ profile: Profile, isNew: Bool) {
        profile.goalWeightKg = plan.energy.weight(after: 12, from: profile.bodyWeightKg)
        profile.declinedWeightKg = 0
        guard isNew else {
            profile.checkedAt = .now
            return
        }
        profile.planStartedAt = .now
        profile.checkedAt = nil
        profile.calorieAdjustment = 0
        profile.extraSteps = 0
        profile.flatChecks = 0
        profile.maintenanceUntil = nil
        profile.deficitSince = plan.energy.weeklyChangeKg < 0 ? .now : nil
    }

    /// Calculates calories, protein, steps and meals again, and leaves training and goals alone.
    static func refreshTargets(in context: ModelContext) throws {
        guard let profile = try context.fetch(FetchDescriptor<Profile>()).first, profile.hasBodyNumbers,
              let answers = try savedAnswers(in: context) else { return }
        let plan = PlanBuilder.build(answers, tuning: profile.tuning)
        writeTargets(plan, to: profile)
        let meals = try context.fetch(FetchDescriptor<PlannedMeal>(sortBy: [SortDescriptor(\.order)]))
        for (meal, new) in zip(meals, plan.meals) {
            meal.detail = new.detail
            meal.proteinG = new.proteinG
            meal.kcal = new.kcal
        }
    }

    private static func writeTargets(_ plan: GeneratedPlan, to profile: Profile) {
        profile.proteinTargetG = plan.nutrition.proteinG
        profile.fatTargetG = plan.nutrition.fatG
        profile.carbsTargetG = plan.nutrition.carbsG
        profile.calorieTarget = plan.energy.targetKcal
        profile.stepGoal = plan.nutrition.stepGoal
    }

    /// The plan's sets after the rounds of growth the user already earned.
    private static func grownSets(_ plan: GeneratedPlan, rounds: Int, sessionMinutes: Int) -> [String: Int] {
        let times = Dictionary(uniqueKeysWithValues: plan.routines.map { ($0.name, $0.weekdays.count) })
        var slots = plan.growthSlots
        for _ in 0..<rounds { slots = SetGrowth.grow(slots, timesPerWeek: times, scheme: plan.scheme, sessionMinutes: sessionMinutes) }
        return Dictionary(slots.map { ($0.routine + $0.exerciseKey, $0.sets) }, uniquingKeysWith: { first, _ in first })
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
        writeTargets(plan, to: profile)
        profile.waterTargetMl = plan.nutrition.waterRestDayMl
        profile.waterTrainingDayMl = plan.nutrition.waterTrainingDayMl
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
