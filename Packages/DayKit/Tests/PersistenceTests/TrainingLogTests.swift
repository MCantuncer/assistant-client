import Domain
import Foundation
@testable import Persistence
import SwiftData
import Testing

@MainActor
struct TrainingLogTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try AppStore.makeContainer(inMemory: true)
        try PlanStore.apply(PlanBuilder.build(Self.answers), answers: Self.answers, to: container.mainContext)
    }

    /// Four days, 90 minutes, building muscle.
    private static var answers: InterviewAnswers {
        var a = SampleData.answers
        a.goal = .buildMuscle
        a.sessionMinutes = 90
        return a
    }

    private func profile() throws -> Profile { try #require(try context.fetch(FetchDescriptor<Profile>()).first) }
    private func routines() throws -> [Routine] { try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.order)])) }
    private func exercise(_ key: String) throws -> Exercise {
        try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == key })
    }
    private func ago(_ days: Double) -> Date { .now.addingTimeInterval(-days * 86_400) }

    /// Trains one exercise of a routine with the same reps in every planned set, and finishes the session.
    private func train(_ key: String, weight: Double, reps: Int, left: RepsLeft?, daysAgo: Double, rules: SessionRules = .init()) throws -> [WorkoutChange] {
        let routine = try #require(try routines().first { $0.items.contains { $0.exercise?.key == key } })
        let item = try #require(routine.items.first { $0.exercise?.key == key })
        let session = WorkoutSession(routineName: routine.name, startedAt: ago(daysAgo))
        context.insert(session)
        for i in 0..<rules.sets(for: item) {
            let log = SetLog(exerciseKey: key, weightKg: weight, reps: reps, loggedAt: ago(daysAgo).addingTimeInterval(Double(i) * 180))
            context.insert(log)
            log.session = session
            if i == rules.sets(for: item) - 1 { log.rpe = left?.rpe }
        }
        return try WorkoutFinisher.finish(session, routine: routine, rules: rules, in: context, now: ago(daysAgo))
    }

    @Test func theAnswerDecidesTheStep() throws {
        let bench = try exercise("bench-press"), start = try #require(bench.workingWeightKg)
        #expect(try train("bench-press", weight: start, reps: 10, left: .oneOrTwo, daysAgo: 5) == [.up(name: bench.name, weightKg: start + 2.5)])
        #expect(try train("bench-press", weight: start + 2.5, reps: 10, left: .threeOrMore, daysAgo: 3) == [.up(name: bench.name, weightKg: start + 7.5)])
    }

    @Test func threeHardSessionsLowerTheWeightAndTwoStallsOfferASwap() throws {
        let bench = try exercise("bench-press")
        bench.workingWeightKg = 80
        for day in [40.0, 37, 34] { _ = try train("bench-press", weight: 80, reps: 7, left: RepsLeft.none, daysAgo: day) }
        #expect(bench.workingWeightKg == 70)
        #expect(bench.stalls.count == 1)
        #expect(TrainingOffer.current(routines: try routines(), profile: try profile()) == nil)

        for day in [9.0, 6, 3] { _ = try train("bench-press", weight: 70, reps: 7, left: RepsLeft.none, daysAgo: day) }
        #expect(bench.stalls.count == 2)
        let offer = try #require(TrainingOffer.current(routines: try routines(), profile: try profile()))
        guard case let .swap(item, option) = offer else { Issue.record("Expected a swap"); return }
        try offer.answer(true, profile: try profile(), in: context)
        #expect(item.exercise?.key == option.key)

        // The choice survives a rebuilt plan.
        try PlanStore.apply(PlanBuilder.build(Self.answers), answers: Self.answers, to: context)
        let keys = try routines().flatMap(\.items).compactMap { $0.exercise?.key }
        #expect(keys.contains(option.key) && !keys.contains("bench-press"))
    }

    @Test func twoStuckLiftsOfferALighterWeek() throws {
        try exercise("bench-press").stalls = [ago(3)]
        try exercise("back-squat").stalls = [ago(1)]
        let profile = try profile()
        #expect(TrainingOffer.current(routines: try routines(), profile: profile) == .lighterWeek)
        try TrainingOffer.lighterWeek.answer(true, profile: profile, in: context)
        #expect(TrainingOffer.current(routines: try routines(), profile: profile) == nil)
        #expect(TrainingLog(routines: try routines(), sessions: []).rules(on: .now, profile: profile).isLighterWeek)
    }

    @Test func aBreakLowersEveryLiftOnce() throws {
        let bench = try exercise("bench-press"), squat = try exercise("back-squat")
        bench.workingWeightKg = 80
        squat.workingWeightKg = 100
        _ = try train("bench-press", weight: 80, reps: 7, left: .oneOrTwo, daysAgo: 14)
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        let rules = TrainingLog(routines: try routines(), sessions: sessions).rules(on: .now, profile: try profile())
        #expect(rules.weightFactor == 0.9)
        let eased = try #require(rules.weight(for: bench))
        _ = try train("bench-press", weight: eased, reps: 7, left: .oneOrTwo, daysAgo: 0, rules: rules)
        #expect(bench.workingWeightKg == eased)
        #expect(squat.workingWeightKg == 90)
        let after = TrainingLog(routines: try routines(), sessions: try context.fetch(FetchDescriptor<WorkoutSession>()))
        #expect(after.rules(on: .now.addingTimeInterval(2 * 86_400), profile: try profile()).weightFactor == 1)
    }

    @Test func setsGrowAfterTwoGoodWeeksAndSurviveARebuild() throws {
        let profile = try profile(), before = try routines().flatMap(\.items).reduce(0) { $0 + $1.sets }
        profile.setsGrownAt = ago(20)
        let start = try #require(try exercise("bench-press").workingWeightKg)
        _ = try train("bench-press", weight: start, reps: 7, left: .oneOrTwo, daysAgo: 16)
        let changes = try train("bench-press", weight: start, reps: 9, left: .oneOrTwo, daysAgo: 1)
        guard case .moreSets = changes.last else { Issue.record("Expected more sets, got \(changes)"); return }
        let grown = try routines().flatMap(\.items).reduce(0) { $0 + $1.sets }
        #expect(grown > before)

        try PlanStore.apply(PlanBuilder.build(Self.answers), answers: Self.answers, to: context)
        #expect(try routines().flatMap(\.items).reduce(0) { $0 + $1.sets } == grown)
        var changed = Self.answers
        changed.goal = .getStronger
        try PlanStore.apply(PlanBuilder.build(changed), answers: changed, to: context)
        #expect(profile.setGrowthRounds == 0)
    }
}
