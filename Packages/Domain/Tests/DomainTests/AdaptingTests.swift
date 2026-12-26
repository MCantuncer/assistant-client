import Foundation
import Testing
@testable import Domain

struct AdaptingTests {
    typealias S = Progression.LoggedSet

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        c.firstWeekday = 2
        return c
    }()
    /// Day 1 is Monday 4 January 2027.
    private func day(_ n: Int, hour: Int = 18) -> Date {
        Self.calendar.date(from: DateComponents(year: 2027, month: 1, day: 3 + n, hour: hour))!
    }

    // MARK: Moving up

    @Test func threeRepsLeftMovesUpTwoSteps() {
        let sets = Array(repeating: S(weightKg: 60, reps: 10), count: 3)
        func next(_ left: RepsLeft?) -> Double? {
            Progression.nextWorkingWeight(current: 60, increment: 2.5, plannedSets: 3, repHigh: 10, logged: sets, repsLeft: left)
        }
        #expect(next(.threeOrMore) == 65)
        #expect(next(.oneOrTwo) == 62.5)
        #expect(next(nil) == 62.5)
    }

    @Test func newLiftersMoveUpFromTheMiddle() {
        let quick = Progression.quickReps(level: .new, isMain: true, repLow: 8, repHigh: 12)
        #expect(quick == 10)
        #expect(Progression.quickReps(level: .some, isMain: true, repLow: 8, repHigh: 12) == nil)
        #expect(Progression.quickReps(level: .new, isMain: false, repLow: 8, repHigh: 12) == nil)
        let sets = Array(repeating: S(weightKg: 40, reps: 10), count: 3)
        // The double step still needs the top of the range.
        #expect(Progression.nextWorkingWeight(current: 40, increment: 2.5, plannedSets: 3, repHigh: 12, logged: sets,
                                              quickReps: quick, repsLeft: .threeOrMore) == 42.5)
    }

    @Test func loweredWeightsRoundToSteps() {
        #expect(Progression.lowered(100, to: 0.9, step: 2.5) == 90)
        #expect(Progression.lowered(62.5, to: 0.9, step: 2.5) == 55)
        #expect(Progression.lowered(10, to: 0.9, step: 2.5) == 7.5)
        #expect(Progression.lowered(2, to: 0.9, step: 2) == 2)
    }

    @Test func answersSurviveAsEffort() {
        for left in RepsLeft.allCases { #expect(RepsLeft(rpe: left.rpe) == left) }
    }

    // MARK: Stalls

    private func session(_ kg: Double, _ reps: [Int], _ left: RepsLeft) -> StallRules.Session {
        .init(sets: reps.map { S(weightKg: kg, reps: $0) }, repsLeft: left)
    }

    @Test func threeHardSessionsWithoutProgressAreAStall() {
        let same = session(80, [8, 7, 6], .none)
        #expect(StallRules.isStalled([same, same, same]))
        #expect(!StallRules.isStalled([same, same]))
        #expect(!StallRules.isStalled([same, same, session(80, [8, 7, 6], .oneOrTwo)]))
        #expect(!StallRules.isStalled([same, same, session(80, [8, 8, 6], .none)]))
        #expect(!StallRules.isStalled([session(77.5, [8, 7, 6], .none), same, same]))
    }

    @Test func offersFollowTheStalls() {
        let now = day(60)
        #expect(StallRules.offersSwap(stalls: [day(10), day(58)], answered: nil, now: now))
        #expect(!StallRules.offersSwap(stalls: [day(1), day(58)], answered: nil, now: now))
        #expect(!StallRules.offersSwap(stalls: [day(10), day(58)], answered: day(59), now: now))
        #expect(StallRules.offersLighterWeek(mainLiftStalls: [[day(55)], [day(59)], []], answered: nil, now: now))
        #expect(!StallRules.offersLighterWeek(mainLiftStalls: [[day(55), day(59)], []], answered: nil, now: now))
        #expect(!StallRules.offersLighterWeek(mainLiftStalls: [[day(55)], [day(59)]], answered: day(60, hour: 9), now: now))
    }

    // MARK: Breaks, lighter weeks, sleep

    private func rules(on n: Int, done: [Int], level: Experience? = .some, accepted: Int? = nil, sleep: Int = 0) -> SessionRules {
        SessionRules.make(on: day(n), completed: done.map { day($0) }, level: level, lighterWeekStart: accepted.map { day($0) },
                          sleepMinutes: sleep, calendar: Self.calendar)
    }

    @Test func breaksMakeTheFirstSessionLighter() {
        #expect(rules(on: 10, done: [1]).weightFactor == 1)
        #expect(rules(on: 11, done: [1]).weightFactor == 0.9)
        #expect(rules(on: 21, done: [1]).weightFactor == 0.9)
        let long = rules(on: 22, done: [1])
        #expect(long.weightFactor == 0.8 && long.sets(3, isMain: true) == 2)
        #expect(rules(on: 1, done: []).weightFactor == 1)
        #expect(long.weight(100, step: 2.5) == 80)
    }

    /// Two sessions a week, on Monday and Thursday.
    private func weeks(_ count: Int) -> [Int] { (0..<count).flatMap { [$0 * 7 + 1, $0 * 7 + 4] } }

    @Test func everySixthWeekIsLighter() {
        let lighter = (0..<13).filter { rules(on: $0 * 7 + 1, done: weeks($0)).isLighterWeek }
        #expect(lighter == [5, 11])
        #expect(rules(on: 36, done: weeks(5)).sets(3, isMain: true) == 2)
        #expect(rules(on: 36, done: weeks(5)).sets(4, isMain: false) == 2)
        #expect((0..<13).allSatisfy { !rules(on: $0 * 7 + 1, done: weeks($0), level: nil).isLighterWeek })
        #expect((0..<20).filter { rules(on: $0 * 7 + 1, done: weeks($0), level: .new).isLighterWeek } == [17])
    }

    @Test func restStartsTheCountAgain() {
        // Accepted at the start of the third week: the next one comes six weeks later.
        let lighter = (0..<12).filter { rules(on: $0 * 7 + 1, done: weeks($0), accepted: 15).isLighterWeek }
        #expect(lighter == [2, 8])
        // Three weeks, two weeks off, then on again: week six is no longer due.
        let done = weeks(3) + [36]
        #expect(!rules(on: 39, done: done).isLighterWeek)
    }

    @Test func shortNightsDropOneLightSetAndHoldWeights() {
        let short = rules(on: 4, done: [1], sleep: 340)
        #expect(short.sets(3, isMain: false) == 2 && short.sets(3, isMain: true) == 3 && !short.allowsIncrease)
        #expect(rules(on: 4, done: [1], sleep: 0).allowsIncrease)
        #expect(rules(on: 4, done: [1], sleep: 420).allowsIncrease)
    }

    // MARK: Queue

    private let upperLower = [RoutineQueue.Routine(name: "Upper", weekdays: [2, 5]), .init(name: "Lower", weekdays: [3, 6])]

    private func week(_ routines: [RoutineQueue.Routine], done: [(String, Int)], today: Int) -> [Int?] {
        let queue = RoutineQueue(routines, completed: done.map { .init(name: $0.0, date: day($0.1, hour: 17)) }, now: day(today), calendar: Self.calendar)
        return (today..<today + 7).map { queue.index(on: day($0)) }
    }

    @Test func aMissedSessionIsTheNextOne() {
        // Monday to Sunday on plan.
        #expect(week(upperLower, done: [], today: 1) == [0, 1, nil, 0, 1, nil, nil])
        // Upper on Monday, nothing on Tuesday: Thursday brings Lower.
        #expect(week(upperLower, done: [("Upper", 1)], today: 3) == [nil, 1, 0, nil, nil, 1, 0])
        // Done today: today keeps its routine, the next one follows.
        #expect(week(upperLower, done: [("Upper", 1), ("Lower", 2)], today: 2) == [1, nil, 0, 1, nil, nil, 0])
        // The plan starts midweek with that day's session.
        #expect(week(upperLower, done: [], today: 2) == [1, nil, 0, 1, nil, nil, 0])
        // Sessions of an older plan do not count.
        #expect(week(upperLower, done: [("Push", 1)], today: 2) == [1, nil, 0, 1, nil, nil, 0])
    }

    @Test func aFullBodyDayBesideHalvesKeepsItsWeekday() {
        let mixed = [RoutineQueue.Routine(name: "Upper", weekdays: [2]), .init(name: "Lower", weekdays: [3]), .init(name: "Full Body", weekdays: [6])]
        #expect(week(mixed, done: [], today: 2) == [1, nil, nil, 2, nil, nil, 0])
    }

    @Test func pastDaysShowOnlyWhatWasDone() {
        let queue = RoutineQueue(upperLower, completed: [.init(name: "Upper", date: day(1))], now: day(4), calendar: Self.calendar)
        #expect(queue.index(on: day(1)) == 0)
        #expect(queue.index(on: day(2)) == nil)
        #expect(queue.nextDate(of: 1) == day(4, hour: 0))
        #expect(queue.nextDate(of: 0) == day(5, hour: 0))
    }

    // MARK: Warm-up, growth, swaps

    @Test func warmUpClimbsToTheWorkingWeight() {
        #expect(WarmUp.steps(for: 100, increment: 2.5) == [.init(weightKg: 50, reps: 8), .init(weightKg: 70, reps: 4), .init(weightKg: 85, reps: 2)])
        #expect(WarmUp.steps(for: 5, increment: 2.5) == [.init(weightKg: 2.5, reps: 8)])
        #expect(WarmUp.steps(for: 0, increment: 2.5).isEmpty)
    }

    @Test func growthStaysUnderTheCeilingAndInTheSession() {
        for goal in TrainingGoal.allCases {
            for level in Experience.allCases {
                for minutes in [30, 60, 90] {
                    var a = PlanBuilderTests.example
                    a.goal = goal
                    a.experience = level
                    a.sessionMinutes = minutes
                    let plan = PlanBuilder.build(a), label = "\(goal) \(level) \(minutes)"
                    let times = Dictionary(uniqueKeysWithValues: plan.routines.map { ($0.name, $0.weekdays.count) })
                    var slots = plan.growthSlots
                    let start = SetGrowth.weekly(slots, times)
                    for _ in 0..<8 {
                        let before = SetGrowth.weekly(slots, times)
                        slots = SetGrowth.grow(slots, timesPerWeek: times, scheme: plan.scheme, sessionMinutes: minutes)
                        let after = SetGrowth.weekly(slots, times)
                        for muscle in Muscle.allCases {
                            #expect(after[muscle, default: 0] <= max(plan.scheme.weeklyCeiling(muscle) + 4, before[muscle, default: 0]), "\(label) \(muscle)")
                        }
                        #expect(after[.back, default: 0] >= after[.chest, default: 0], "\(label)")
                    }
                    if goal == .loseFat || goal == .stayFit { #expect(SetGrowth.weekly(slots, times) == start, "\(label)") }
                    if goal == .buildMuscle, minutes == 90 {
                        #expect(SetGrowth.weekly(slots, times).values.reduce(0, +) > start.values.reduce(0, +), "\(label)")
                    }
                    for routine in plan.routines {
                        let own = slots.filter { $0.routine == routine.name }
                        let seconds = zip(own, routine.items).reduce(8 * 60) { $0 + $1.0.sets * (40 + $1.1.restSeconds) }
                        #expect(seconds <= minutes * 60, "\(label) \(routine.name)")
                    }
                }
            }
        }
    }

    @Test func growthNeedsHalfOfTheLiftsToImprove() {
        let up = (recent: [S(weightKg: 62.5, reps: 8)], earlier: [S(weightKg: 60, reps: 8)])
        let flat = (recent: [S(weightKg: 60, reps: 8)], earlier: [S(weightKg: 60, reps: 8)])
        #expect(SetGrowth.liftsImprove([up, flat]))
        #expect(!SetGrowth.liftsImprove([up, flat, flat]))
        #expect(!SetGrowth.liftsImprove([]))
    }

    @Test func swapsStayInTheMovement() {
        let options = ExerciseLibrary.alternatives(to: "bench-press", in: ["dumbbell-bench-press"], equipment: [.gym], level: .some, avoiding: [])
        #expect(!options.isEmpty)
        #expect(options.allSatisfy { $0.pattern == .horizontalPush && $0.key != "bench-press" && $0.key != "dumbbell-bench-press" })
    }
}
