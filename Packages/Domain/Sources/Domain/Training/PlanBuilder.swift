import Foundation

/// Answers from the onboarding interview (about eight questions, one per screen).
public struct InterviewAnswers: Equatable, Sendable {
    public enum TrainingTime: String, CaseIterable, Identifiable, Sendable {
        case morning, midday, evening
        public var id: String { rawValue }
    }

    public struct FocusKind: Equatable, Identifiable, Sendable {
        public var id = UUID()
        public var name: String
        public var weeklyHours: Int

        public init(name: String, weeklyHours: Int) {
            self.name = name
            self.weeklyHours = weeklyHours
        }
    }

    /// Every goal that applies. The first in `TrainingGoal.allCases` order leads
    /// the training style; protein and calories consider all of them.
    public var goals: Set<TrainingGoal> = [.buildMuscle]
    public var daysPerWeek = 3
    /// Every time of day that works, in any order. The plan uses the first one
    /// that is free on a given day.
    public var trainingTimes: Set<TrainingTime> = [.evening]
    /// Everything available. Exercises are picked from the best of them.
    public var equipment: Set<Equipment> = [.gym]
    public var sessionMinutes = 60
    public var bodyWeightKg: Double = 75
    public var mealsPerDay = 3
    public var tracksProtein = true
    public var tracksCalories = false
    public var workStart = 9 * 60
    public var workEnd = 18 * 60
    public var focusKinds: [FocusKind] = [
        FocusKind(name: "Deep Work", weeklyHours: 15),
        FocusKind(name: "Code Review", weeklyHours: 5),
    ]
    public var wakeTime = 7 * 60
    public var sleepTime = 23 * 60

    public init() {}

    /// The goal that sets rep ranges, progression and the approach.
    public var goal: TrainingGoal {
        TrainingGoal.allCases.first { goals.contains($0) } ?? .buildMuscle
    }
}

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
    /// Start minutes for training, earliest first; the day planner uses the first free one.
    public var trainingTimes: [Int]
    /// The first choice.
    public var trainingTime: Int { trainingTimes.first ?? 18 * 60 }
    public var routines: [RoutinePlan]
    public var meals: [Meal]
    public var proteinTargetG: Double
    public var calorieTarget: Double
    public var waterTargetMl: Double
    public var allocations: [Allocation]
    public var approach: String
    public var goals: [GoalPlan]
}

