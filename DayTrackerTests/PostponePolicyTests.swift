import Foundation
import Testing
@testable import DayTracker

struct PostponePolicyTests {
    @Test func offersShortOptionsOnly() {
        #expect(PostponePolicy.quickOptions == [10, 20, 30])
        #expect(PostponePolicy.quickOptions.allSatisfy { $0 <= 30 })
    }

    @Test func oncePerAreaPerDay() {
        let now = Date.now
        let used: [(area: Area, day: Date)] = [(.train, now)]
        #expect(!PostponePolicy.canPostpone(.train, on: now, used: used))
        #expect(PostponePolicy.canPostpone(.eat, on: now, used: used))
        #expect(PostponePolicy.canPostpone(.work, on: now, used: used))
    }

    @Test func resetsNextDay() {
        let now = Date.now
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        #expect(PostponePolicy.canPostpone(.train, on: tomorrow, used: [(.train, now)]))
    }

    @Test func stepperStopsAtHiddenTwoHourLimit() {
        var m = 30
        for _ in 0..<100 { m = PostponePolicy.increment(m) }
        #expect(m == 120)
        #expect(PostponePolicy.clamp(500) == 120)
    }

    @Test func stepsInFiveMinutesWithFloor() {
        #expect(PostponePolicy.increment(30) == 35)
        #expect(PostponePolicy.decrement(10) == 5)
        #expect(PostponePolicy.decrement(5) == 5)
        #expect(PostponePolicy.clamp(23) == 25)
        #expect(PostponePolicy.clamp(0) == 5)
    }
}
