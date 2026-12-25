import Foundation
import Testing
@testable import Domain

struct PlanCheckTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func day(_ n: Double) -> Date { start.addingTimeInterval(n * 86_400) }

    /// Weighs in every other morning; the scale moves `weekly` kg a week with a little noise.
    private func scale(weekly: Double, from kg: Double = 102, days: Int) -> [WeightPoint] {
        stride(from: 0, to: days, by: 2).map { .init(date: day(Double($0)), kg: kg + weekly * Double($0) / 7 + ($0 % 4 == 0 ? 0.3 : -0.3)) }
    }

    private func input(_ goal: TrainingGoal = .loseFat, weekly: Double, days: Int = 28, protein: Int = 12) -> PlanCheck.Input {
        let points = scale(weekly: weekly, days: days)
        var input = PlanCheck.Input(
            goal: goal, weighIns: points, now: day(Double(days)), startedAt: start, plannedWeeklyKg: goal == .loseFat ? -0.5 : 0.25,
            targetKcal: 2_250, floorKcal: 2_100, planWeightKg: WeightTrend(points, now: day(Double(days))).current ?? 102, proteinDays: protein
        )
        input.checkedAt = days > 28 ? day(Double(days) - 14) : nil
        return input
    }

    @Test func theFirstCheckComesAfterFourWeeks() {
        #expect(PlanCheck.proposal(input(weekly: 0, days: 26)) == nil)
        #expect(PlanCheck.proposal(input(weekly: 0, days: 28)) != nil)
        #expect(PlanCheck.proposal(input(.stayFit, weekly: 0)) == nil)
    }

    @Test func fatLossIsCorrectedTowardThePace() {
        func check(_ weekly: Double, protein: Int = 12, target: Double = 2_250) -> PlanCheck.Proposal? {
            var i = input(weekly: weekly, protein: protein)
            i.targetKcal = target
            return PlanCheck.proposal(i)
        }
        if case .onPace = check(-0.5) {} else { Issue.record("on pace") }
        if case .onPace = check(-0.8) {} else { Issue.record("faster and safe") }
        if case .calories(100, .tooFast, _) = check(-1.3) {} else { Issue.record("too fast") }
        if case .calories(-100, .tooSlow, _) = check(-0.1) {} else { Issue.record("too slow") }
        if case .calories(-150, .tooSlow, _) = check(-0.1, target: 3_200) {} else { Issue.record("bigger step") }
        if case .calories(-50, .tooSlow, _) = check(-0.1, target: 2_150) {} else { Issue.record("stops at the floor") }
        #expect(check(-0.1, protein: 6) == .holdNumbers(proteinDays: 6))
        #expect(check(-0.1, target: 2_100) == .moreSteps(1_000))
    }

    @Test func gainingIsCorrectedOnBothSides() {
        if case .calories(-100, .gainingTooFast, _) = PlanCheck.proposal(input(.buildMuscle, weekly: 0.8)) {} else { Issue.record("too fast") }
        if case .onPace = PlanCheck.proposal(input(.buildMuscle, weekly: 0.25)) {} else { Issue.record("on pace") }
        var flat = input(.buildMuscle, weekly: 0)
        #expect(PlanCheck.proposal(flat) == .waitForGain)
        flat.flatChecks = 1
        if case .calories(100, .noGain, _) = PlanCheck.proposal(flat) {} else { Issue.record("no gain twice") }
    }

    @Test func fewWeighInsChangeNothing() {
        var i = input(weekly: 0)
        i.weighIns = Array(i.weighIns.suffix(3))
        #expect(PlanCheck.proposal(i) == .needsWeighIns)
    }

    @Test func weightGoalAndLongDeficitsComeFirst() {
        var i = input(weekly: -0.5)
        i.planWeightKg = 104.5
        if case .newWeight = PlanCheck.proposal(i) {} else { Issue.record("new weight") }
        i.goalWeightKg = 101
        if case .goalReached = PlanCheck.proposal(i) {} else { Issue.record("goal") }
        var long = input(weekly: -0.5, days: 84)
        #expect(PlanCheck.proposal(long) != .maintenanceBreak)
        long.deficitSince = start
        #expect(PlanCheck.proposal(long) == .maintenanceBreak)
    }

    @Test func tuningMovesCaloriesMealsAndSteps() {
        let a = PlanBuilderTests.example
        let base = PlanBuilder.build(a)
        let less = PlanBuilder.build(a, tuning: .init(calories: -100, steps: 1_000))
        #expect(less.energy.targetKcal == base.energy.targetKcal - 100)
        #expect(less.nutrition.stepGoal == base.nutrition.stepGoal + 1_000)
        #expect(less.nutrition.proteinG == base.nutrition.proteinG)
        #expect(less.meals[0].kcal < base.meals[0].kcal)
        #expect(less.routines == base.routines)
        #expect(PlanBuilder.build(a, tuning: .init(calories: -2_000)).energy.targetKcal == base.energy.floorKcal)
        #expect(PlanBuilder.build(a, tuning: .init(atMaintenance: true)).energy.targetKcal == EnergyPlan.round50(base.energy.maintenanceKcal))
    }
}
