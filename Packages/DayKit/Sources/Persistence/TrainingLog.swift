import Domain
import Foundation
import SwiftData

/// The training rules applied to what is stored: which routine comes when, how today's session differs,
/// and what a finished workout changes.
public struct TrainingLog {
    private let routines: [Routine]
    private let finished: [WorkoutSession]
    private let queue: RoutineQueue

    public init(routines: [Routine], sessions: [WorkoutSession], now: Date = .now) {
        self.routines = routines.sorted { $0.order < $1.order }
        finished = sessions.filter { !$0.manual && $0.endedAt != nil }
        queue = RoutineQueue(self.routines.map { .init(name: $0.name, weekdays: $0.weekdays) },
                             completed: finished.map { .init(name: $0.routineName, date: $0.startedAt) }, now: now)
    }

    public func routine(on date: Date) -> Routine? { queue.index(on: date).map { routines[$0] } }

    public func nextDate(of routine: Routine) -> Date? {
        routines.firstIndex { $0 === routine }.flatMap(queue.nextDate(of:))
    }

    public func isTrainingDay(_ date: Date) -> Bool { queue.isTrainingDay(date) }

    public func rules(on date: Date, profile: Profile?, sleepMinutes: Int = 0) -> SessionRules {
        .make(on: date, completed: finished.map(\.startedAt), level: profile?.experience == nil ? nil : profile?.trainingLevel,
              lighterWeekStart: profile?.lighterWeekStart, sleepMinutes: sleepMinutes)
    }
}

extension SessionRules {
    public func sets(for item: RoutineExercise) -> Int { sets(item.sets, isMain: item.isMain) }

    /// The working weight as it counts today.
    public func weight(for exercise: Exercise) -> Double? {
        exercise.workingWeightKg.map { weight($0, step: exercise.incrementKg) }
    }
}

/// What a finished workout changed, in the order to show it.
public enum WorkoutChange: Equatable, Sendable {
    case found(name: String, weightKg: Double)
    case up(name: String, weightKg: Double)
    case stalled(name: String, weightKg: Double)
    /// Muscles that get more sets from now on.
    case moreSets([Muscle])
}

public enum WorkoutFinisher {
    /// Ends the session, moves the working weights and lets the weekly sets grow.
    /// `found` holds the exercises whose working weight was found in this session.
    public static func finish(
        _ session: WorkoutSession, routine: Routine, rules: SessionRules, found: Set<String> = [], in context: ModelContext, now: Date = .now
    ) throws -> [WorkoutChange] {
        session.endedAt = now
        let profile = try context.fetch(FetchDescriptor<Profile>()).first
        if rules.weightFactor < 1 {
            // The break lowered every lift, not only today's.
            for exercise in try context.fetch(FetchDescriptor<Exercise>()) where !found.contains(exercise.key) {
                exercise.workingWeightKg = rules.weight(for: exercise)
            }
        }

        var changes: [WorkoutChange] = []
        for item in routine.orderedItems {
            guard let exercise = item.exercise else { continue }
            let logs = session.sets.filter { $0.exerciseKey == exercise.key }.sorted { $0.loggedAt < $1.loggedAt }
            guard !logs.isEmpty, let current = exercise.workingWeightKg else { continue }
            if found.contains(exercise.key) {
                changes.append(.found(name: exercise.name, weightKg: current))
            } else if let change = try move(exercise, item: item, logs: logs, rules: rules, level: profile?.trainingLevel, context: context, now: now) {
                changes.append(change)
            }
        }
        if let profile, rules.allowsIncrease, rules.weightFactor == 1 {
            let muscles = try growSets(profile, in: context, now: now)
            if !muscles.isEmpty { changes.append(.moreSets(muscles)) }
        }
        try context.save()
        return changes
    }

