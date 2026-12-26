import DesignSystem
import Domain
import Foundation
import Persistence
import SwiftData
import SwiftUI

/// Everything Today needs, computed from the store for one moment.
struct DayData {
    var now: Date
    var profile: Profile
    var routine: Routine?
    var activeSession: WorkoutSession?
    var workoutDone: Bool
    var setsLogged: Int
    var setsPlanned: Int
    var proteinToday: Double
    var waterToday: Double
    var kcalToday: Double
    var mealsLogged: Set<String>
    var mealCount: Int
    var focusDoneToday: Int
    var focusPlannedToday: Int
    var postponed: [Area: Int]
    var blocks: [DayBlock]
    var streak: StreakSummary
    var closedToday: Bool
    var runningFocus: FocusSession?

    var trainProgress: Double {
        if routine == nil || workoutDone { return 1 }
        return setsPlanned > 0 ? Double(setsLogged) / Double(setsPlanned) : 0
    }
    var eatProgress: Double {
        if profile.tracksProtein, profile.proteinTargetG > 0 { return proteinToday / profile.proteinTargetG }
        return mealCount > 0 ? Double(mealsLogged.count) / Double(mealCount) : 0
    }
    var workProgress: Double {
        focusPlannedToday > 0 ? Double(focusDoneToday) / Double(focusPlannedToday) : 1
    }

    var bedtime: Date {
        // Sleep after midnight belongs to the night that follows this day.
        let minute = profile.sleepTime <= profile.wakeTime ? profile.sleepTime + 24 * 60 : profile.sleepTime
        return DayPlanner.at(minute, on: now, calendar: .current)
    }
    var wake: Date { DayPlanner.at(profile.wakeTime, on: now, calendar: .current) }

    /// Everything stored that Today reads, as fetched by the view.
    struct Records {
        var routines: [Routine] = []
        var sessions: [WorkoutSession] = []
        var meals: [PlannedMeal] = []
        var mealLogs: [MealLog] = []
        var waterLogs: [WaterLog] = []
        var allocations: [Allocation] = []
        var focusSessions: [FocusSession] = []
        var postponements: [Postponement] = []
        var closes: [DayClose] = []
    }

    static func make(now: Date, profile: Profile, records r: Records, meetings: [MeetingInput]) -> DayData {
        let routines = r.routines, sessions = r.sessions, meals = r.meals, mealLogs = r.mealLogs
        let waterLogs = r.waterLogs, allocations = r.allocations, focusSessions = r.focusSessions
        let postponements = r.postponements, closes = r.closes
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: now)
        let training = TrainingLog(routines: routines, sessions: sessions)
        let routine = training.routine(on: now)
        let todaysSessions = sessions.filter { !$0.manual && cal.isDate($0.startedAt, inSameDayAs: now) }
        let active = todaysSessions.first { $0.endedAt == nil }
        let done = todaysSessions.contains { $0.endedAt != nil }
        let setsLogged = todaysSessions.reduce(0) { $0 + $1.sets.count }
        let rules = training.rules(on: now, profile: profile)
        let setsPlanned = routine?.items.reduce(0) { $0 + rules.sets(for: $1) } ?? 0

        let logsToday = mealLogs.filter { cal.isDate($0.day, inSameDayAs: now) }
        let mealNames = Set(logsToday.map(\.mealName))

        let focusToday = focusSessions.filter { cal.isDate($0.start, inSameDayAs: now) }
        let isWorkday = profile.workDays.contains(weekday)
        let focusInputs: [FocusInput] = isWorkday ? allocations.sorted { $0.order < $1.order }.map { a in
            let daily = a.dailyMinutes(workDays: profile.workDays.count)
            let doneKind = focusToday.filter { $0.kind == a.kind }.reduce(0) { $0 + $1.minutes }
            return FocusInput(kind: a.kind, blockMinutes: a.blockMinutes, minutesToday: max(daily - doneKind, 0))
        } : []
        let focusPlanned = isWorkday ? allocations.reduce(0) { $0 + $1.dailyMinutes(workDays: profile.workDays.count) } : 0

        var postponed: [Area: Int] = [:]
        for p in postponements where cal.isDate(p.day, inSameDayAs: now) { postponed[p.area] = p.minutes }

        var input = DayPlanInput(day: now)
        input.workout = routine.map { DayPlanInput.Workout(name: $0.name, focus: $0.focus, minutes: profile.sessionMinutes, done: done) }
        input.trainingTime = profile.trainingTime
        input.trainingTimes = profile.trainingCandidates
        let ideas = meals.ideas(on: now, for: profile, swaps: Cooking.shared.swaps(on: now))
        input.meals = meals.map { MealInput(name: $0.name, detail: ideas[$0.name]?.shownTitle ?? $0.detail, time: $0.time, logged: mealNames.contains($0.name)) }
        input.meetings = meetings
        input.focus = focusInputs
        input.workStart = profile.workStart
        input.workEnd = profile.workEnd
        input.postponed = postponed
        let blocks = DayPlanner.plan(input)

        return DayData(
            now: now,
            profile: profile,
            routine: routine,
            activeSession: active,
            workoutDone: done,
            setsLogged: setsLogged,
            setsPlanned: setsPlanned,
            proteinToday: logsToday.reduce(0) { $0 + $1.proteinG },
            waterToday: waterLogs.filter { cal.isDate($0.day, inSameDayAs: now) }.reduce(0) { $0 + $1.ml },
            kcalToday: logsToday.reduce(0) { $0 + $1.kcal },
            mealsLogged: mealNames,
            mealCount: meals.count,
            focusDoneToday: focusToday.reduce(0) { $0 + $1.minutes },
            focusPlannedToday: focusPlanned,
            postponed: postponed,
            blocks: blocks,
            streak: StreakCalculator.summary(closedDays: closes.map(\.day), today: now),
            closedToday: closes.contains { cal.isDate($0.day, inSameDayAs: now) },
            runningFocus: focusSessions.first { $0.end == nil }
        )
    }
}
