import Foundation
import Testing
@testable import Domain

struct TrainingRulesTests {
    private static let dayChoices: [Set<Int>] = [[2, 5], [2, 3], [2, 4, 6], [2, 3, 6], [2, 3, 5, 6], [2, 3, 4, 5, 6], [2, 3, 4, 5, 6, 7]]

    /// Every sensible mix of level, days, minutes and equipment.
    private func forEachPlan(_ goal: TrainingGoal = .loseFat, _ check: (InterviewAnswers, GeneratedPlan, String) -> Void) {
        for level in Experience.allCases {
            for days in Self.dayChoices {
                for minutes in [30, 45, 60, 75, 90] {
                    for equipment in Equipment.allCases {
                        var a = PlanBuilderTests.example
                        a.goal = goal
                        a.experience = level
                        a.trainingDays = days
                        a.sessionMinutes = minutes
                        a.equipment = [equipment]
                        check(a, PlanBuilder.build(a), "\(level), \(days.count) days, \(minutes) min, \(equipment)")
                    }
                }
            }
        }
    }

    @Test(arguments: [TrainingGoal.loseFat, .getStronger])
    func everyPlanKeepsTheRules(goal: TrainingGoal) {
        forEachPlan(goal) { a, plan, label in
            for routine in plan.routines {
                let items = routine.items
                #expect(items.count >= 2, "\(label): \(routine.name)")
                let seconds = items.reduce(8 * 60) { $0 + $1.sets * (40 + $1.restSeconds) }
                #expect(seconds <= a.sessionMinutes * 60, "\(label): \(routine.name) takes \(seconds / 60) min")
                for item in items {
                    let exercise = ExerciseLibrary.byKey(item.exerciseKey)!
                    #expect(exercise.level <= a.trainingLevel, "\(label): \(exercise.name)")
                }
                if routine.name == "Lower" || routine.name == "Legs" {
                    let patterns = items.map { ExerciseLibrary.byKey($0.exerciseKey)!.pattern }
                    #expect(patterns.contains(.squat) && patterns.contains(.hinge), "\(label)")
                }
            }
            // At least as much pulling as pushing.
            #expect(plan.weeklySets[.back, default: 0] >= plan.weeklySets[.chest, default: 0], "\(label): \(plan.weeklySets)")
        }
    }

    @Test func anHourOnFourDaysReachesTheTargetsInAGym() {
        for level in Experience.allCases {
            var a = PlanBuilderTests.example
            a.experience = level
            a.sessionMinutes = level == .experienced ? 75 : 60
            let plan = PlanBuilder.build(a)
            for muscle in Muscle.allCases {
                #expect(plan.weeklySets[muscle, default: 0] > plan.scheme.weeklyTarget(muscle) - 1.5, "\(level) \(muscle): \(plan.weeklySets)")
            }
            #expect(plan.shortMuscles.isEmpty)
        }
    }

    @Test(arguments: Joint.allCases)
    func carefulJointsAreNeverLoaded(joint: Joint) {
        for equipment in Equipment.allCases {
            for level in Experience.allCases {
                var a = PlanBuilderTests.example
                a.equipment = [equipment]
                a.experience = level
                a.carefulJoints = [joint]
                for routine in PlanBuilder.build(a).routines {
                    #expect(routine.items.count >= 3, "\(joint) \(equipment) \(level) \(routine.name)")
                    #expect(routine.items.allSatisfy { !ExerciseLibrary.byKey($0.exerciseKey)!.joints.contains(joint) })
                }
            }
        }
    }

    @Test func schemesFollowGoalAndLevel() {
        let strong = TrainingScheme.make(goal: .getStronger, level: .some)
        #expect(strong.main.sets == 4 && strong.main.reps == 3...6 && strong.main.restSeconds == 210)
        #expect(TrainingScheme.make(goal: .getStronger, level: .new).main.reps == 8...12)
        let cut = TrainingScheme.make(goal: .loseFat, level: .some), gain = TrainingScheme.make(goal: .buildMuscle, level: .some)
        #expect(cut.main == gain.main)
        #expect(cut.weeklySetsCeiling == cut.weeklySets && gain.weeklySetsCeiling == 14)
    }

    /// The doc's example: 80 kg for 5 is about 70 kg for 8 with 2 left, then 5% lighter.
    @Test func startWeightFromAKnownLift() {
        #expect(StartWeight.from(.init(weightKg: 80, reps: 5), reps: 6...10, repsLeft: 2, increment: 2.5) == 65)
        #expect(StartWeight.from(.init(weightKg: 0, reps: 5), reps: 6...10, repsLeft: 2, increment: 2.5) == nil)
        var a = PlanBuilderTests.example
        #expect(PlanBuilder.build(a).routines.flatMap(\.items).allSatisfy { $0.startWeightKg == nil })
        a.knownLifts = ["bench-press": .init(weightKg: 80, reps: 5)]
        #expect(PlanBuilder.build(a).routines.flatMap(\.items).first { $0.exerciseKey == "bench-press" }?.startWeightKg == 65)
        #expect(StartWeight.lifts(for: a).map(\.key) == StartWeight.askedLifts)
        a.experience = .new
        #expect(StartWeight.lifts(for: a).isEmpty)
    }

    @Test func findingAWeight() {
        #expect(WeightFinder.next(after: 20, feel: .easy, set: 1, increment: 2.5) == .init(weightKg: 25, found: false))
        #expect(WeightFinder.next(after: 4, feel: .easy, set: 1, increment: 2) == .init(weightKg: 6, found: false))
        #expect(WeightFinder.next(after: 40, feel: .good, set: 2, increment: 2.5) == .init(weightKg: 40, found: true))
        #expect(WeightFinder.next(after: 50, feel: .hard, set: 3, increment: 2.5) == .init(weightKg: 45, found: true))
        #expect(WeightFinder.next(after: 50, feel: .easy, set: 4, increment: 2.5) == .init(weightKg: 50, found: true))
    }

    @Test func libraryIsComplete() {
        #expect(Set(ExerciseLibrary.all.map(\.key)).count == ExerciseLibrary.all.count)
        #expect(ExerciseLibrary.all.count >= 70)
        for exercise in ExerciseLibrary.all {
            #expect(!exercise.cues.isEmpty && !exercise.steps.isEmpty && !exercise.targets.isEmpty, "\(exercise.name)")
            #expect(!exercise.isWeighted || exercise.increment > 0, "\(exercise.name)")
        }
        // Exercises already stored on phones keep their keys.
        let shipped = ["back-squat", "goblet-squat", "air-squat", "romanian-deadlift", "db-rdl", "glute-bridge", "bench-press", "db-bench", "push-up",
                       "overhead-press", "db-shoulder-press", "pike-push-up", "barbell-row", "db-row", "inverted-row", "lat-pulldown", "pull-up",
                       "walking-lunge", "incline-db-press", "lateral-raise",
                       "biceps-curl", "triceps-pushdown", "overhead-triceps", "dips", "calf-raise", "plank"]
        #expect(shipped.allSatisfy { ExerciseLibrary.byKey($0) != nil })
    }
}
