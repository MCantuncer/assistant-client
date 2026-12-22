import Foundation
import Testing
@testable import Domain

struct PlanBuilderTests {
    @Test(arguments: [2, 3, 4, 5, 6])
    func trainingDaysMatchAnswer(days: Int) {
        var a = InterviewAnswers()
        a.daysPerWeek = days
        let plan = PlanBuilder.build(a)
        let scheduled = plan.routines.flatMap(\.weekdays)
        #expect(scheduled.count == days)
        #expect(Set(scheduled).count == days)
    }

    @Test func splitsFollowDaysPerWeek() {
        var a = InterviewAnswers()
        a.daysPerWeek = 3
        #expect(PlanBuilder.build(a).splitName == "Full Body")
        a.daysPerWeek = 4
        #expect(PlanBuilder.build(a).routines.map(\.name) == ["Upper", "Lower"])
        a.daysPerWeek = 6
        #expect(PlanBuilder.build(a).routines.map(\.name) == ["Push", "Pull", "Legs"])
    }

    @Test(arguments: Equipment.allCases)
    func exercisesMatchEquipment(equipment: Equipment) throws {
        var a = InterviewAnswers()
        a.equipment = [equipment]
        a.daysPerWeek = 4
        let plan = PlanBuilder.build(a)
        for item in plan.routines.flatMap(\.items) {
            let t = try #require(ExerciseLibrary.byKey(item.exerciseKey))
            #expect(t.equipment.contains(equipment), "\(t.name) needs other equipment")
        }
        #expect(plan.routines.allSatisfy { !$0.items.isEmpty })
    }

    @Test func sessionLengthSetsExerciseCount() {
        var a = InterviewAnswers()
        a.sessionMinutes = 30
        #expect(PlanBuilder.build(a).routines.allSatisfy { $0.items.count <= 3 })
        a.sessionMinutes = 75
        #expect(PlanBuilder.build(a).routines.contains { $0.items.count >= 5 })
    }

    @Test func noDuplicateExerciseInARoutine() {
        for equipment in Equipment.allCases {
            for days in 2...6 {
                var a = InterviewAnswers()
                a.equipment = [equipment]
                a.daysPerWeek = days
                a.sessionMinutes = 75
                for r in PlanBuilder.build(a).routines {
                    let keys = r.items.map(\.exerciseKey)
                    #expect(Set(keys).count == keys.count)
                }
            }
        }
    }

    @Test func strengthGoalUsesLowReps() {
        var a = InterviewAnswers()
        a.goals = [.getStronger]
        let main = PlanBuilder.build(a).routines[0].items[0]
        #expect(main.repLow == 4 && main.repHigh == 6)
        #expect(main.sets == 4)
    }

    @Test func nutritionTargetsScaleWithWeight() {
        var a = InterviewAnswers()
        a.bodyWeightKg = 80
        a.goals = [.buildMuscle]
        let plan = PlanBuilder.build(a)
        #expect(plan.proteinTargetG == 160)
        #expect(plan.waterTargetMl == 2800)
        #expect(plan.calorieTarget == 0)
        #expect(plan.meals.count == 3)
        #expect(abs(plan.meals.reduce(0) { $0 + $1.proteinG } - 160) <= 3)
    }

    @Test func caloriesOnlyWhenTracked() {
        var a = InterviewAnswers()
        a.tracksCalories = true
        a.mealsPerDay = 4
        let plan = PlanBuilder.build(a)
        #expect(plan.calorieTarget > 0)
        #expect(plan.meals.count == 4)
    }

    @Test func focusAllocationsInMinutes() {
        let plan = PlanBuilder.build(InterviewAnswers())
        #expect(plan.allocations.map(\.weeklyMinutes) == [900, 300])
        #expect(plan.allocations.first?.blockMinutes == 90)
    }

    @Test func threeGoals() {
        #expect(PlanBuilder.build(InterviewAnswers()).goals.count == 3)
    }

    @Test func startWeightsRoundToIncrement() {
        #expect(PlanBuilder.roundWeight(47.3, increment: 2.5) == 47.5)
        #expect(PlanBuilder.roundWeight(0.4, increment: 2.5) == 2.5)
    }

    @Test func severalGoalsTakeTheHighestProteinAndASlowCut() {
        var a = InterviewAnswers()
        a.goals = [.buildMuscle, .loseFat]
        a.tracksCalories = true
        let plan = PlanBuilder.build(a)
        #expect(plan.proteinTargetG == PlanBuilder.proteinTarget(goal: .loseFat, weightKg: a.bodyWeightKg))
        #expect(plan.calorieTarget == ((a.bodyWeightKg * 31 * 0.9) / 50).rounded() * 50)
        #expect(a.goal == .buildMuscle)
    }

    @Test func severalEquipmentPicksTheStrongestOption() throws {
        var a = InterviewAnswers()
        a.equipment = [.bodyweight, .gym]
        let keys = PlanBuilder.build(a).routines.flatMap(\.items).map(\.exerciseKey)
        #expect(keys.contains("back-squat"))
        #expect(!keys.contains("air-squat"))
    }

    @Test func severalTrainingTimesComeEarliestFirst() {
        var a = InterviewAnswers()
        a.trainingTimes = [.evening, .morning]
        let plan = PlanBuilder.build(a)
        #expect(plan.trainingTimes == [a.wakeTime + 30, a.workEnd + 30])
        #expect(plan.trainingTime == a.wakeTime + 30)
    }
}
