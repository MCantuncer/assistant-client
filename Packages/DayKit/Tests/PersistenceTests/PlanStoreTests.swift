import Domain
import Foundation
@testable import Persistence
import SwiftData
import Testing

@MainActor
struct PlanStoreTests {
    @Test func applyingAPlanStoresRoutinesMealsAndGoals() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let answers = InterviewAnswers()
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)

        let profile = try #require(try context.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.onboardingDone)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<PlannedMeal>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<Goal>()) == 3)
    }

    @Test func reapplyingKeepsWorkingWeightsAndHistory() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let answers = InterviewAnswers()
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)

        let squat = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "back-squat" })
        squat.workingWeightKg = 100
        context.insert(SetLog(exerciseKey: "back-squat", weightKg: 100, reps: 5))
        try context.save()

        var changed = answers
        changed.daysPerWeek = 4
        try PlanStore.apply(PlanBuilder.build(changed), answers: changed, to: context)

        let again = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "back-squat" })
        #expect(again.workingWeightKg == 100)
        #expect(try context.fetchCount(FetchDescriptor<SetLog>()) == 1)
        #expect(try context.fetch(FetchDescriptor<Routine>()).map(\.name).sorted() == ["Lower", "Upper"])
    }
}
