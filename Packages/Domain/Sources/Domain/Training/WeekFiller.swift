import Foundation

/// Fills the sessions of a week with exercises and sets: the heavy lifts first, then whatever
/// brings every muscle to its weekly sets, inside the minutes of a session.
struct WeekFiller {
    struct Entry {
        let exercise: ExerciseTemplate
        let isMain: Bool
        var sets: Int
    }

    let scheme: TrainingScheme
    let equipment: Set<Equipment>
    let level: Experience
    let joints: Set<Joint>
    let sessionMinutes: Int

    static let warmUpSeconds = 8 * 60
    static let setSeconds = 40
    static let maxAccessorySets = 4

    /// One list per distinct day, and the weekly sets per muscle they add up to.
    func fill(_ schedule: [SplitPlanner.Day]) -> (days: [String: [Entry]], weeklySets: [Muscle: Double]) {
        var unique: [SplitPlanner.Day] = []
        for day in schedule where !unique.contains(day) { unique.append(day) }
        let times = Dictionary(grouping: schedule, by: \.name).mapValues(\.count)
        var plan = Dictionary(uniqueKeysWithValues: unique.map { ($0.name, [Entry]()) })

        func add(_ pattern: Pattern, to day: SplitPlanner.Day, main: Bool, sets: Int) -> Bool {
            let used = Set(plan[day.name, default: []].map(\.exercise.key))
            guard let exercise = choose(pattern, day: day, unique: unique, plan: plan, used: used) else { return false }
            // A session that is almost full takes a shorter version of the exercise.
            for count in stride(from: sets, through: 2, by: -1) {
                let entry = Entry(exercise: exercise, isMain: main, sets: count)
                if seconds(plan[day.name, default: []] + [entry]) <= sessionMinutes * 60 {
                    plan[day.name, default: []].append(entry)
                    return true
                }
            }
            return false
        }

        // In a short session the heavy lifts share the time, so none pushes the other out.
        for day in unique {
            let room = (sessionMinutes * 60 - Self.warmUpSeconds) / (Self.setSeconds + scheme.main.restSeconds) / max(day.mains.count, 1)
            for pattern in day.mains { _ = add(pattern, to: day, main: true, sets: min(scheme.main.sets, max(room, 2))) }
        }
        for day in unique {
            for pattern in day.basics { _ = add(pattern, to: day, main: false, sets: scheme.accessory.sets) }
        }

        // The muscle furthest from its target chooses the next exercise.
        var open = unique.flatMap { day in day.extras.map { (day, $0) } }
        while !open.isEmpty {
            let done = weekly(plan, times)
            func need(_ pattern: Pattern) -> Double {
                guard let exercise = ExerciseLibrary.options(pattern, equipment: equipment, level: level, avoiding: joints).first else { return 0 }
                return exercise.targets.map { share(missing: $0, done) }.max() ?? 0
            }
            guard let best = open.indices.max(by: { need(open[$0].1) < need(open[$1].1) }), need(open[best].1) > 0 else { break }
            let (day, pattern) = open.remove(at: best)
            _ = add(pattern, to: day, main: false, sets: scheme.accessory.sets)
        }

        // Then single sets, on the exercises that hit what is still short.
        var grew = true
        while grew {
            grew = false
            let done = weekly(plan, times)
            for muscle in Muscle.allCases.sorted(by: { share(missing: $0, done) > share(missing: $1, done) }) where share(missing: muscle, done) > 0 {
                if addSet(for: muscle, to: &plan) {
                    grew = true
                    break
                }
            }
        }
        trimPushing(&plan, times)
        return (plan, weekly(plan, times))
    }

    // MARK: Pieces

    /// The first option not used that day. When another day already has it as a light exercise, the next
    /// one gives variety; heavy lifts repeat, because progress needs repetition.
    private func choose(
        _ pattern: Pattern, day: SplitPlanner.Day, unique: [SplitPlanner.Day], plan: [String: [Entry]], used: Set<String>
    ) -> ExerciseTemplate? {
        let options = ExerciseLibrary.options(pattern, equipment: equipment, level: level, avoiding: joints).filter { !used.contains($0.key) }
        if day.mains.contains(pattern) { return options.first }
        let elsewhere = Set(plan.values.flatMap { $0 }.map(\.exercise.key))
        return options.first { !elsewhere.contains($0.key) && $0.isWeighted == options[0].isWeighted } ?? options.first
    }

    func seconds(_ entries: [Entry]) -> Int {
        entries.reduce(Self.warmUpSeconds) { total, entry in
            total + entry.sets * (Self.setSeconds + (entry.isMain ? scheme.main : scheme.accessory).restSeconds)
        }
    }

    private func weekly(_ plan: [String: [Entry]], _ times: [String: Int]) -> [Muscle: Double] {
        var sets: [Muscle: Double] = [:]
        for (name, entries) in plan {
            for entry in entries {
                let count = Double(entry.sets * times[name, default: 1])
                for muscle in entry.exercise.targets { sets[muscle, default: 0] += count }
                for muscle in entry.exercise.assists { sets[muscle, default: 0] += count / 2 }
            }
        }
        return sets
    }

    /// How far a muscle is under its target, from 0 to 1. Less than one set short is close enough.
    private func share(missing muscle: Muscle, _ done: [Muscle: Double]) -> Double {
        let sets = done[muscle, default: 0]
        // Pulling keeps up with pushing, for the shoulders' sake.
        if muscle == .back, sets < done[.chest, default: 0] { return 1 }
        let target = scheme.weeklyTarget(muscle)
        return target - sets >= 1 ? (target - sets) / target : 0
    }

    /// When no more pulling fits, chest accessories give way until pulling keeps up.
    private func trimPushing(_ plan: inout [String: [Entry]], _ times: [String: Int]) {
        while true {
            let done = weekly(plan, times)
            guard done[.back, default: 0] < done[.chest, default: 0] else { return }
            let accessories = plan.keys.sorted().flatMap { name in plan[name, default: []].indices.map { (name, $0) } }
                .filter { !plan[$0.0]![$0.1].isMain && plan[$0.0]![$0.1].exercise.targets.contains(.chest) }
            guard let (name, i) = accessories.max(by: { plan[$0.0]![$0.1].sets < plan[$1.0]![$1.1].sets }) else { return }
            if plan[name]![i].sets > 2 { plan[name]![i].sets -= 1 } else { plan[name]!.remove(at: i) }
        }
    }

    private func addSet(for muscle: Muscle, to plan: inout [String: [Entry]]) -> Bool {
        let candidates = plan.keys.sorted().flatMap { name in plan[name, default: []].indices.map { (name, $0) } }
            .filter { name, i in
                guard let entry = plan[name]?[i], !entry.isMain else { return false }
                return entry.exercise.targets.contains(muscle) && entry.sets < Self.maxAccessorySets
            }
            .sorted { plan[$0.0]![$0.1].sets < plan[$1.0]![$1.1].sets }
        for (name, i) in candidates {
            var entries = plan[name, default: []]
            entries[i].sets += 1
            if seconds(entries) <= sessionMinutes * 60 {
                plan[name] = entries
                return true
            }
        }
        return false
    }
}
