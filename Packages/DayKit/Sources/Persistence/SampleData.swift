#if DEBUG
import Foundation
import Domain
import SwiftData

/// Sample data for screenshots and the simulator. Only runs with the `-demo`
/// launch argument and an empty store; never on a normal launch.
public enum SampleData {
    public static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }

    /// The worked example from the plan logic doc.
    public static var answers: InterviewAnswers {
        var a = InterviewAnswers()
        a.sex = .male
        a.birthYear = Calendar.current.component(.year, from: .now) - 32
        a.heightCm = 180
        a.weightKg = 102
        a.movement = .someWalking
        a.averageSteps = 6_200
        a.goal = .loseFat
        a.hasHealthLimit = false
        a.experience = .some
        a.trainingDays = [2, 3, 5, 6]
        a.knownLifts = [
            "back-squat": .init(weightKg: 90, reps: 6), "bench-press": .init(weightKg: 75, reps: 6),
            "romanian-deadlift": .init(weightKg: 90, reps: 8), "overhead-press": .init(weightKg: 45, reps: 6),
        ]
        a.eating = .everything
        a.mealsPerDay = 4
        return a
    }

    public static func seedIfNeeded(_ context: ModelContext) {
        guard isRequested, (try? context.fetchCount(FetchDescriptor<Profile>())) == 0 else { return }
        let answers = self.answers
        try? PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)

        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        for offset in 1...12 {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            context.insert(DayClose(day: day, trainDone: offset % 2 == 0, eatDone: true, workDone: offset % 3 != 0, restDay: offset % 2 == 1))
        }

        // Weights the first sessions would have found.
        for exercise in (try? context.fetch(FetchDescriptor<Exercise>())) ?? [] where exercise.needsWeight {
            let first = ExerciseLibrary.byKey(exercise.key)?.firstWeightKg ?? 0
            exercise.workingWeightKg = max(first * 2, exercise.incrementKg * 4)
        }

        // Three past weeks of sessions for every routine.
        let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        for week in 1...3 {
            for routine in routines {
                let date = cal.date(byAdding: .day, value: -7 * week + routine.order, to: today)!.addingTimeInterval(18 * 3600)
                let session = WorkoutSession(routineName: routine.name, startedAt: date)
                session.endedAt = date.addingTimeInterval(3600)
                context.insert(session)
                for item in routine.orderedItems {
                    guard let e = item.exercise else { continue }
                    let w = max((e.workingWeightKg ?? 0) - Double(week - 1) * e.incrementKg, 0)
                    for s in 0..<item.sets {
                        let log = SetLog(exerciseKey: e.key, weightKg: w, reps: item.repHigh - s, loggedAt: date.addingTimeInterval(Double(s) * 150))
                        context.insert(log)
                        log.session = session
                    }
                }
            }
        }

        // `-routineIcons`: one routine of every type, so a screenshot shows every icon.
        if ProcessInfo.processInfo.arguments.contains("-routineIcons") {
            let names = ["Push", "Pull", "Legs", "Upper", "Lower", "Core", "Cardio", "Mobility"]
            for routine in routines { routine.order += names.count }
            for (i, name) in names.enumerated() {
                context.insert(Routine(name: name, focus: "", weekdays: [i % 7 + 1], order: i))
            }
        }

        let meals = (try? context.fetch(FetchDescriptor<PlannedMeal>(sortBy: [SortDescriptor(\.time)]))) ?? []
        if let first = meals.first {
            context.insert(MealLog(day: .now, mealName: first.name, proteinG: first.proteinG, kcal: first.kcal, asPlanned: true))
        }
        context.insert(WaterLog(day: .now, ml: 750))
        let focus = FocusSession(kind: "Deep Work", start: .now.addingTimeInterval(-5400))
        focus.end = .now.addingTimeInterval(-1800)
        context.insert(focus)
        try? context.save()
    }
}
#endif
