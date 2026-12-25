import Domain
import Foundation
import SwiftData

// Version 5 of the stored models, frozen as the adapting training plan shipped.
// Do not edit: SwiftData matches stores on the phone against this shape.
// The live models are in Models.swift (SchemaV6).

extension SchemaV5 {
    @Model
    final class Profile {
        public var name: String = ""
        public var goalRaw: String = TrainingGoal.buildMuscle.rawValue
        public var trainingDaysPerWeek: Int = 3
        public var equipmentRaw: String = Equipment.gym.rawValue
        public var sessionMinutes: Int = 60
        public var trainingTime: Int = 18 * 60
        public var bodyWeightKg: Double = 75
        public var tracksProtein: Bool = true
        public var tracksCalories: Bool = false
        public var mealsPerDay: Int = 3
        public var proteinTargetG: Double = 130
        public var calorieTarget: Double = 0
        public var waterTargetMl: Double = 2600
        public var workStart: Int = 9 * 60
        public var workEnd: Int = 18 * 60
        public var wakeTime: Int = 7 * 60
        public var sleepTime: Int = 23 * 60
        public var onboardingDone: Bool = false
        public var createdAt: Date = Date.now
        // Added in SchemaV2: several answers per question.
        public var goalsRaw: [String] = []
        public var equipmentRaws: [String] = []
        /// Training start minutes in order of preference. `trainingTime` is the first choice.
        public var trainingTimes: [Int] = []
        // Added in SchemaV5: the body numbers and choices behind calories, protein and the schedule.
        /// Empty until the new questions are answered.
        public var sexRaw: String = ""
        public var birthYear: Int = 0
        public var heightCm: Double = 0
        public var movementRaw: String = ""
        /// Thirty-day average from Apple Health; 0 when unknown.
        public var averageSteps: Int = 0
        public var paceRaw: String = Pace.steady.rawValue
        public var experienceRaw: String = ""
        public var hasHealthLimit: Bool = false
        public var eatingRaw: String = EatingPattern.everything.rawValue
        /// Calendar weekdays; empty means Monday to Friday.
        public var workDaysRaw: [Int] = []
        public var fatTargetG: Double = 0
        public var carbsTargetG: Double = 0
        /// 0 means the same as on rest days (`waterTargetMl`).
        public var waterTrainingDayMl: Double = 0
        public var stepGoal: Int = 0
        public var carefulJointsRaw: [String] = []
        public var planVersion: Int = 1
        public var lighterWeekStart: Date?
        public var lighterWeekAnsweredAt: Date?
        public var setsGrownAt: Date?
        public var setGrowthRounds: Int = 0
        public var swapsRaw: [String] = []

        public init() {}

        /// False for plans written before the body numbers were asked.
        public var hasBodyNumbers: Bool { !sexRaw.isEmpty }
        public var eating: EatingPattern { EatingPattern(rawValue: eatingRaw) ?? .everything }
        public var workDays: Set<Int> { workDaysRaw.isEmpty ? [2, 3, 4, 5, 6] : Set(workDaysRaw) }

        public func waterTarget(trainingDay: Bool) -> Double {
            trainingDay && waterTrainingDayMl > 0 ? waterTrainingDayMl : waterTargetMl
        }

        /// All goals; falls back to the lead goal for profiles saved before V2.
        public var goals: Set<TrainingGoal> {
            get {
                let stored = Set(goalsRaw.compactMap(TrainingGoal.init(rawValue:)))
                return stored.isEmpty ? [goal] : stored
            }
            set {
                goalsRaw = TrainingGoal.allCases.filter(newValue.contains).map(\.rawValue)
                goal = TrainingGoal.allCases.first { newValue.contains($0) } ?? .buildMuscle
            }
        }

        /// All equipment; falls back to the single choice for profiles saved before V2.
        public var equipmentSet: Set<Equipment> {
            get {
                let stored = Set(equipmentRaws.compactMap(Equipment.init(rawValue:)))
                return stored.isEmpty ? [equipment] : stored
            }
            set {
                equipmentRaws = Equipment.allCases.filter(newValue.contains).map(\.rawValue)
                equipment = Equipment.allCases.first { newValue.contains($0) } ?? .gym
            }
        }

        /// The first choice (editable in Settings) followed by the other chosen times.
        public var trainingCandidates: [Int] {
            [trainingTime] + trainingTimes.filter { $0 != trainingTime }
        }

        public var goal: TrainingGoal {
            get { TrainingGoal(rawValue: goalRaw) ?? .buildMuscle }
            set { goalRaw = newValue.rawValue }
        }
        public var equipment: Equipment {
            get { Equipment(rawValue: equipmentRaw) ?? .gym }
            set { equipmentRaw = newValue.rawValue }
        }
    }

    @Model
    final class Exercise {
        public var key: String = ""
        public var name: String = ""
        public var muscles: [String] = []
        public var cues: [String] = []
        public var steps: [String] = []
        /// Current working weight. Nil for bodyweight work.
        public var workingWeightKg: Double?
        public var incrementKg: Double = 2.5
        public var stalls: [Date] = []
        public var swapAnsweredAt: Date?

        public init(key: String, name: String, muscles: [String], cues: [String], steps: [String], workingWeightKg: Double?, incrementKg: Double) {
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
        public var name: String = ""
        public var focus: String = ""
        /// Calendar weekdays (1 = Sunday ... 7 = Saturday).
        public var weekdays: [Int] = []
        public var order: Int = 0
        @Relationship(deleteRule: .cascade, inverse: \RoutineExercise.routine)
        public var items: [RoutineExercise] = []

        public init(name: String, focus: String, weekdays: [Int], order: Int) {
            self.name = name
            self.focus = focus
            self.weekdays = weekdays
            self.order = order
        }

        public var orderedItems: [RoutineExercise] { items.sorted { $0.order < $1.order } }
    }

