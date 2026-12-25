import Foundation

/// Answers from the onboarding questions. Codable, so a half-finished interview survives a restart.
public struct InterviewAnswers: Codable, Equatable, Sendable {
    public enum TrainingTime: String, Codable, CaseIterable, Identifiable, Sendable {
        case morning, midday, evening
        public var id: String { rawValue }
    }

    public struct FocusKind: Codable, Equatable, Identifiable, Sendable {
        public var id = UUID()
        public var name: String
        public var weeklyHours: Int

        public init(name: String, weeklyHours: Int) {
            self.name = name
            self.weeklyHours = weeklyHours
        }
    }

    /// A weight and the most reps the user can do with it.
    public struct KnownLift: Codable, Equatable, Sendable {
        public var weightKg: Double
        public var reps: Int

        public init(weightKg: Double, reps: Int) {
            self.weightKg = weightKg
            self.reps = reps
        }
    }

    // You. Nil until answered.
    public var sex: Sex?
    public var birthYear: Int?
    public var heightCm: Double?
    public var weightKg: Double?
    public var movement: Movement?
    /// Thirty-day average from Apple Health, when there is one.
    public var averageSteps: Int?

    // Goal.
    public var goal: TrainingGoal?
    public var pace = Pace.steady

    // Train.
    /// A heart condition, chest pain on exertion, pregnancy or a doctor's limit. Nil until answered.
    public var hasHealthLimit: Bool?
    public var experience: Experience?
    /// Calendar weekdays (1 Sunday ... 7 Saturday).
    public var trainingDays: Set<Int> = [2, 4, 6]
    /// Every time of day that works. The plan uses the first one that is free on a given day.
    public var trainingTimes: Set<TrainingTime> = [.evening]
    public var sessionMinutes = 60
    /// Everything available. Exercises are picked from the best of them.
    public var equipment: Set<Equipment> = [.gym]

    /// Joints to go easy on; exercises that load them are swapped out.
    public var carefulJoints: Set<Joint> = []
    /// Lifts the user can already do, by exercise key.
    public var knownLifts: [String: KnownLift] = [:]

    // Eat.
    public var eating: EatingPattern?
    public var mealsPerDay: Int?

    // Day.
    public var workDays: Set<Int> = [2, 3, 4, 5, 6]
    public var workStart = 9 * 60
    public var workEnd = 18 * 60
    public var focusKinds: [FocusKind] = [
        FocusKind(name: "Deep Work", weeklyHours: 15),
        FocusKind(name: "Code Review", weeklyHours: 5),
    ]
    public var wakeTime = 7 * 60
    public var sleepTime = 23 * 60

    public init() {}

    /// The body numbers once all four are known.
    public func body(year: Int = Calendar.current.component(.year, from: .now)) -> BodyProfile? {
        guard let sex, let birthYear, let heightCm, let weightKg else { return nil }
        return BodyProfile(sex: sex, age: year - birthYear, heightCm: heightCm, weightKg: weightKg)
    }

    /// A health limit starts everyone at the first level.
    public var trainingLevel: Experience { hasHealthLimit == true ? .new : experience ?? .new }

    /// Paces that are safe for these answers. A health limit rules out Fast, and so do years of
    /// lifting when gaining, because trained muscle grows slowly.
    public var allowedPaces: [Pace] {
        let noFast = hasHealthLimit == true || (goal == .buildMuscle && experience == .experienced)
        return noFast ? [.gentle, .steady] : Pace.allCases
    }

    public var effectivePace: Pace { allowedPaces.contains(pace) ? pace : .steady }

    /// Minutes from midnight; past 24 h when sleep starts after midnight.
    public var bedMinute: Int { sleepTime <= wakeTime ? sleepTime + 24 * 60 : sleepTime }

    public var sleepWindowMinutes: Int { wakeTime + 24 * 60 - bedMinute }
}
