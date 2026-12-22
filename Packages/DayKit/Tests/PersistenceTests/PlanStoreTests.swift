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

    @Test func severalAnswersAreStored() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var answers = InterviewAnswers()
        answers.goals = [.buildMuscle, .loseFat]
        answers.equipment = [.gym, .bodyweight]
        answers.trainingTimes = [.morning, .evening]
        let plan = PlanBuilder.build(answers)
        try PlanStore.apply(plan, answers: answers, to: context)

        let profile = try #require(try context.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.goals == [.buildMuscle, .loseFat])
        #expect(profile.goal == .buildMuscle)
        #expect(profile.equipmentSet == [.gym, .bodyweight])
        #expect(profile.trainingCandidates == plan.trainingTimes)
    }

    @Test func aVersionOneStoreOpensAsVersionTwo() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "v1-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let profile = SchemaV1.Profile()
            profile.goalRaw = TrainingGoal.getStronger.rawValue
            profile.onboardingDone = true
            container.mainContext.insert(profile)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: SchemaV2.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let profile = try #require(try container.mainContext.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.onboardingDone)
        #expect(profile.goals == [.getStronger])
        #expect(profile.trainingCandidates == [profile.trainingTime])
    }
}
