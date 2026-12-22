import Foundation
import SwiftData

// Core data model (spec: Architecture > Core data model).
// Times of day are minutes from midnight. Weights are kilograms.

@Model
final class Profile {
    var name: String = ""
    var goalRaw: String = TrainingGoal.buildMuscle.rawValue
    var trainingDaysPerWeek: Int = 3
    var equipmentRaw: String = Equipment.gym.rawValue
    var sessionMinutes: Int = 60
    var trainingTime: Int = 18 * 60
    var bodyWeightKg: Double = 75
    var tracksProtein: Bool = true
    var tracksCalories: Bool = false
    var mealsPerDay: Int = 3
    var proteinTargetG: Double = 130
    var calorieTarget: Double = 0
    var waterTargetMl: Double = 2600
    var workStart: Int = 9 * 60
    var workEnd: Int = 18 * 60
    var wakeTime: Int = 7 * 60
    var sleepTime: Int = 23 * 60
    var onboardingDone: Bool = false
    var createdAt: Date = Date.now

    init() {}

    var goal: TrainingGoal {
        get { TrainingGoal(rawValue: goalRaw) ?? .buildMuscle }
        set { goalRaw = newValue.rawValue }
    }
    var equipment: Equipment {
        get { Equipment(rawValue: equipmentRaw) ?? .gym }
        set { equipmentRaw = newValue.rawValue }
    }
}

@Model
final class Exercise {
    var key: String = ""
    var name: String = ""
    var muscles: [String] = []
    var cues: [String] = []
    var steps: [String] = []
    /// Current working weight. Nil for bodyweight work.
    var workingWeightKg: Double?
    var incrementKg: Double = 2.5

    init(key: String, name: String, muscles: [String], cues: [String], steps: [String], workingWeightKg: Double?, incrementKg: Double) {
        self.key = key
        self.name = name
        self.muscles = muscles
        self.cues = cues
        self.steps = steps
        self.workingWeightKg = workingWeightKg
        self.incrementKg = incrementKg
    }
}

@Model
final class Routine {
    var name: String = ""
    var focus: String = ""
    /// Calendar weekdays (1 = Sunday ... 7 = Saturday).
    var weekdays: [Int] = []
    var order: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \RoutineExercise.routine)
    var items: [RoutineExercise] = []

    init(name: String, focus: String, weekdays: [Int], order: Int) {
        self.name = name
        self.focus = focus
        self.weekdays = weekdays
        self.order = order
    }

    var orderedItems: [RoutineExercise] { items.sorted { $0.order < $1.order } }
}

@Model
final class RoutineExercise {
    var order: Int = 0
    var sets: Int = 3
    var repLow: Int = 8
    var repHigh: Int = 12
    var restSeconds: Int = 90
    var exercise: Exercise?
    var routine: Routine?

    init(order: Int, exercise: Exercise, sets: Int, repLow: Int, repHigh: Int, restSeconds: Int) {
        self.order = order
        self.exercise = exercise
        self.sets = sets
        self.repLow = repLow
        self.repHigh = repHigh
        self.restSeconds = restSeconds
    }

    var repText: String { repLow == repHigh ? "\(sets) × \(repLow)" : "\(sets) × \(repLow)–\(repHigh)" }
}

@Model
final class WorkoutSession {
    var routineName: String = ""
    var startedAt: Date = Date.now
    var endedAt: Date?
    /// True for a past session added by hand.
    var manual: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \SetLog.session)
    var sets: [SetLog] = []

    init(routineName: String, startedAt: Date = .now, manual: Bool = false) {
        self.routineName = routineName
        self.startedAt = startedAt
        self.manual = manual
    }
}

@Model
final class SetLog {
    var exerciseKey: String = ""
    var weightKg: Double = 0
    var reps: Int = 0
    var rpe: Double?
    var loggedAt: Date = Date.now
    var session: WorkoutSession?