/// Builds the first plan from proven templates, on the device.
public enum PlanBuilder {
    // Calendar weekdays: 1 Sunday, 2 Monday ... 7 Saturday.
    public static func trainingWeekdays(_ days: Int) -> [Int] {
        switch days {
        case ...2: [2, 5]
        case 3: [2, 4, 6]
        case 4: [2, 3, 5, 6]
        case 5: [2, 3, 4, 6, 7]
        default: [2, 3, 4, 5, 6, 7]
        }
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
        let (splitName, schedule) = split(days: a.daysPerWeek)
        let weekdays = trainingWeekdays(a.daysPerWeek)
        let count = exerciseCount(for: a.sessionMinutes)

        // Group identical days so "Full Body A" on Mon and Fri is one routine.
        var routines: [GeneratedPlan.RoutinePlan] = []
        for (index, day) in schedule.enumerated() {
            let weekday = weekdays[min(index, weekdays.count - 1)]
            if let existing = routines.firstIndex(where: { $0.name == day.name }) {
                let r = routines[existing]
                routines[existing] = .init(name: r.name, focus: r.focus, weekdays: r.weekdays + [weekday], items: r.items)
            } else {
                routines.append(.init(name: day.name, focus: day.focus, weekdays: [weekday], items: items(for: day.patterns, count: count, answers: a)))
            }
        }

        let protein = proteinTarget(goals: a.goals, weightKg: a.bodyWeightKg)
        let kcal = a.tracksCalories ? calorieTarget(goals: a.goals, weightKg: a.bodyWeightKg) : 0
        let meals = mealPlan(a, protein: protein, kcal: kcal)
        let water = ((a.bodyWeightKg * 35) / 100).rounded() * 100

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
            trainingTimes: trainingMinutes(a),
            routines: routines,
            meals: meals,
            proteinTargetG: protein,
            calorieTarget: kcal,
            waterTargetMl: water,
            allocations: allocations,
            approach: approach(for: a.goal),
            goals: goals(a, routines: routines, protein: protein, allocations: allocations)
        )
    }

    public static func items(for patterns: [Pattern], count: Int, answers a: InterviewAnswers) -> [GeneratedPlan.Item] {
        var used = Set<String>()
        var result: [GeneratedPlan.Item] = []
        for pattern in patterns where result.count < count {
            guard let t = ExerciseLibrary.pick(pattern, for: a.equipment), !used.contains(t.key) else { continue }
            used.insert(t.key)
            let reps = t.isMain ? a.goal.mainReps : a.goal.accessoryReps
            let sets = t.isMain && a.goal == .getStronger ? 4 : 3
            let rest = t.isMain ? (a.goal == .getStronger ? 180 : 120) : 75
            let start = t.startRatio.map { roundWeight($0 * a.bodyWeightKg, increment: t.increment) }
            result.append(.init(exerciseKey: t.key, sets: sets, repLow: reps.lowerBound, repHigh: reps.upperBound, restSeconds: rest, startWeightKg: start))
        }
        return result
    }

    public static func proteinTarget(goal: TrainingGoal, weightKg: Double) -> Double {
        let perKg: Double = switch goal {
        case .buildMuscle: 2.0
        case .getStronger: 1.8
        case .loseFat: 2.2
        case .stayFit: 1.6
        }
        return ((weightKg * perKg) / 5).rounded() * 5
    }

    /// The highest target among the goals.
    public static func proteinTarget(goals: Set<TrainingGoal>, weightKg: Double) -> Double {
        (goals.isEmpty ? [.buildMuscle] : goals).map { proteinTarget(goal: $0, weightKg: weightKg) }.max() ?? 0
    }

    /// Losing fat wins over gaining; losing fat while building muscle or strength
    /// is a slower cut (recomposition).
    public static func calorieTarget(goals: Set<TrainingGoal>, weightKg: Double) -> Double {
        if goals.contains(.loseFat), !goals.isDisjoint(with: [.buildMuscle, .getStronger]) {
            return ((weightKg * 31 * 0.9) / 50).rounded() * 50
        }
        if goals.contains(.loseFat) { return calorieTarget(goal: .loseFat, weightKg: weightKg) }
        let lead = TrainingGoal.allCases.first { goals.contains($0) } ?? .buildMuscle
        return calorieTarget(goal: lead, weightKg: weightKg)
    }

    public static func calorieTarget(goal: TrainingGoal, weightKg: Double) -> Double {
        let maintenance = weightKg * 31
        let factor: Double = switch goal {
        case .buildMuscle: 1.1
        case .loseFat: 0.8
        case .getStronger, .stayFit: 1.0
        }
        return ((maintenance * factor) / 50).rounded() * 50
    }

    public static func trainingMinute(_ time: InterviewAnswers.TrainingTime, _ a: InterviewAnswers) -> Int {
        switch time {
        case .morning: a.wakeTime + 30
        case .midday: 12 * 60 + 15
        case .evening: a.workEnd + 30
        }
    }

    /// Start times for every chosen time of day, earliest first. Never empty.
    public static func trainingMinutes(_ a: InterviewAnswers) -> [Int] {
        let times = a.trainingTimes.isEmpty ? [.evening] : a.trainingTimes
        return InterviewAnswers.TrainingTime.allCases.filter(times.contains).map { trainingMinute($0, a) }
    }

    public static func mealPlan(_ a: InterviewAnswers, protein: Double, kcal: Double) -> [GeneratedPlan.Meal] {
        let breakfast = a.wakeTime + 45
        let dinner = max(a.sleepTime - 210, 18 * 60)
        var meals: [(String, String, Int)] = [
            ("Breakfast", "Eggs, oats and fruit", breakfast),
            ("Lunch", "Chicken, rice and greens", 13 * 60),
        ]
        if a.mealsPerDay >= 4 { meals.append(("Snack", "Greek yogurt and nuts", 16 * 60 + 30)) }
        meals.append(("Dinner", "Salmon, potatoes and salad", dinner))
        let n = Double(meals.count)
        return meals.map { name, detail, time in
            .init(name: name, detail: detail, time: time, proteinG: (protein / n).rounded(), kcal: (kcal / n / 10).rounded() * 10)
        }
    }

    public static func approach(for goal: TrainingGoal) -> String {
        switch goal {
        case .getStronger:
            "Heavy main lifts for 4 to 6 reps. When every set reaches 6 reps, add the smallest step of weight next time."
        case .buildMuscle:
            "Moderate weights in a range of reps. When every set reaches the top of the range, add weight and start again at the bottom."
        case .loseFat:
            "Keep lifting to hold on to muscle, eat a little less, and keep protein high. Add weight when every set reaches the top of the range."
        case .stayFit:
            "Balanced full sessions you can keep up. Add weight or reps when a session feels easy."
        }
    }

    public static func goals(_ a: InterviewAnswers, routines: [GeneratedPlan.RoutinePlan], protein: Double, allocations: [GeneratedPlan.Allocation]) -> [GeneratedPlan.GoalPlan] {
        var goals: [GeneratedPlan.GoalPlan] = [
            .init(title: "Train \(a.daysPerWeek) Days a Week", detail: "Complete 85% of planned workouts for 12 weeks."),
        ]
        let firstWeighted = routines.flatMap(\.items).first { $0.startWeightKg != nil }
        if a.goals.contains(.loseFat) {
            goals.append(.init(title: "Lose 4 to 6 kg", detail: "About half a kilogram a week, keeping every lift."))
        } else if let item = firstWeighted, let name = ExerciseLibrary.byKey(item.exerciseKey)?.name {
            let gain = a.goal == .getStronger ? 15 : 10
            goals.append(.init(title: "Add \(gain) kg to \(name)", detail: "From your working weight today, in 12 weeks."))
        } else {
            goals.append(.init(title: "Build a 21-Day Streak", detail: "Close the day in the evening review three weeks in a row."))
        }
        if a.tracksProtein {
            goals.append(.init(title: "Hit \(Int(protein)) g Protein", detail: "On 6 of 7 days."))
        } else if let first = allocations.first {
            goals.append(.init(title: "\(first.weeklyMinutes / 60) h of \(first.kind) a Week", detail: "Logged with the focus timer."))
        } else {
            goals.append(.init(title: "Build a 21-Day Streak", detail: "Close the day in the evening review three weeks in a row."))
        }
        return goals
    }
}
