import Foundation
import Testing
@testable import DayTracker

struct StreakCalculatorTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }()

    func day(_ offset: Int, from today: Date) -> Date {
        cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: today))!
    }

    @Test func emptyHistoryHasNoStreak() {
        let s = StreakCalculator.summary(closedDays: [], today: .now, calendar: cal)
        #expect(s.current == 0)
        #expect(s.best == 0)
        #expect(s.lastSeven == Array(repeating: false, count: 7))
        #expect(s.nextMilestone == 7)
    }

    @Test func openTodayDoesNotBreakStreak() {
        let today = Date.now
        let closed = (1...4).map { day(-$0, from: today) }
        let s = StreakCalculator.summary(closedDays: closed, today: today, calendar: cal)
        #expect(s.current == 4)
    }

    @Test func closingTodayExtendsStreak() {
        let today = Date.now
        let closed = (0...4).map { day(-$0, from: today) }
        let s = StreakCalculator.summary(closedDays: closed, today: today, calendar: cal)
        #expect(s.current == 5)
        #expect(s.lastSeven == [false, false, true, true, true, true, true])
    }

    @Test func missedDayRestartsButKeepsBest() {
        let today = Date.now
        // Ten-day run ending a week ago, then a gap, then yesterday.
        let old = (8...17).map { day(-$0, from: today) }
        let s = StreakCalculator.summary(closedDays: old + [day(-1, from: today)], today: today, calendar: cal)
        #expect(s.current == 1)
        #expect(s.best == 10)
    }

    @Test func gapOfTwoDaysEndsStreak() {
        let today = Date.now
        let s = StreakCalculator.summary(closedDays: [day(-2, from: today), day(-3, from: today)], today: today, calendar: cal)
        #expect(s.current == 0)
        #expect(s.best == 2)
    }

    @Test func nextMilestoneFollowsCurrent() {
        let today = Date.now
        let closed = (0..<21).map { day(-$0, from: today) }
        let s = StreakCalculator.summary(closedDays: closed, today: today, calendar: cal)
        #expect(s.current == 21)
        #expect(s.nextMilestone == 50)
    }

    @Test func duplicateClosesCountOnce() {
        let today = Date.now
        let d = day(-1, from: today)
        let s = StreakCalculator.summary(closedDays: [d, d.addingTimeInterval(3600)], today: today, calendar: cal)
        #expect(s.current == 1)
    }
}
