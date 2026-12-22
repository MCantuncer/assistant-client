import Foundation

/// One block on the day's timeline.
public struct DayBlock: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case workout(routine: String)
        case meal(name: String)
        case meeting(calendar: String)
        case focus(kind: String)
    }
    public enum Status: Equatable, Sendable { case planned, done }

    public var id: String
    public var kind: Kind
    public var title: String
    public var subtitle: String
    public var start: Date
    public var end: Date
    public var status: Status = .planned
    public var postponedMinutes: Int = 0

    public var area: Area {
        switch kind {
        case .workout: .train
        case .meal: .eat
        case .meeting, .focus: .work
        }
    }

    /// Meetings come from the calendar and move there, so they cannot be postponed here.
    public var canPostpone: Bool {
        if case .meeting = kind { return false }
        return status == .planned
    }
}

public struct MeetingInput: Sendable, Equatable {
    public var id: String
    public var title: String
    public var calendar: String
    public var start: Date
    public var end: Date

    public init(id: String, title: String, calendar: String, start: Date, end: Date) {
        self.id = id
        self.title = title
        self.calendar = calendar
        self.start = start
        self.end = end
    }
}

public struct MealInput: Sendable, Equatable {
    public var name: String
    public var detail: String
    public var time: Int
    public var logged: Bool

    public init(name: String, detail: String, time: Int, logged: Bool) {
        self.name = name
        self.detail = detail
        self.time = time
        self.logged = logged
    }
}

public struct FocusInput: Sendable, Equatable {
    public var kind: String
    public var blockMinutes: Int
    /// Minutes still to place today.
    public var minutesToday: Int

    public init(kind: String, blockMinutes: Int, minutesToday: Int) {
        self.kind = kind
        self.blockMinutes = blockMinutes
        self.minutesToday = minutesToday
    }
}

/// Everything the planner needs to lay out one day.
public struct DayPlanInput: Sendable {
    public struct Workout: Sendable, Equatable {
        public var name: String
        public var focus: String
        public var minutes: Int
        public var done: Bool

        public init(name: String, focus: String, minutes: Int, done: Bool) {
            self.name = name
            self.focus = focus
            self.minutes = minutes
            self.done = done
        }
    }

    public var day: Date
    public var workout: Workout?
    public var trainingTime = 18 * 60
    /// Other acceptable start minutes, in order of preference. When set, the
    /// workout goes at the first one that does not clash with a meeting.
    public var trainingTimes: [Int] = []
    public var meals: [MealInput] = []
    public var meetings: [MeetingInput] = []
    public var focus: [FocusInput] = []
    public var workStart = 9 * 60
    public var workEnd = 18 * 60
    /// Minutes each area was postponed today.
    public var postponed: [Area: Int] = [:]

    public init(day: Date) {
        self.day = day
    }
}

/// Lays out today's plan: workout, meals, meetings, and focus blocks in open time.
public enum DayPlanner {
    public static func at(_ minute: Int, on day: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .minute, value: minute, to: calendar.startOfDay(for: day))!
    }

    public static func plan(_ input: DayPlanInput, calendar: Calendar = .current) -> [DayBlock] {
        let day = input.day
        let routine = input.workout
        let trainingTime = input.trainingTime
        let meals = input.meals
        let meetings = input.meetings
        let focus = input.focus
        let workStart = input.workStart
        let workEnd = input.workEnd
        let postponed = input.postponed
        var blocks: [DayBlock] = []

        for meeting in meetings {
            blocks.append(DayBlock(id: "meeting-\(meeting.id)", kind: .meeting(calendar: meeting.calendar), title: meeting.title,
                                   subtitle: meeting.calendar, start: meeting.start, end: meeting.end))
        }

        if let routine {
            let shift = postponed[.train] ?? 0
            let length = Double(routine.minutes) * 60
            let candidates = input.trainingTimes.isEmpty ? [trainingTime] : input.trainingTimes
            let chosen = candidates.first { minute in
                let s = at(minute + shift, on: day, calendar: calendar)
                return !meetings.contains { $0.start < s.addingTimeInterval(length) && s < $0.end }
            } ?? candidates[0]
            let start = at(chosen + shift, on: day, calendar: calendar)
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
    public static func freeSlots(from start: Date, to end: Date, busy: [(Date, Date)]) -> [(Date, Date)] {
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
    public static func upFirst(_ blocks: [DayBlock], now: Date) -> DayBlock? {
        blocks.first { $0.status == .planned && $0.end > now }
    }

    /// Open minutes left between now and bedtime, outside blocks.
    public static func openMinutes(_ blocks: [DayBlock], now: Date, bedtime: Date) -> Int {
        guard bedtime > now else { return 0 }
        let free = freeSlots(from: now, to: bedtime, busy: blocks.filter { $0.status == .planned }.map { ($0.start, $0.end) })
        return Int(free.reduce(0) { $0 + $1.1.timeIntervalSince($1.0) } / 60)
    }
}
