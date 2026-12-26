import Domain
import Foundation
@testable import Persistence
import SwiftData
import Testing

@MainActor
struct PlanKeeperTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try AppStore.makeContainer(inMemory: true)
        try PlanStore.apply(PlanBuilder.build(SampleData.answers), answers: SampleData.answers, to: container.mainContext)
    }

    private func profile() throws -> Profile { try #require(try context.fetch(FetchDescriptor<Profile>()).first) }
    private func ago(_ days: Double) -> Date { .now.addingTimeInterval(-days * 86_400) }

    /// Four weeks on the plan with the weight falling by `weekly` kg, ending at `weight`.
    private func live(weekly: Double, endingAt weight: Double) throws {
        let profile = try profile()
        profile.planStartedAt = ago(28.5)
        try context.delete(model: WeighIn.self)
        for d in stride(from: 28.0, through: 0, by: -2) {
            context.insert(WeighIn(date: ago(d + 0.01), weightKg: weight - weekly * d / 7))
            context.insert(MealLog(day: ago(d + 0.01), mealName: "A", proteinG: 175, kcal: 0, asPlanned: true))
            context.insert(MealLog(day: ago(d + 1.01), mealName: "A", proteinG: 175, kcal: 0, asPlanned: true))
        }
        try context.save()
    }

    private func proposal() throws -> PlanCheck.Proposal? {
        PlanKeeper.proposal(profile: try profile(), weighIns: try context.fetch(FetchDescriptor<WeighIn>()), mealLogs: try context.fetch(FetchDescriptor<MealLog>()))
    }

    @Test func aFreshPlanHasNothingToCheck() throws {
        #expect(try proposal() == nil)
        #expect(try context.fetch(FetchDescriptor<WeighIn>()).map(\.weightKg) == [102])
        #expect(try profile().deficitSince != nil)
        #expect(abs(try profile().goalWeightKg - 96) < 0.6)
    }

    @Test func acceptingLowersCaloriesAndSurvivesNewAnswers() throws {
        try live(weekly: -0.1, endingAt: 101.6)
        let found = try #require(try proposal())
        guard case .calories(-100, .tooSlow, _) = found else { Issue.record("Got \(found)"); return }
        let kcal = try profile().calorieTarget, goals = try context.fetch(FetchDescriptor<Goal>()).map(\.targetDate).sorted()
        try PlanKeeper.answer(found, accepted: true, profile: try profile(), in: context)
        #expect(try profile().calorieTarget == kcal - 100)
        #expect(try proposal() == nil)
        #expect(try context.fetch(FetchDescriptor<Goal>()).map(\.targetDate).sorted() == goals)

        // Same goal, other days: the correction stays.
        var answers = try #require(try PlanStore.savedAnswers(in: context))
        answers.mealsPerDay = 3
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
        #expect(try profile().calorieTarget == kcal - 100)
        // Another goal starts clean.
        answers.goal = .stayFit
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
        #expect(try profile().calorieAdjustment == 0)
    }

    @Test func decliningChangesNothingForTwoWeeks() throws {
        try live(weekly: -0.1, endingAt: 101.6)
        let kcal = try profile().calorieTarget
        try PlanKeeper.answer(try #require(try proposal()), accepted: false, profile: try profile(), in: context)
        #expect(try profile().calorieTarget == kcal)
        #expect(try proposal() == nil)
    }

    @Test func threeKilosBringNewTargetsOnce() throws {
        try live(weekly: -0.5, endingAt: 98)
        let found = try #require(try proposal())
        guard case let .newWeight(weight) = found else { Issue.record("Got \(found)"); return }
        try PlanKeeper.answer(found, accepted: true, profile: try profile(), in: context)
        #expect(try profile().bodyWeightKg == weight)
        #expect(try profile().calorieTarget < 2_250)
        #expect(try proposal() == nil)
    }

    @Test func aBreakGoesToMaintenanceAndEnds() throws {
        let kcal = try profile().calorieTarget
        try PlanKeeper.answer(.maintenanceBreak, accepted: true, profile: try profile(), in: context)
        #expect(try profile().calorieTarget > kcal + 400)
        #expect(try proposal() == nil)
        try PlanKeeper.settle(in: context, now: .now.addingTimeInterval(15 * 86_400))
        #expect(try profile().calorieTarget == kcal)
        #expect(try profile().maintenanceUntil == nil)
    }

    @Test func plansWithEvenMealsGetTheNewShares() throws {
        let stored = FetchDescriptor<PlannedMeal>(sortBy: [SortDescriptor(\.order)])
        let meals = try context.fetch(stored)
        let target = try profile().proteinTargetG
        for meal in meals { meal.proteinG = (target / Double(meals.count)).rounded() + 1 }
        try PlanKeeper.settle(in: context)
        let after = try context.fetch(stored).map(\.proteinG)
        #expect(abs(after.reduce(0, +) - target) <= 1)
        #expect(after == MealIdeas.targets(for: meals.map(\.name), proteinG: target, kcal: try profile().calorieTarget).map(\.proteinG))
    }

    @Test func reachingTheGoalStartsTheNextOne() throws {
        try live(weekly: -0.5, endingAt: 95)
        let found = try #require(try proposal())
        guard case let .goalReached(weight) = found else { Issue.record("Got \(found)"); return }
        try PlanKeeper.start(.buildMuscle, at: weight, in: context)
        #expect(try profile().goal == .buildMuscle)
        #expect(try profile().deficitSince == nil)
        #expect(try profile().calorieTarget > 2_700)
        #expect(try proposal() == nil)
    }

    @Test func oneWeightPerDay() throws {
        try context.delete(model: WeighIn.self)
        let morning = Calendar.current.startOfDay(for: ago(3)).addingTimeInterval(7 * 3600)
        try PlanKeeper.add(fromHealth: [.init(date: morning.addingTimeInterval(3600), kg: 101), .init(date: morning, kg: 100)], in: context)
        #expect(try context.fetch(FetchDescriptor<WeighIn>()).map(\.weightKg) == [100])
        try PlanKeeper.log(99, on: morning.addingTimeInterval(7200), in: context)
        try PlanKeeper.add(fromHealth: [.init(date: morning, kg: 100)], in: context)
        #expect(try context.fetch(FetchDescriptor<WeighIn>()).map(\.weightKg) == [99])
    }
}
