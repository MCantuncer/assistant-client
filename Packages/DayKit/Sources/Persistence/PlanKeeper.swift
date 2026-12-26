import Domain
import Foundation
import SwiftData

extension Profile {
    /// What the checks changed on top of the answers.
    public var tuning: PlanTuning {
        PlanTuning(calories: calorieAdjustment, steps: extraSteps, atMaintenance: maintenanceUntil != nil)
    }

    /// The energy plan behind the targets, before any correction. Nil until the body numbers are known.
    var energy: EnergyPlan? {
        guard let sex = Sex(rawValue: sexRaw), birthYear > 0, heightCm > 0 else { return nil }
        let age = Calendar.current.component(.year, from: .now) - birthYear
        return EnergyPlan.make(
            body: BodyProfile(sex: sex, age: age, heightCm: heightCm, weightKg: bodyWeightKg), goal: goal, pace: Pace(rawValue: paceRaw) ?? .steady,
            experience: trainingLevel, movement: Movement(rawValue: movementRaw) ?? .someWalking,
            trainingHoursPerWeek: Double(trainingDaysPerWeek * sessionMinutes) / 60
        )
    }
}

/// Keeps the targets right for this person: weigh-ins in, one proposal at a time out.
public enum PlanKeeper {
    public static func proposal(profile: Profile, weighIns: [WeighIn], mealLogs: [MealLog], now: Date = .now) -> PlanCheck.Proposal? {
        // During a break at maintenance there is nothing to correct.
        guard let energy = profile.energy, let started = profile.planStartedAt, profile.maintenanceUntil == nil else { return nil }
        var input = PlanCheck.Input(
            goal: profile.goal, weighIns: weighIns.map { .init(date: $0.date, kg: $0.weightKg) }, now: now, startedAt: started,
            plannedWeeklyKg: energy.weeklyChangeKg, targetKcal: profile.calorieTarget, floorKcal: energy.floorKcal,
            planWeightKg: profile.declinedWeightKg > 0 ? profile.declinedWeightKg : profile.bodyWeightKg,
            proteinDays: proteinDays(mealLogs, target: profile.proteinTargetG, now: now)
        )
        input.checkedAt = profile.checkedAt
        input.goalWeightKg = profile.goalWeightKg > 0 ? profile.goalWeightKg : nil
        input.flatChecks = profile.flatChecks
        input.deficitSince = profile.deficitSince
        input.extraSteps = profile.extraSteps
        return PlanCheck.proposal(input)
    }

    /// Days in the last fourteen with at least 90% of the protein target.
    static func proteinDays(_ logs: [MealLog], target: Double, now: Date) -> Int {
        let calendar = Calendar.current
        guard target > 0, let start = calendar.date(byAdding: .day, value: -PlanCheck.everyDays, to: calendar.startOfDay(for: now)) else { return 0 }
        let days = Dictionary(grouping: logs.filter { $0.day >= start && $0.day <= now }) { calendar.startOfDay(for: $0.day) }
        return days.values.filter { $0.reduce(0) { $0 + $1.proteinG } >= target * 0.9 }.count
    }

    public static func answer(_ proposal: PlanCheck.Proposal, accepted: Bool, profile: Profile, in context: ModelContext, now: Date = .now) throws {
        switch proposal {
        case let .newWeight(weight):
            if accepted {
                profile.bodyWeightKg = weight
                profile.declinedWeightKg = 0
                profile.checkedAt = now
            } else {
                profile.declinedWeightKg = weight
            }
        case .maintenanceBreak:
            profile.deficitSince = now
            profile.checkedAt = now
            if accepted { profile.maintenanceUntil = Calendar.current.date(byAdding: .day, value: 14, to: now) }
        case let .calories(change, _, _):
            profile.checkedAt = now
            profile.flatChecks = 0
            if accepted { profile.calorieAdjustment += change }
        case let .moreSteps(steps):
            profile.checkedAt = now
            if accepted { profile.extraSteps += steps }
        case .waitForGain:
            profile.checkedAt = now
            profile.flatChecks += 1
        case .onPace, .holdNumbers, .needsWeighIns:
            profile.checkedAt = now
            profile.flatChecks = 0
        case .goalReached:
            break // Answered with `start(_:at:in:)`.
        }
        if accepted { try PlanStore.refreshTargets(in: context) }
        try context.save()
    }

    /// A new twelve weeks from today's weight, after a goal weight was reached.
    public static func start(_ goal: TrainingGoal, at weightKg: Double, in context: ModelContext) throws {
        guard var answers = try PlanStore.savedAnswers(in: context) else { return }
        if answers.goal != goal { answers.pace = .steady }
        answers.goal = goal
        answers.weightKg = weightKg
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
    }

    /// Ends a break that is over, and starts the clock for plans made before the checks existed.
    public static func settle(in context: ModelContext, now: Date = .now) throws {
        guard let profile = try context.fetch(FetchDescriptor<Profile>()).first, profile.hasBodyNumbers else { return }
        if profile.planStartedAt == nil, let energy = profile.energy {
            profile.planStartedAt = now
            profile.goalWeightKg = energy.weight(after: 12, from: profile.bodyWeightKg)
            profile.deficitSince = energy.weeklyChangeKg < 0 ? now : nil
        }
        if let end = profile.maintenanceUntil, end <= now {
            profile.maintenanceUntil = nil
            profile.deficitSince = now
            profile.checkedAt = now
            try PlanStore.refreshTargets(in: context)
        }
        // Plans made when every meal carried the same share get the snack's smaller one.
        let meals = try context.fetch(FetchDescriptor<PlannedMeal>(sortBy: [SortDescriptor(\.order)]))
        let shares = MealIdeas.targets(for: meals.map(\.name), proteinG: profile.proteinTargetG, kcal: profile.calorieTarget)
        if zip(meals, shares).contains(where: { $0.proteinG != $1.proteinG }) { try PlanStore.refreshTargets(in: context) }
        try context.save()
    }

    // MARK: Weigh-ins

    /// One weight per day: a typed one replaces the day's earlier one.
    public static func log(_ weightKg: Double, on date: Date = .now, in context: ModelContext) throws {
        for old in try context.fetch(FetchDescriptor<WeighIn>()) where Calendar.current.isDate(old.date, inSameDayAs: date) { context.delete(old) }
        context.insert(WeighIn(date: date, weightKg: weightKg))
        try context.save()
    }

    /// Adds Apple Health weights for days that have none yet. The first of a day counts, as the morning one.
    public static func add(fromHealth points: [WeightPoint], in context: ModelContext) throws {
        let calendar = Calendar.current
        var days = Set(try context.fetch(FetchDescriptor<WeighIn>()).map { calendar.startOfDay(for: $0.date) })
        for point in points.sorted(by: { $0.date < $1.date }) where days.insert(calendar.startOfDay(for: point.date)).inserted {
            context.insert(WeighIn(date: point.date, weightKg: point.kg, fromHealth: true))
        }
        try context.save()
    }

    /// Three mornings a week are enough. Asks in the morning, when the last two days have no weight and the week is short of three.
    public static func asksForWeighIn(profile: Profile, weighIns: [WeighIn], now: Date = .now) -> Bool {
        guard profile.goal.hasPace, profile.planStartedAt != nil, Calendar.current.component(.hour, from: now) < 12 else { return false }
        let ages = weighIns.map { Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: $0.date), to: now).day ?? 0 }
        return !ages.contains { $0 < 2 } && ages.filter { $0 < 7 }.count < 3
    }
}