    @Model
    final class RoutineExercise {
        public var order: Int = 0
        public var sets: Int = 3
        public var repLow: Int = 8
        public var repHigh: Int = 12
        public var restSeconds: Int = 90
        public var isMain: Bool = false
        public var exercise: Exercise?
        public var routine: Routine?

        public init(order: Int, exercise: Exercise, sets: Int, repLow: Int, repHigh: Int, restSeconds: Int) {
            self.order = order
            self.exercise = exercise
            self.sets = sets
            self.repLow = repLow
            self.repHigh = repHigh
            self.restSeconds = restSeconds
        }

        public var repText: String { repLow == repHigh ? "\(sets) × \(repLow)" : "\(sets) × \(repLow)–\(repHigh)" }
    }

    @Model
    final class WorkoutSession {
        public var routineName: String = ""
        public var startedAt: Date = Date.now
        public var endedAt: Date?
        /// True for a past session added by hand.
        public var manual: Bool = false
        @Relationship(deleteRule: .cascade, inverse: \SetLog.session)
        public var sets: [SetLog] = []

        public init(routineName: String, startedAt: Date = .now, manual: Bool = false) {
            self.routineName = routineName
            self.startedAt = startedAt
            self.manual = manual
        }
    }

    @Model
    final class SetLog {
        public var exerciseKey: String = ""
        public var weightKg: Double = 0
        public var reps: Int = 0
        public var rpe: Double?
        public var loggedAt: Date = Date.now
        public var session: WorkoutSession?

        public init(exerciseKey: String, weightKg: Double, reps: Int, rpe: Double? = nil, loggedAt: Date = .now) {
            self.exerciseKey = exerciseKey
            self.weightKg = weightKg
            self.reps = reps
            self.rpe = rpe
            self.loggedAt = loggedAt
        }
    }

    @Model
    final class PlannedMeal {
        public var name: String = ""
        public var detail: String = ""
        public var time: Int = 8 * 60
        public var proteinG: Double = 0
        public var kcal: Double = 0
        public var order: Int = 0

        public init(name: String, detail: String, time: Int, proteinG: Double, kcal: Double, order: Int) {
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
        public var day: Date = Date.now
        public var mealName: String = ""
        public var proteinG: Double = 0
        public var kcal: Double = 0
        public var asPlanned: Bool = true
        public var loggedAt: Date = Date.now

        public init(day: Date, mealName: String, proteinG: Double, kcal: Double, asPlanned: Bool) {
            self.day = day
            self.mealName = mealName
            self.proteinG = proteinG
            self.kcal = kcal
            self.asPlanned = asPlanned
        }
    }

    @Model
    final class WaterLog {
        public var day: Date = Date.now
        public var ml: Double = 0
        public var loggedAt: Date = Date.now
        public init(day: Date, ml: Double) {
            self.day = day
            self.ml = ml
        }
    }

    /// Weekly time allocation for one kind of work (work is time, not tasks).
    @Model
    final class Allocation {
        public var kind: String = ""
        public var weeklyMinutes: Int = 0
        public var blockMinutes: Int = 90
        public var order: Int = 0
        public init(kind: String, weeklyMinutes: Int, blockMinutes: Int, order: Int) {
            self.kind = kind
            self.weeklyMinutes = weeklyMinutes
            self.blockMinutes = blockMinutes
            self.order = order
        }

        /// The week's time spread over the work days. Deep work stops at four hours a day.
        public func dailyMinutes(workDays: Int) -> Int {
            let share = weeklyMinutes / max(workDays, 1)
            return kind.lowercased().contains("deep") ? min(share, 4 * 60) : share
        }
    }

    @Model
    final class FocusSession {
        public var kind: String = ""
        public var start: Date = Date.now
        public var end: Date?
        public init(kind: String, start: Date = .now) {
            self.kind = kind
            self.start = start
        }
        public var minutes: Int {
            Int(((end ?? .now).timeIntervalSince(start) / 60).rounded(.down))
        }
    }

    /// One postpone of one area on one day.
    @Model
    final class Postponement {
        public var day: Date = Date.now
        public var areaRaw: String = Area.train.rawValue
        public var minutes: Int = 0
        public var createdAt: Date = Date.now
        public init(day: Date, area: Area, minutes: Int) {
            self.day = day
            self.areaRaw = area.rawValue
            self.minutes = minutes
        }
        public var area: Area { Area(rawValue: areaRaw) ?? .train }
    }

    /// A day closed in the evening review. Closed days build the streak.
    @Model
    final class DayClose {
        public var day: Date = Date.now
        public var closedAt: Date = Date.now
        public var trainDone: Bool = false
        public var eatDone: Bool = false
        public var workDone: Bool = false
        public var restDay: Bool = false
        public var note: String = ""
        public init(day: Date, trainDone: Bool, eatDone: Bool, workDone: Bool, restDay: Bool) {
            self.day = day
            self.trainDone = trainDone
            self.eatDone = eatDone
            self.workDone = workDone
            self.restDay = restDay
        }
    }

    @Model
    final class Goal {
        public var title: String = ""
        public var detail: String = ""
        public var targetDate: Date = Date.now
        public var order: Int = 0
        public init(title: String, detail: String, targetDate: Date, order: Int) {
            self.title = title
            self.detail = detail
            self.targetDate = targetDate
            self.order = order
        }
    }
}