    private static func move(
        _ exercise: Exercise, item: RoutineExercise, logs: [SetLog], rules: SessionRules, level: Experience?, context: ModelContext, now: Date
    ) throws -> WorkoutChange? {
        let done = logs.map(\.logged)
        if let top = Progression.topWeight(done), top > (exercise.workingWeightKg ?? 0) { exercise.workingWeightKg = top }
        guard rules.allowsIncrease else { return nil }
        if let next = Progression.nextWorkingWeight(
            current: exercise.workingWeightKg, increment: exercise.incrementKg, plannedSets: rules.sets(for: item), repHigh: item.repHigh, logged: done,
            quickReps: Progression.quickReps(level: level, isMain: item.isMain, repLow: item.repLow, repHigh: item.repHigh), repsLeft: logs.repsLeft
        ) {
            exercise.workingWeightKg = next
            return .up(name: exercise.name, weightKg: next)
        }
        guard let current = exercise.workingWeightKg, try isStalled(exercise, context) else { return nil }
        exercise.stalls.append(now)
        let lighter = Progression.lowered(current, to: StallRules.factor, step: exercise.incrementKg)
        exercise.workingWeightKg = lighter
        return .stalled(name: exercise.name, weightKg: lighter)
    }

    private static func isStalled(_ exercise: Exercise, _ context: ModelContext) throws -> Bool {
        let key = exercise.key, since = exercise.stalls.max() ?? .distantPast
        let logs = try context.fetch(FetchDescriptor<SetLog>(predicate: #Predicate { $0.exerciseKey == key && $0.loggedAt > since }))
        let sessions = Dictionary(grouping: logs.filter { $0.session != nil }) { $0.session!.startedAt }
        return StallRules.isStalled(sessions.sorted { $0.key < $1.key }.compactMap { _, sets in
            // Sessions without an answer say nothing about effort.
            sets.repsLeft.map { StallRules.Session(sets: sets.map(\.logged), repsLeft: $0) }
        })
    }

    /// Every two weeks, while the heavy lifts improve. Returns the muscles that got more.
    private static func growSets(_ profile: Profile, in context: ModelContext, now: Date) throws -> [Muscle] {
        guard profile.experience != nil else { return [] }
        guard let last = profile.setsGrownAt else {
            profile.setsGrownAt = now
            return []
        }
        guard now.timeIntervalSince(last) >= Double(SetGrowth.everyDays) * 86_400 else { return [] }
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.order)]))
        let recent = now.addingTimeInterval(-Double(SetGrowth.everyDays) * 86_400)
        let sets = Dictionary(grouping: try context.fetch(FetchDescriptor<SetLog>()), by: \.exerciseKey)
        let lifts = Set(routines.flatMap(\.items).filter(\.isMain).compactMap { $0.exercise?.key }).map { key in
            let logs = sets[key] ?? []
            return (recent: logs.filter { $0.loggedAt > recent }.map(\.logged), earlier: logs.filter { $0.loggedAt <= recent }.map(\.logged))
        }
        guard SetGrowth.liftsImprove(lifts) else { return [] }

        let items = routines.flatMap { r in r.orderedItems.map { (routine: r.name, item: $0) } }
        let slots = items.map {
            SetGrowth.Slot(routine: $0.routine, exerciseKey: $0.item.exercise?.key ?? "", isMain: $0.item.isMain, sets: $0.item.sets)
        }
        let times = Dictionary(routines.map { ($0.name, $0.weekdays.count) }, uniquingKeysWith: +)
        let grown = SetGrowth.grow(slots, timesPerWeek: times, scheme: profile.scheme, sessionMinutes: profile.sessionMinutes)
        guard grown != slots else { return [] }
        var muscles: Set<Muscle> = []
        for (index, slot) in grown.enumerated() where slot.sets != slots[index].sets {
            items[index].item.sets = slot.sets
            muscles.formUnion(ExerciseLibrary.byKey(slot.exerciseKey)?.targets ?? [])
        }
        profile.setsGrownAt = now
        profile.setGrowthRounds += 1
        return Muscle.allCases.filter(muscles.contains)
    }
}

