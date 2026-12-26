import Foundation

/// Weekly sets grow step by step while the heavy lifts improve.
public enum SetGrowth {
    /// One exercise of one routine.
    public struct Slot: Equatable, Sendable {
        public let routine: String
        public let exerciseKey: String
        public let isMain: Bool
        public var sets: Int

        public init(routine: String, exerciseKey: String, isMain: Bool, sets: Int) {
            self.routine = routine
            self.exerciseKey = exerciseKey
            self.isMain = isMain
            self.sets = sets
        }
    }

    public static let everyDays = 14

    /// True when at least half of the heavy lifts beat their earlier best. Each pair is one lift:
    /// the sets of the last two weeks and the sets before.
    public static func liftsImprove(_ lifts: [(recent: [Progression.LoggedSet], earlier: [Progression.LoggedSet])]) -> Bool {
        func best(_ sets: [Progression.LoggedSet]) -> Double {
            sets.map { Progression.estimatedMax(weightKg: $0.weightKg, reps: $0.reps) }.max() ?? 0
        }
        let known = lifts.filter { !$0.recent.isEmpty && !$0.earlier.isEmpty }
        let improved = known.filter { best($0.recent) > best($0.earlier) }.count
        return !known.isEmpty && improved * 2 >= known.count
    }

    /// One round: about one more weekly set per muscle, below the ceiling and inside the session.
    /// `timesPerWeek` is how often each routine comes.
    public static func grow(_ slots: [Slot], timesPerWeek: [String: Int], scheme: TrainingScheme, sessionMinutes: Int) -> [Slot] {
        guard scheme.weeklySetsCeiling > scheme.weeklySets else { return slots }
        let start = weekly(slots, timesPerWeek)
        var result = slots
        for muscle in [.back] + Muscle.allCases.filter({ $0 != .back }) where weekly(result, timesPerWeek)[muscle, default: 0] < start[muscle, default: 0] + 1 {
            let candidates = result.indices
                .filter { !result[$0].isMain && result[$0].sets < WeekFiller.maxAccessorySets }
                .filter { ExerciseLibrary.byKey(result[$0].exerciseKey)?.targets.contains(muscle) == true }
                .sorted { (timesPerWeek[result[$0].routine, default: 1], result[$0].sets) < (timesPerWeek[result[$1].routine, default: 1], result[$1].sets) }
            for index in candidates {
                var next = result
                next[index].sets += 1
                let sets = weekly(next, timesPerWeek)
                let targets = ExerciseLibrary.byKey(next[index].exerciseKey)?.targets ?? []
                guard targets.allSatisfy({ sets[$0, default: 0] <= scheme.weeklyCeiling($0) }),
                      sets[.back, default: 0] >= sets[.chest, default: 0],
                      seconds(next.filter { $0.routine == next[index].routine }, scheme) <= sessionMinutes * 60 else { continue }
                result = next
                break
            }
        }
        return result
    }

    static func weekly(_ slots: [Slot], _ timesPerWeek: [String: Int]) -> [Muscle: Double] {
        var sets: [Muscle: Double] = [:]
        for slot in slots {
            guard let exercise = ExerciseLibrary.byKey(slot.exerciseKey) else { continue }
            let count = Double(slot.sets * timesPerWeek[slot.routine, default: 1])
            for muscle in exercise.targets { sets[muscle, default: 0] += count }
            for muscle in exercise.assists { sets[muscle, default: 0] += count / 2 }
        }
        return sets
    }

    private static func seconds(_ slots: [Slot], _ scheme: TrainingScheme) -> Int {
        slots.reduce(WeekFiller.warmUpSeconds) { total, slot in
            total + slot.sets * (WeekFiller.setSeconds + (slot.isMain ? scheme.main : scheme.accessory).restSeconds)
        }
    }
}
