import Foundation
import Testing
@testable import Domain

struct ProgressionTests {
    typealias S = Progression.LoggedSet

    @Test func addsWeightWhenAllSetsHitTopOfRange() {
        let sets = [S(weightKg: 60, reps: 10), S(weightKg: 60, reps: 10), S(weightKg: 60, reps: 11)]
        #expect(Progression.nextWorkingWeight(current: 60, increment: 2.5, plannedSets: 3, repHigh: 10, logged: sets) == 62.5)
    }

    @Test func staysWhenASetFallsShort() {
        let sets = [S(weightKg: 60, reps: 10), S(weightKg: 60, reps: 9), S(weightKg: 60, reps: 8)]
        #expect(Progression.nextWorkingWeight(current: 60, increment: 2.5, plannedSets: 3, repHigh: 10, logged: sets) == nil)
    }

    @Test func staysWhenSetsAreMissing() {
        let sets = [S(weightKg: 60, reps: 12)]
        #expect(Progression.nextWorkingWeight(current: 60, increment: 2.5, plannedSets: 3, repHigh: 10, logged: sets) == nil)
    }

    @Test func bodyweightNeverProgressesByWeight() {
        #expect(Progression.nextWorkingWeight(current: nil, increment: 0, plannedSets: 3, repHigh: 10, logged: []) == nil)
    }

    @Test func recordNeedsHistory() {
        #expect(!Progression.isRecord(S(weightKg: 100, reps: 5), previous: []))
        #expect(Progression.isRecord(S(weightKg: 100, reps: 5), previous: [S(weightKg: 95, reps: 5)]))
        #expect(!Progression.isRecord(S(weightKg: 90, reps: 5), previous: [S(weightKg: 95, reps: 5)]))
    }
}

struct DayPlannerTests {
    let cal = Calendar.current
    var day: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 22))! }

    func at(_ h: Int, _ m: Int = 0) -> Date { DayPlanner.at(h * 60 + m, on: day, calendar: cal) }

    @Test func focusBlocksAvoidMeetings() {
        let meetings = [MeetingInput(id: "1", title: "Standup", calendar: "Work", start: at(10), end: at(10, 30))]
        var input = DayPlanInput(day: day)
        input.trainingTime = 18 * 60
        input.meetings = meetings
        input.focus = [FocusInput(kind: "Deep Work", blockMinutes: 90, minutesToday: 180)]
        input.workStart = 9 * 60
        input.workEnd = 18 * 60
        let blocks = DayPlanner.plan(input, calendar: cal)
        let focus = blocks.filter { if case .focus = $0.kind { return true } else { return false } }
        #expect(!focus.isEmpty)
        for f in focus {
            #expect(f.end <= at(10) || f.start >= at(10, 30))
            #expect(f.start >= at(9) && f.end <= at(18))
        }
        #expect(focus.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / 60 <= 180)
    }

    @Test func postponeShiftsWorkout() throws {
        var input = DayPlanInput(day: day)
        input.workout = .init(name: "Push", focus: "", minutes: 60, done: false)
        input.trainingTime = 18 * 60
        input.workStart = 9 * 60
        input.workEnd = 17 * 60
        input.postponed = [.train: 20]
        let blocks = DayPlanner.plan(input, calendar: cal)
        let workout = try #require(blocks.first { $0.area == .train })
        #expect(workout.start == at(18, 20))
        #expect(workout.postponedMinutes == 20)
    }

    @Test func workoutMovesToTheNextTimeWhenAMeetingClashes() throws {
        var input = DayPlanInput(day: day)
        input.workout = .init(name: "Push", focus: "", minutes: 60, done: false)
        input.trainingTimes = [7 * 60 + 30, 12 * 60 + 15, 18 * 60 + 30]
        input.meetings = [MeetingInput(id: "1", title: "Early Call", calendar: "Work", start: at(7), end: at(8))]
        let blocks = DayPlanner.plan(input, calendar: cal)
        let workout = try #require(blocks.first { $0.area == .train })
        #expect(workout.start == at(12, 15))
    }

    @Test func postponeMovesOnlyNextUnloggedMeal() {
        let meals = [MealInput(name: "Breakfast", detail: "", time: 8 * 60, logged: true),
                     MealInput(name: "Lunch", detail: "", time: 13 * 60, logged: false),
                     MealInput(name: "Dinner", detail: "", time: 19 * 60, logged: false)]
        var input = DayPlanInput(day: day)
        input.trainingTime = 0
        input.meals = meals
        input.workStart = 9 * 60
        input.workEnd = 9 * 60
        input.postponed = [.eat: 30]
        let blocks = DayPlanner.plan(input, calendar: cal)
        #expect(blocks.first { $0.title == "Lunch" }?.start == at(13, 30))
        #expect(blocks.first { $0.title == "Dinner" }?.start == at(19))
        #expect(blocks.first { $0.title == "Breakfast" }?.start == at(8))
    }

    @Test func meetingsCannotBePostponed() {
        let m = MeetingInput(id: "1", title: "Sync", calendar: "Work", start: at(11), end: at(12))
        var input = DayPlanInput(day: day)
        input.trainingTime = 0
        input.meetings = [m]
        input.workStart = 9 * 60
        input.workEnd = 9 * 60
        let blocks = DayPlanner.plan(input, calendar: cal)
        #expect(blocks.first?.canPostpone == false)
    }

    @Test func upFirstSkipsDoneAndPast() {
        let meals = [MealInput(name: "Breakfast", detail: "", time: 8 * 60, logged: true),
                     MealInput(name: "Lunch", detail: "", time: 13 * 60, logged: false)]
        var input = DayPlanInput(day: day)
        input.trainingTime = 0
        input.meals = meals
        input.workStart = 9 * 60
        input.workEnd = 9 * 60
        let blocks = DayPlanner.plan(input, calendar: cal)
        #expect(DayPlanner.upFirst(blocks, now: at(9))?.title == "Lunch")
    }

    @Test func freeSlotsBetweenBusy() {
        let slots = DayPlanner.freeSlots(from: at(9), to: at(12), busy: [(at(10), at(11))])
        #expect(slots.count == 2)
        #expect(slots[0].0 == at(9) && slots[0].1 == at(10))
        #expect(slots[1].0 == at(11) && slots[1].1 == at(12))
    }
}