extension SetLog {
    var logged: Progression.LoggedSet { .init(weightKg: weightKg, reps: reps) }
}

extension Collection where Element == SetLog {
    /// The answer after the last planned set.
    var repsLeft: RepsLeft? { sorted { $0.loggedAt < $1.loggedAt }.last { $0.rpe != nil }?.rpe.map(RepsLeft.init(rpe:)) }
}

/// An exercise the user put in place of a planned one.
public struct Swap: Equatable {
    var routine: String
    var planned: String
    var chosen: String

    static func all(_ profile: Profile) -> [Swap] {
        profile.swapsRaw.compactMap { raw in
            let parts = raw.split(separator: "|").map(String.init)
            return parts.count == 3 ? Swap(routine: parts[0], planned: parts[1], chosen: parts[2]) : nil
        }
    }

    /// Exercises of the same movement that fit the user's equipment, level and joints.
    public static func options(for item: RoutineExercise, profile: Profile) -> [ExerciseTemplate] {
        guard let key = item.exercise?.key else { return [] }
        return ExerciseLibrary.alternatives(to: key, in: Set(item.routine?.items.compactMap { $0.exercise?.key } ?? []),
                                            equipment: profile.equipmentSet, level: profile.trainingLevel, avoiding: profile.carefulJoints)
    }

    /// Puts another exercise in the routine and remembers it for when the plan is built again.
    public static func apply(_ template: ExerciseTemplate, to item: RoutineExercise, profile: Profile, in context: ModelContext) throws {
        guard let current = item.exercise?.key, let routine = item.routine?.name else { return }
        let key = template.key
        let exercise = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first ?? {
            let e = Exercise(template, workingWeightKg: nil)
            context.insert(e)
            return e
        }()
        item.exercise = exercise
        var swaps = all(profile)
        let planned = swaps.first { $0.routine == routine && $0.chosen == current }?.planned ?? current
        swaps.removeAll { $0.routine == routine && $0.planned == planned }
        if planned != key { swaps.append(Swap(routine: routine, planned: planned, chosen: key)) }
        profile.swapsRaw = swaps.map { "\($0.routine)|\($0.planned)|\($0.chosen)" }
        try context.save()
    }
}

extension Exercise {
    convenience init(_ t: ExerciseTemplate, workingWeightKg: Double?) {
        self.init(key: t.key, name: t.name, muscles: t.muscles, cues: t.cues, steps: t.steps, workingWeightKg: workingWeightKg, incrementKg: t.increment)
    }
}

/// An offer the training rules make. The user accepts or declines it.
public enum TrainingOffer: Equatable {
    case lighterWeek
    case swap(RoutineExercise, ExerciseTemplate)

    /// The one offer to show now, if any.
    public static func current(routines: [Routine], profile: Profile, now: Date = .now) -> TrainingOffer? {
        let items = routines.sorted { $0.order < $1.order }.flatMap(\.orderedItems)
        var mains: [String: [Date]] = [:]
        for item in items where item.isMain { if let e = item.exercise { mains[e.key] = e.stalls } }
        if StallRules.offersLighterWeek(mainLiftStalls: Array(mains.values), answered: profile.lighterWeekAnsweredAt, now: now) { return .lighterWeek }
        for item in items {
            guard let e = item.exercise, StallRules.offersSwap(stalls: e.stalls, answered: e.swapAnsweredAt, now: now),
                  let option = Swap.options(for: item, profile: profile).first else { continue }
            return .swap(item, option)
        }
        return nil
    }

    public func answer(_ accepted: Bool, profile: Profile, in context: ModelContext, now: Date = .now) throws {
        switch self {
        case .lighterWeek:
            profile.lighterWeekAnsweredAt = now
            if accepted { profile.lighterWeekStart = now }
        case let .swap(item, template):
            item.exercise?.swapAnsweredAt = now
            if accepted { try Swap.apply(template, to: item, profile: profile, in: context) }
        }
        try context.save()
    }
}
