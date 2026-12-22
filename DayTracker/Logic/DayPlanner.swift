import Foundation

/// One block on the day's timeline.
nonisolated struct DayBlock: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case workout(routine: String)
        case meal(name: String)
        case meeting(calendar: String)
        case focus(kind: String)
    }
    enum Status: Equatable, Sendable { case planned, done }

    var id: String
    var kind: Kind
    var title: String
    var subtitle: String
    var start: Date
    var end: Date
    var status: Status = .planned
    var postponedMinutes: Int = 0

    var area: Area {
        switch kind {
        case .workout: .train
        case .meal: .eat
        case .meeting, .focus: .work
        }
    }

    /// Meetings come from the calendar and move there, so they cannot be postponed here.
    var canPostpone: Bool {
        if case .meeting = kind { return false }
        return status == .planned
    }
}

nonisolated struct MeetingInput: Sendable, Equatable {
    var id: String
    var title: String
    var calendar: String
    var start: Date
    var end: Date
}

nonisolated struct MealInput: Sendable, Equatable {
    var name: String
    var detail: String
    var time: Int
    var logged: Bool
}

nonisolated struct FocusInput: Sendable, Equatable {
    var kind: String
    var blockMinutes: Int
    /// Minutes still to place today.
    var minutesToday: Int
}

/// Lays out today's plan: workout, meals, meetings, and focus blocks in open time.
nonisolated enum DayPlanner {
    static func at(_ minute: Int, on day: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .minute, value: minute, to: calendar.startOfDay(for: day))!
    }

    static func plan(
        day: Date,
        routine: (name: String, focus: String, minutes: Int, done: Bool)?,
        trainingTime: Int,
        meals: [MealInput],
        meetings: [MeetingInput],
        focus: [FocusInput],
        workStart: Int,
        workEnd: Int,
        postponed: [Area: Int],
        calendar: Calendar = .current
    ) -> [DayBlock] {
        var blocks: [DayBlock] = []

        for meeting in meetings {
            blocks.append(DayBlock(id: "meeting-\(meeting.id)", kind: .meeting(calendar: meeting.calendar), title: meeting.title,
                                   subtitle: meeting.calendar, start: meeting.start, end: meeting.end))
        }

        if let routine {
            let shift = postponed[.train] ?? 0
            let start = at(trainingTime + shift, on: day, calendar: calendar)
            blocks.append(DayBlock(id: "workout", kind: .workout(routine: routine.name), title: routine.name, subtitle: routine.focus,
                                   start: start, end: start.addingTimeInterval(Double(routine.minutes) * 60),
                                   status: routine.done ? .done : .planned, postponedMinutes: shift))
        }

        let mealShift = postponed[.eat] ?? 0
        var mealShiftUsed = false
        for meal in meals.sorted(by: { $0.time < $1.time }) {
            // The postpone moves the next meal that is not logged yet.
            var shift = 0
            if !meal.logged && !mealShiftUsed && mealShift > 0 {
                shift = mealShift
                mealShiftUsed = true
            }
            let start = at(meal.time + shift, on: day, calendar: calendar)
            blocks.append(DayBlock(id: "meal-\(meal.name)", kind: .meal(name: meal.name), title: meal.name, subtitle: meal.detail,
                                   start: start, end: start.addingTimeInterval(30 * 60),
                                   status: meal.logged ? .done : .planned, postponedMinutes: shift))
        }

        // Focus blocks: fill open time inside working hours, around meetings and the workout.
        let busy = blocks.map { ($0.start, $0.end) }
        var free = freeSlots(from: at(workStart, on: day, calendar: calendar), to: at(workEnd, on: day, calendar: calendar), busy: busy)
        let focusShift = Double(postponed[.work] ?? 0) * 60
        var firstFocus = true
        for item in focus {
            var remaining = item.minutesToday
            while remaining >= 30, let index = free.firstIndex(where: { $0.1.timeIntervalSince($0.0) >= 30 * 60 }) {
                let slot = free[index]
                let length = min(Double(min(item.blockMinutes, remaining)) * 60, slot.1.timeIntervalSince(slot.0))
                var start = slot.0
                var shiftMinutes = 0
                if firstFocus && focusShift > 0 {
                    start = start.addingTimeInterval(focusShift)
                    shiftMinutes = Int(focusShift / 60)
                    firstFocus = false
                }
                let end = start.addingTimeInterval(length)
                blocks.append(DayBlock(id: "focus-\(item.kind)-\(Int(start.timeIntervalSince1970))", kind: .focus(kind: item.kind), title: item.kind,
                                       subtitle: "Focus block", start: start, end: end, postponedMinutes: shiftMinutes))
                firstFocus = false
                remaining -= Int(length / 60)
                free[index] = (slot.0.addingTimeInterval(length + 15 * 60), slot.1)
                if free[index].1 <= free[index].0 { free.remove(at: index) }
            }
        }

        return blocks.sorted { $0.start < $1.start }
    }

    /// Open intervals between busy blocks.
    static func freeSlots(from start: Date, to end: Date, busy: [(Date, Date)]) -> [(Date, Date)] {
        var slots: [(Date, Date)] = []
        var cursor = start
        for (s, e) in busy.sorted(by: { $0.0 < $1.0 }) where e > cursor {
            if s > cursor { slots.append((cursor, min(s, end))) }
            cursor = max(cursor, e)
            if cursor >= end { break }
        }
        if cursor < end { slots.append((cursor, end)) }
        return slots.filter { $0.1 > $0.0 }
    }

    /// The first block that is not done and has not ended.
    static func upFirst(_ blocks: [DayBlock], now: Date) -> DayBlock? {
        blocks.first { $0.status == .planned && $0.end > now }
    }

    /// Open minutes left between now and bedtime, outside blocks.
    static func openMinutes(_ blocks: [DayBlock], now: Date, bedtime: Date) -> Int {
        guard bedtime > now else { return 0 }
        let free = freeSlots(from: now, to: bedtime, busy: blocks.filter { $0.status == .planned }.map { ($0.start, $0.end) })
        return Int(free.reduce(0) { $0 + $1.1.timeIntervalSince($1.0) } / 60)
    }
}
