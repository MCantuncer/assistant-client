import Foundation

/// The plan the app writes from the answers. Plain values; saved by PlanStore.
public struct GeneratedPlan: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let exerciseKey: String
        public let isMain: Bool
        public let sets: Int
        public let repLow: Int
        public let repHigh: Int
        public let restSeconds: Int
        /// Nil when the first session has to find it.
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
    public var scheme: TrainingScheme
    /// Hard sets a week for each muscle.
    public var weeklySets: [Muscle: Double]
    /// Muscles the time does not cover: under four sets a week.
    public var shortMuscles: [Muscle] {
        Muscle.allCases.filter { $0 != .calves && $0 != .core && weeklySets[$0, default: 0] < TrainingScheme.minimumWeeklySets }
    }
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

    /// Every exercise of the week as `SetGrowth` reads it.
    public var growthSlots: [SetGrowth.Slot] {
        routines.flatMap { r in r.items.map { .init(routine: r.name, exerciseKey: $0.exerciseKey, isMain: $0.isMain, sets: $0.sets) } }
    }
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

    public static func build(_ a: InterviewAnswers, tuning: PlanTuning = .init()) -> GeneratedPlan {
        let weekdays = ordered(a.trainingDays.isEmpty ? [2, 4, 6] : a.trainingDays)
        let (splitName, schedule) = SplitPlanner.plan(weekdays)
        let goal = a.goal ?? .stayFit
        let scheme = TrainingScheme.make(goal: goal, level: a.trainingLevel)
        let filler = WeekFiller(
            scheme: scheme, equipment: a.equipment, level: a.trainingLevel, joints: a.carefulJoints, sessionMinutes: a.sessionMinutes
        )
        let week = filler.fill(schedule)

        // Identical days are one routine, so "Upper" on Monday and Thursday shares its exercises and weights.
        var routines: [GeneratedPlan.RoutinePlan] = []
        for (weekday, day) in zip(weekdays, schedule) {
            if let i = routines.firstIndex(where: { $0.name == day.name }) {
                let r = routines[i]
                routines[i] = .init(name: r.name, focus: r.focus, weekdays: r.weekdays + [weekday], items: r.items)
            } else {
                let items = week.days[day.name, default: []].map { item($0, scheme: scheme, known: a.knownLifts) }
                routines.append(.init(name: day.name, focus: day.focus, weekdays: [weekday], items: items))
            }
        }

        let body = a.body() ?? fallbackBody
        let movement = a.movement ?? .someWalking
        let hours = Double(weekdays.count * a.sessionMinutes) / 60
        let energy = EnergyPlan.make(
            body: body, goal: goal, pace: a.effectivePace, experience: a.trainingLevel, movement: movement, trainingHoursPerWeek: hours
        ).tuned(by: tuning)
        let nutrition = NutritionPlan.make(
            body: body, goal: goal, pace: a.effectivePace, targetKcal: energy.targetKcal, movement: movement,
            averageSteps: a.averageSteps, extraSteps: tuning.steps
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
            scheme: scheme,
            weeklySets: week.weeklySets,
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

    private static func item(_ entry: WeekFiller.Entry, scheme: TrainingScheme, known: [String: InterviewAnswers.KnownLift]) -> GeneratedPlan.Item {
        let work = entry.isMain ? scheme.main : scheme.accessory
        let exercise = entry.exercise
        // Without weight to add, more reps are the way to make a set hard.
        let reps = exercise.isWeighted ? work.reps : 8...20
        let start = known[exercise.key].flatMap {
            StartWeight.from($0, reps: reps, repsLeft: scheme.repsLeft.upperBound, increment: exercise.increment)
        }
        return .init(
            exerciseKey: exercise.key, isMain: entry.isMain, sets: entry.sets, repLow: reps.lowerBound, repHigh: reps.upperBound,
            restSeconds: work.restSeconds, startWeightKg: start
        )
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
