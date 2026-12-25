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
        var answers = InterviewAnswers()
        answers.experience = .some
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)

        let profile = try #require(try context.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.onboardingDone)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<PlannedMeal>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<Goal>()) == 3)
    }

    @Test func reapplyingKeepsWorkingWeightsAndHistory() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var answers = InterviewAnswers()
        answers.experience = .some
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)

        let squat = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "back-squat" })
        squat.workingWeightKg = 100
        context.insert(SetLog(exerciseKey: "back-squat", weightKg: 100, reps: 5))
        try context.save()

        var changed = answers
        changed.trainingDays = [2, 3, 5, 6]
        try PlanStore.apply(PlanBuilder.build(changed), answers: changed, to: context)

        let again = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "back-squat" })
        #expect(again.workingWeightKg == 100)
        #expect(try context.fetchCount(FetchDescriptor<SetLog>()) == 1)
        #expect(try context.fetch(FetchDescriptor<Routine>()).map(\.name).sorted() == ["Lower", "Upper"])
    }

    @Test func answersComeBackFromTheSavedPlan() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var answers = SampleData.answers
        answers.equipment = [.gym, .bodyweight]
        answers.trainingTimes = [.morning, .evening]
        answers.workDays = [1, 2, 3]
        answers.carefulJoints = [.wrists]
        let plan = PlanBuilder.build(answers)
        try PlanStore.apply(plan, answers: answers, to: context)

        let profile = try #require(try context.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.trainingCandidates == plan.trainingTimes)
        #expect(profile.calorieTarget == 2_250)
        #expect(profile.waterTarget(trainingDay: true) == 2_500)

        var saved = try #require(try PlanStore.savedAnswers(in: context))
        saved.knownLifts = answers.knownLifts // They live on as working weights.
        saved.focusKinds = answers.focusKinds // Ids are new; names and hours are checked below.
        #expect(saved == answers)
        #expect(try PlanStore.savedAnswers(in: context)?.focusKinds.map(\.weeklyHours) == [15, 5])
    }

    @Test func aVersionOneStoreOpens() throws {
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

        let schema = Schema(versionedSchema: SchemaV6.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let profile = try #require(try container.mainContext.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.onboardingDone)
        #expect(profile.goals == [.getStronger])
        #expect(profile.trainingCandidates == [profile.trainingTime])
    }

    /// The version on the phone since the first TestFlight build.
    @Test func aVersionTwoStoreKeepsItsPlanAndHistory() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "v2-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let context = container.mainContext
            let profile = SchemaV2.Profile()
            profile.goalsRaw = [TrainingGoal.buildMuscle.rawValue, TrainingGoal.loseFat.rawValue]
            profile.bodyWeightKg = 102
            profile.trainingTimes = [465, 1110]
            profile.onboardingDone = true
            context.insert(profile)
            context.insert(SchemaV2.Routine(name: "Upper", focus: "", weekdays: [2, 5], order: 0))
            context.insert(SchemaV2.SetLog(exerciseKey: "back-squat", weightKg: 100, reps: 5))
            try context.save()
        }

        let schema = Schema(versionedSchema: SchemaV6.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let context = container.mainContext
        let profile = try #require(try context.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.onboardingDone)
        #expect(profile.goals == [.buildMuscle, .loseFat])
        #expect(profile.trainingTimes == [465, 1110])
        #expect(!profile.hasBodyNumbers)
        #expect(profile.workDays == [2, 3, 4, 5, 6])
        #expect(try context.fetch(FetchDescriptor<SetLog>()).first?.weightKg == 100)

        let answers = try #require(try PlanStore.savedAnswers(in: context))
        #expect(answers.weightKg == 102)
        #expect(answers.trainingDays == [2, 5])
        #expect(answers.sex == nil)
        #expect(answers.goal == nil)
    }

    @Test func guessedWeightsGoAwayAndTrainedOnesStay() throws {
        let container = try AppStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let old = Profile()
        old.onboardingDone = true
        context.insert(old)
        for key in ["back-squat", "bench-press"] {
            context.insert(Exercise(key: key, name: key, muscles: [], cues: [], steps: [], workingWeightKg: 60, incrementKg: 2.5))
        }
        context.insert(SetLog(exerciseKey: "back-squat", weightKg: 60, reps: 8))
        try context.save()

        var answers = SampleData.answers
        answers.knownLifts = [:]
        try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
        let weights = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0.workingWeightKg) })
        #expect(weights["back-squat"] == .some(60))
        #expect(weights["bench-press"] == .some(nil))
    }

    /// The version with the new onboarding questions.
    @Test func aVersionThreeStoreOpens() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "v3-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let schema = Schema(versionedSchema: SchemaV3.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let profile = SchemaV3.Profile()
            profile.sexRaw = Sex.male.rawValue
            profile.calorieTarget = 2_250
            container.mainContext.insert(profile)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: SchemaV6.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let profile = try #require(try container.mainContext.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.hasBodyNumbers)
        #expect(profile.calorieTarget == 2_250)
        #expect(profile.planVersion == 1)
    }

    /// The version with the training rules.
    @Test func aVersionFourStoreOpens() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "v4-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let schema = Schema(versionedSchema: SchemaV4.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let profile = SchemaV4.Profile()
            profile.carefulJointsRaw = [Joint.wrists.rawValue]
            profile.planVersion = 2
            container.mainContext.insert(profile)
            container.mainContext.insert(SchemaV4.Exercise(key: "back-squat", name: "", muscles: [], cues: [], steps: [], workingWeightKg: 90, incrementKg: 2.5))
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: SchemaV6.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let profile = try #require(try container.mainContext.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.carefulJoints == [.wrists])
        #expect(profile.planVersion == 2 && profile.setGrowthRounds == 0)
        let squat = try #require(try container.mainContext.fetch(FetchDescriptor<Exercise>()).first)
        #expect(squat.workingWeightKg == 90 && squat.stalls.isEmpty)
    }

    /// The version with the adapting training plan.
    @Test func aVersionFiveStoreOpens() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "v5-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            let schema = Schema(versionedSchema: SchemaV5.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let profile = SchemaV5.Profile()
            profile.swapsRaw = ["Upper|bench-press|machine-chest-press"]
            container.mainContext.insert(profile)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: SchemaV6.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: AppMigrationPlan.self, configurations: [ModelConfiguration(schema: schema, url: url)]
        )
        let profile = try #require(try container.mainContext.fetch(FetchDescriptor<Profile>()).first)
        #expect(profile.swapsRaw.count == 1)
        #expect(profile.calorieAdjustment == 0 && profile.planStartedAt == nil)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<WeighIn>()) == 0)
    }
}
