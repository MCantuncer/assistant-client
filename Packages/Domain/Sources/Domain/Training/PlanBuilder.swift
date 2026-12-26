import Foundation

/// The plan the app writes from the answers. Plain values; saved by PlanStore.
public struct GeneratedPlan: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let exerciseKey: String
        public let sets: Int
        public let repLow: Int
        public let repHigh: Int
        public let restSeconds: Int
        public let startWeightKg: Double?
    }
    public struct RoutinePlan: Equatable, Sendable {
        public let name: String
        public let focus: String
        public let weekdays: [Int]
        public let items: [Item]
    }
    public struct Meal: Equatable, Sendable {
        public let name: String
        public let detail: String
        public let time: Int
        public let proteinG: Double
        public let kcal: Double
    }
    public struct Allocation: Equatable, Sendable {
        public let kind: String
        public let weeklyMinutes: Int
        public let blockMinutes: Int
    }
    public struct GoalPlan: Equatable, Sendable {
        public let title: String
        public let detail: String
    }

    public var splitName: String
    public var energy: EnergyPlan
    public var nutrition: NutritionPlan
    /// Start minutes for training, earliest first; the day planner uses the first free one.
    public var trainingTimes: [Int]
    /// The first choice.
    public var trainingTime: Int { trainingTimes.first ?? 18 * 60 }
    public var routines: [RoutinePlan]
    public var meals: [Meal]
    public var allocations: [Allocation]
    public var goals: [GoalPlan]
}

