import Foundation
import Testing
@testable import Domain

struct PlanBuilderTests {
    @Test(arguments: [2, 3, 4, 5, 6])
    func trainingDaysMatchAnswer(days: Int) {
        var a = InterviewAnswers()
        a.trainingDays = Set(2...(days + 1))
        let plan = PlanBuilder.build(a)
        let scheduled = plan.routines.flatMap(\.weekdays)
        #expect(scheduled.count == days)
        #expect(Set(scheduled).count == days)
    }

    @Test func splitsFollowDaysPerWeek() {
        var a = InterviewAnswers()
        a.trainingDays = Set(2...4)
        #expect(PlanBuilder.build(a).splitName == "Full Body")
        a.trainingDays = Set(2...5)
        #expect(PlanBuilder.build(a).routines.map(\.name) == ["Upper", "Lower"])
        a.trainingDays = Set(2...7)
        #expect(PlanBuilder.build(a).routines.map(\.name) == ["Push", "Pull", "Legs"])
    }

    @Test(arguments: Equipment.allCases)
    func exercisesMatchEquipment(equipment: Equipment) throws {
        var a = InterviewAnswers()
        a.equipment = [equipment]
        a.trainingDays = Set(2...5)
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
                a.trainingDays = Set(2...(days + 1))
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
        a.goal = .getStronger
        let main = PlanBuilder.build(a).routines[0].items[0]
        #expect(main.repLow == 4 && main.repHigh == 6)
        #expect(main.sets == 4)
    }

    @Test func focusAllocationsInMinutes() {
        let plan = PlanBuilder.build(InterviewAnswers())
        #expect(plan.allocations.map(\.weeklyMinutes) == [900, 300])
        #expect(plan.allocations.first?.blockMinutes == 90)
    }

    @Test(arguments: TrainingGoal.allCases)
    func threeGoals(goal: TrainingGoal) {
        var a = InterviewAnswers()
        a.goal = goal
        #expect(PlanBuilder.build(a).goals.count == 3)
    }

    /// The worked example: 102 kg, four days of an hour, four meals.
    @Test func workedExampleThroughTheWholePlan() {
        let plan = PlanBuilder.build(Self.example)
        #expect(plan.energy.targetKcal == 2_250)
        #expect(plan.nutrition.proteinG == 175)
        #expect(plan.nutrition.stepGoal == 7_000)
        #expect(plan.goals[0].title.hasPrefix("Reach"))
        #expect(plan.meals.map(\.proteinG) == [44, 44, 44, 44])
        #expect(plan.splitName == "Upper / Lower")
        #expect(plan.routines.map(\.weekdays) == [[2, 5], [3, 6]])
    }

    static var example: InterviewAnswers {
        var a = InterviewAnswers()
        a.sex = .male
        a.birthYear = Calendar.current.component(.year, from: .now) - 32
        a.heightCm = 180
        a.weightKg = 102
        a.movement = .someWalking
        a.goal = .loseFat
        a.experience = .some
        a.trainingDays = [2, 3, 5, 6]
        a.mealsPerDay = 4
        return a
    }

    @Test func aHealthLimitStartsEasyAndNeverFast() {
        var a = Self.example
        a.pace = .fast
        #expect(a.effectivePace == .fast)
        a.hasHealthLimit = true
        #expect(a.trainingLevel == .new)
        #expect(a.effectivePace == .steady)
    }

    @Test func fewerDaysKeepTheMostRest() {
        #expect(PlanBuilder.spread([2, 3, 4, 5, 6, 7], to: 4).count == 4)
        let four = PlanBuilder.spread([2, 3, 4, 5, 6], to: 4)
        #expect(!four.isSuperset(of: [3, 4, 5]))
        #expect(PlanBuilder.spread([2, 4], to: 4) == [2, 4])
    }

    @Test func aLateSessionMovesAwayFromBedtime() {
        var a = InterviewAnswers()
        a.workEnd = 21 * 60
        #expect(PlanBuilder.trainingMinutes(a) == [23 * 60 - 90 - 60])
        a.sleepTime = 60
        #expect(PlanBuilder.trainingMinutes(a) == [21 * 60 + 30])
    }

    @Test func answersSurviveARestart() throws {
        let answers = Self.example
        let data = try JSONEncoder().encode(answers)
        #expect(try JSONDecoder().decode(InterviewAnswers.self, from: data) == answers)
    }

    @Test func startWeightsRoundToIncrement() {
        #expect(PlanBuilder.roundWeight(47.3, increment: 2.5) == 47.5)
        #expect(PlanBuilder.roundWeight(0.4, increment: 2.5) == 2.5)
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
        #expect(plan.trainingTimes == [a.wakeTime + 45, a.workEnd + 30])
        #expect(plan.trainingTime == a.wakeTime + 45)
    }
}
