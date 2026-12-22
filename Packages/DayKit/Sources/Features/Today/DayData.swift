import DesignSystem
import Domain
import Foundation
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

    var bedtime: Date { DayPlanner.at(profile.sleepTime, on: now, calendar: .current) }
    var wake: Date { DayPlanner.at(profile.wakeTime, on: now, calendar: .current) }

    static func make(
        now: Date,
        profile: Profile,
        routines: [Routine],
        sessions: [WorkoutSession],
        meals: [PlannedMeal],
        mealLogs: [MealLog],
        waterLogs: [WaterLog],
        allocations: [Allocation],
        focusSessions: [FocusSession],
        postponements: [Postponement],
        closes: [DayClose],
        meetings: [MeetingInput]
    ) -> DayData {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: now)
        let routine = routines.first { $0.weekdays.contains(weekday) }
        let todaysSessions = sessions.filter { !$0.manual && cal.isDate($0.startedAt, inSameDayAs: now) }
        let active = todaysSessions.first { $0.endedAt == nil }
        let done = todaysSessions.contains { $0.endedAt != nil }
        let setsLogged = todaysSessions.reduce(0) { $0 + $1.sets.count }
        let setsPlanned = routine?.items.reduce(0) { $0 + $1.sets } ?? 0

        let logsToday = mealLogs.filter { cal.isDate($0.day, inSameDayAs: now) }
        let mealNames = Set(logsToday.map(\.mealName))

        let focusToday = focusSessions.filter { cal.isDate($0.start, inSameDayAs: now) }
        let isWorkday = !cal.isDateInWeekend(now)
        let focusInputs: [FocusInput] = isWorkday ? allocations.sorted { $0.order < $1.order }.map { a in
            let daily = a.weeklyMinutes / 5
            let doneKind = focusToday.filter { $0.kind == a.kind }.reduce(0) { $0 + $1.minutes }
            return FocusInput(kind: a.kind, blockMinutes: a.blockMinutes, minutesToday: max(daily - doneKind, 0))
        } : []
        let focusPlanned = isWorkday ? allocations.reduce(0) { $0 + $1.weeklyMinutes / 5 } : 0

        var postponed: [Area: Int] = [:]
        for p in postponements where cal.isDate(p.day, inSameDayAs: now) { postponed[p.area] = p.minutes }

        let blocks = DayPlanner.plan(
            day: now,
            routine: routine.map { (name: $0.name, focus: $0.focus, minutes: profile.sessionMinutes, done: done) },
            trainingTime: profile.trainingTime,
            meals: meals.map { MealInput(name: $0.name, detail: $0.detail, time: $0.time, logged: mealNames.contains($0.name)) },
            meetings: meetings,
            focus: focusInputs,
            workStart: profile.workStart,
            workEnd: profile.workEnd,
            postponed: postponed
        )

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
            closedToday: closes.contains { cal.isDate($0.day, inSameDayAs: now) }
        )
    }
}