/// Builds the first plan from proven templates, on the device.
public enum PlanBuilder {
    /// Weekdays (1 Sunday ... 7 Saturday) in the order of a week that starts on Monday.
    public static func ordered(_ days: Set<Int>) -> [Int] { days.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 } }

    /// The `count` chosen days with the fewest back-to-back sessions.
    public static func spread(_ days: Set<Int>, to count: Int) -> Set<Int> {
        guard days.count > count else { return days }
        func neighbours(_ set: Set<Int>) -> Int { set.filter { set.contains($0 % 7 + 1) }.count }
        var best = days
        while best.count > count {
            best = ordered(best).map { best.subtracting([$0]) }.min { neighbours($0) < neighbours($1) } ?? best
        }
        return best
    }

    public static func exerciseCount(for sessionMinutes: Int) -> Int {
        switch sessionMinutes {
        case ..<40: 3
        case ..<55: 4
        case ..<70: 5
        default: 6
        }
    }

    private typealias Day = (name: String, focus: String, patterns: [Pattern])

    private static let fullA: Day = ("Full Body A", "Squat, press, row", [.squat, .horizontalPush, .horizontalPull, .shoulderIso, .biceps, .core])
    private static let fullB: Day = ("Full Body B", "Hinge, overhead, pull", [.hinge, .verticalPush, .verticalPull, .lunge, .triceps, .calves])
    private static let upper: Day = ("Upper", "Chest, back, shoulders, arms", [.horizontalPush, .horizontalPull, .verticalPush, .verticalPull, .biceps, .triceps])
    private static let lower: Day = ("Lower", "Legs and core", [.squat, .hinge, .lunge, .calves, .core])
    private static let push: Day = ("Push", "Chest, shoulders, triceps", [.horizontalPush, .verticalPush, .chestIso, .shoulderIso, .triceps])
    private static let pull: Day = ("Pull", "Back and biceps", [.verticalPull, .horizontalPull, .biceps, .core])
    private static let legs: Day = ("Legs", "Quads, hamstrings, calves", [.squat, .hinge, .lunge, .calves, .core])

    /// Split by days a week: 2 to 3 full body, 4 upper/lower, 5 to 6 push/pull/legs.
    private static func split(days: Int) -> (name: String, schedule: [Day]) {
        switch days {
        case ...2: ("Full Body", [fullA, fullB])
        case 3: ("Full Body", [fullA, fullB, fullA])
        case 4: ("Upper / Lower", [upper, lower, upper, lower])
        case 5: ("Push / Pull / Legs + Upper / Lower", [push, pull, legs, upper, lower])
        default: ("Push / Pull / Legs", [push, pull, legs, push, pull, legs])
        }
    }

    public static func roundWeight(_ kg: Double, increment: Double) -> Double {
        guard increment > 0 else { return kg }
        return max(increment, (kg / increment).rounded() * increment)
    }

    public static func build(_ a: InterviewAnswers) -> GeneratedPlan {
        let weekdays = ordered(a.trainingDays.isEmpty ? [2, 4, 6] : a.trainingDays)
        let (splitName, schedule) = split(days: weekdays.count)
        let count = exerciseCount(for: a.sessionMinutes)

        // Group identical days so "Full Body A" on Mon and Fri is one routine.
        var routines: [GeneratedPlan.RoutinePlan] = []
        for (weekday, day) in zip(weekdays, schedule) {
            if let existing = routines.firstIndex(where: { $0.name == day.name }) {
                let r = routines[existing]
                routines[existing] = .init(name: r.name, focus: r.focus, weekdays: r.weekdays + [weekday], items: r.items)
            } else {
                routines.append(.init(name: day.name, focus: day.focus, weekdays: [weekday], items: items(for: day.patterns, count: count, answers: a)))
            }
        }

        let goal = a.goal ?? .stayFit
        let body = a.body() ?? fallbackBody
        let movement = a.movement ?? .someWalking
        let hours = Double(weekdays.count * a.sessionMinutes) / 60
        let energy = EnergyPlan.make(
            body: body, goal: goal, pace: a.effectivePace, experience: a.trainingLevel, movement: movement, trainingHoursPerWeek: hours
        )
        let nutrition = NutritionPlan.make(
            body: body, goal: goal, pace: a.effectivePace, targetKcal: energy.targetKcal, movement: movement, averageSteps: a.averageSteps
        )

        let allocations = a.focusKinds
            .filter { $0.weeklyHours > 0 && !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { kind in
                GeneratedPlan.Allocation(
                    kind: kind.name,
                    weeklyMinutes: kind.weeklyHours * 60,
                    blockMinutes: kind.name.lowercased().contains("deep") ? 90 : 60
                )
            }

        return GeneratedPlan(
            splitName: splitName,
            energy: energy,
            nutrition: nutrition,
            trainingTimes: trainingMinutes(a),
            routines: routines,
            meals: mealPlan(a, nutrition: nutrition, energy: energy),
            allocations: allocations,
            goals: GoalWriter.goals(a, body: body, energy: energy, nutrition: nutrition, routines: routines)
        )
    }

    /// Only for previews and tests; onboarding does not finish without the body numbers.
    static let fallbackBody = BodyProfile(sex: .male, age: 30, heightCm: 178, weightKg: 75)

    public static func items(for patterns: [Pattern], count: Int, answers a: InterviewAnswers) -> [GeneratedPlan.Item] {
        let goal = a.goal ?? .stayFit
        let weight = (a.body() ?? fallbackBody).weightKg
        var used = Set<String>()
        var result: [GeneratedPlan.Item] = []
        for pattern in patterns where result.count < count {
            guard let t = ExerciseLibrary.pick(pattern, for: a.equipment), !used.contains(t.key) else { continue }
            used.insert(t.key)
            let reps = t.isMain ? goal.mainReps : goal.accessoryReps
            let sets = t.isMain && goal == .getStronger ? 4 : 3
            let rest = t.isMain ? (goal == .getStronger ? 180 : 120) : 75
            let start = t.startRatio.map { roundWeight($0 * weight, increment: t.increment) }
            result.append(.init(exerciseKey: t.key, sets: sets, repLow: reps.lowerBound, repHigh: reps.upperBound, restSeconds: rest, startWeightKg: start))
        }
        return result
    }

    public static func trainingMinute(_ time: InterviewAnswers.TrainingTime, _ a: InterviewAnswers) -> Int {
        switch time {
        case .morning: a.wakeTime + 45
        case .midday: 12 * 60 + 15
        case .evening: a.workEnd + 30
        }
    }

    /// Start times for the chosen times of day, earliest first. A session ends at least 90 minutes
    /// before bed; when no chosen time allows that, it moves up to the latest one that does.
    public static func trainingMinutes(_ a: InterviewAnswers) -> [Int] {
        let times = a.trainingTimes.isEmpty ? [.evening] : a.trainingTimes
        let latest = a.bedMinute - 90 - a.sessionMinutes
        let fitting = InterviewAnswers.TrainingTime.allCases.filter(times.contains).map { trainingMinute($0, a) }.filter { $0 <= latest }
        return fitting.isEmpty ? [latest / 15 * 15] : fitting
    }

    static func mealPlan(_ a: InterviewAnswers, nutrition: NutritionPlan, energy: EnergyPlan) -> [GeneratedPlan.Meal] {
        let count = min(max(a.mealsPerDay ?? 3, 2), 5)
        let start = trainingMinutes(a)[0]
        let times = MealTimes.make(count: count, wake: a.wakeTime, sleep: a.sleepTime, training: start..<(start + a.sessionMinutes))
        let protein = (nutrition.proteinG / Double(count)).rounded()
        let kcal = (energy.targetKcal / Double(count) / 10).rounded() * 10
        let names = MealTimes.names(count: count)
        let ideas = MealIdeas.make(for: names.map { .init(name: $0, proteinG: protein, kcal: kcal) }, pattern: a.eating ?? .everything, day: 0)
        return zip(names, zip(times, ideas)).map { name, slot in
            .init(name: name, detail: slot.1.title, time: slot.0, proteinG: protein, kcal: kcal)
        }
    }
}