    init(exerciseKey: String, weightKg: Double, reps: Int, rpe: Double? = nil, loggedAt: Date = .now) {
        self.exerciseKey = exerciseKey
        self.weightKg = weightKg
        self.reps = reps
        self.rpe = rpe
        self.loggedAt = loggedAt
    }
}

@Model
final class PlannedMeal {
    var name: String = ""
    var detail: String = ""
    var time: Int = 8 * 60
    var proteinG: Double = 0
    var kcal: Double = 0
    var order: Int = 0

    init(name: String, detail: String, time: Int, proteinG: Double, kcal: Double, order: Int) {
        self.name = name
        self.detail = detail
        self.time = time
        self.proteinG = proteinG
        self.kcal = kcal
        self.order = order
    }
}

@Model
final class MealLog {
    var day: Date = Date.now
    var mealName: String = ""
    var proteinG: Double = 0
    var kcal: Double = 0
    var asPlanned: Bool = true
    var loggedAt: Date = Date.now

    init(day: Date, mealName: String, proteinG: Double, kcal: Double, asPlanned: Bool) {
        self.day = day
        self.mealName = mealName
        self.proteinG = proteinG
        self.kcal = kcal
        self.asPlanned = asPlanned
    }
}

@Model
final class WaterLog {
    var day: Date = Date.now
    var ml: Double = 0
    var loggedAt: Date = Date.now
    init(day: Date, ml: Double) {
        self.day = day
        self.ml = ml
    }
}

/// Weekly time allocation for one kind of work (work is time, not tasks).
@Model
final class Allocation {
    var kind: String = ""
    var weeklyMinutes: Int = 0
    var blockMinutes: Int = 90
    var order: Int = 0
    init(kind: String, weeklyMinutes: Int, blockMinutes: Int, order: Int) {
        self.kind = kind
        self.weeklyMinutes = weeklyMinutes
        self.blockMinutes = blockMinutes
        self.order = order
    }
}

@Model
final class FocusSession {
    var kind: String = ""
    var start: Date = Date.now
    var end: Date?
    init(kind: String, start: Date = .now) {
        self.kind = kind
        self.start = start
    }
    var minutes: Int {
        Int(((end ?? .now).timeIntervalSince(start) / 60).rounded(.down))
    }
}

/// One postpone of one area on one day.
@Model
final class Postponement {
    var day: Date = Date.now
    var areaRaw: String = Area.train.rawValue
    var minutes: Int = 0
    var createdAt: Date = Date.now
    init(day: Date, area: Area, minutes: Int) {
        self.day = day
        self.areaRaw = area.rawValue
        self.minutes = minutes
    }
    var area: Area { Area(rawValue: areaRaw) ?? .train }
}

/// A day closed in the evening review. Closed days build the streak.
@Model
final class DayClose {
    var day: Date = Date.now
    var closedAt: Date = Date.now
    var trainDone: Bool = false
    var eatDone: Bool = false
    var workDone: Bool = false
    var restDay: Bool = false
    var note: String = ""
    init(day: Date, trainDone: Bool, eatDone: Bool, workDone: Bool, restDay: Bool) {
        self.day = day
        self.trainDone = trainDone
        self.eatDone = eatDone
        self.workDone = workDone
        self.restDay = restDay
    }
}

@Model
final class Goal {
    var title: String = ""
    var detail: String = ""
    var targetDate: Date = Date.now
    var order: Int = 0
    init(title: String, detail: String, targetDate: Date, order: Int) {
        self.title = title
        self.detail = detail
        self.targetDate = targetDate
        self.order = order
    }
}

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Profile.self, Exercise.self, Routine.self, RoutineExercise.self,
        WorkoutSession.self, SetLog.self, PlannedMeal.self, MealLog.self, WaterLog.self,
        Allocation.self, FocusSession.self, Postponement.self, DayClose.self, Goal.self,
    ]
}
