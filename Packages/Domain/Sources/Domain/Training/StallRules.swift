import Foundation

/// When a lift stops moving, and what the app offers then.
public enum StallRules {
    /// One finished session of one exercise that ended with the reps-left answer.
    public struct Session: Equatable, Sendable {
        public let topWeightKg: Double
        public let reps: Int
        public let repsLeft: RepsLeft

        public init(sets: [Progression.LoggedSet], repsLeft: RepsLeft) {
            topWeightKg = Progression.topWeight(sets) ?? 0
            reps = sets.reduce(0) { $0 + $1.reps }
            self.repsLeft = repsLeft
        }
    }

    static let sessionsToStall = 3
    /// What the working weight becomes after a stall.
    public static let factor = 0.9
    static let swapWindowDays = 56
    static let lighterWeekWindowDays = 7

    /// True when the last three sessions had the same weight, no more reps, and nothing left at the end.
    /// Sessions are oldest first.
    public static func isStalled(_ sessions: [Session]) -> Bool {
        let last = sessions.suffix(sessionsToStall)
        guard last.count == sessionsToStall, let first = last.first, first.topWeightKg > 0 else { return false }
        return last.allSatisfy { $0.repsLeft == .none && $0.topWeightKg == first.topWeightKg && $0.reps <= first.reps }
    }

    /// A second stall within eight weeks, and later than the last answer to the same offer.
    public static func offersSwap(stalls: [Date], answered: Date?, now: Date) -> Bool {
        let recent = stalls.filter { now.timeIntervalSince($0) <= Double(swapWindowDays) * 86_400 }
        return recent.count >= 2 && isNew(recent, answered)
    }

    /// Stalls on two or more heavy lifts within a week. Takes the stall dates of each heavy lift.
    public static func offersLighterWeek(mainLiftStalls: [[Date]], answered: Date?, now: Date) -> Bool {
        let recent = mainLiftStalls.compactMap { dates in
            dates.filter { now.timeIntervalSince($0) <= Double(lighterWeekWindowDays) * 86_400 }.max()
        }
        return recent.count >= 2 && isNew(recent, answered)
    }

    private static func isNew(_ stalls: [Date], _ answered: Date?) -> Bool {
        guard let answered, let last = stalls.max() else { return true }
        return last > answered
    }
}
