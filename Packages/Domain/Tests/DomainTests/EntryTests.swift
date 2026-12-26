import Foundation
import Testing
@testable import Domain

struct NumberEntryTests {
    private func typing(_ keys: String, value: Double? = nil, unit: NumberEntry.Unit) -> NumberEntry {
        var entry = NumberEntry(value: value, unit: unit)
        for key in keys {
            if key == "." { entry.typePoint() } else if key == "<" { entry.delete() } else if let digit = key.wholeNumberValue { entry.type(digit: digit) }
        }
        return entry
    }

    @Test func typingReplacesTheOldValue() {
        #expect(typing("", value: 75, unit: .kg).value == 75)
        #expect(typing("102", value: 75, unit: .kg).value == 102)
        #expect(typing("102.5", unit: .kg).text == "102.5")
    }

    @Test func limitsWhatCanBeTyped() {
        #expect(typing("1025", unit: .kg).typed == "102")
        #expect(typing("102.55", unit: .kg).typed == "102.5")
        #expect(typing("180.5", unit: .cm).typed == "180")
        #expect(typing(".", unit: .kg).typed.isEmpty)
        #expect(typing("10<<", unit: .kg).value == nil)
        #expect(typing("<", value: 75, unit: .kg).value == nil)
    }

    @Test func poundsAndFeet() throws {
        #expect(abs(try #require(typing("225", unit: .lb).value) - 102.06) < 0.01)
        let tall = typing("511", unit: .ft)
        #expect(tall.text == "5′11″")
        #expect(abs(try #require(tall.value) - 180.34) < 0.01)
        #expect(typing("513", unit: .ft).value == nil)
    }

    @Test func changingTheUnitKeepsTheValue() throws {
        var entry = typing("102", unit: .kg)
        entry.change(to: .lb)
        #expect(entry.text == "224.9")
        entry.change(to: .kg)
        #expect(entry.value == 102)
    }
}

struct WeightTextTests {
    @Test func followsTheUnit() {
        let kg = WeightText(metric: true), lb = WeightText(metric: false)
        #expect(kg.whole(96.15) == "96 kg")
        #expect(lb.whole(96.15) == "212 lb")
        #expect(kg.weekly(-0.487) == "0.5 kg")
        #expect(kg.weekly(0.26) == "0.25 kg")
        #expect(kg.range(2.25) == "2 to 3 kg")
        #expect(kg.range(0.9) == "1 to 2 kg")
    }
}

struct SleepScheduleTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func night(_ day: Int, bed: Int, hours: Double) -> DateInterval {
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!.addingTimeInterval(Double(bed) * 60)
        return DateInterval(start: start, duration: hours * 3600)
    }

    @Test func medianAcrossMidnight() {
        let beds = [23 * 60, 23 * 60 + 30, 24 * 60, 24 * 60 + 30, 25 * 60]
        let schedule = SleepSchedule.typical(beds.enumerated().map { night($0.offset + 1, bed: $0.element, hours: 7.5) }, calendar: calendar)
        #expect(schedule == SleepSchedule(sleepTime: 0, wakeTime: 7 * 60 + 30))
    }

    @Test func fewNightsAndNapsAreNotEnough() {
        let nights = (1...4).map { night($0, bed: 23 * 60, hours: 8) }
        #expect(SleepSchedule.typical(nights + [night(8, bed: 14 * 60, hours: 1)], calendar: calendar) == nil)
    }
}
