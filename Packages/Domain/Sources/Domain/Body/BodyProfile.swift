import Foundation

public enum Sex: String, Codable, CaseIterable, Identifiable, Sendable {
    case male, female
    public var id: String { rawValue }
}

/// How much the user moves outside training.
public enum Movement: String, Codable, CaseIterable, Identifiable, Sendable {
    case sitting, someWalking, onFeet, veryActive, physicalJob
    public var id: String { rawValue }

    /// The level for a daily step average.
    public init(averageSteps: Int) {
        switch averageSteps {
        case ..<5_000: self = .sitting
        case ..<7_500: self = .someWalking
        case ..<10_000: self = .onFeet
        case ..<12_500: self = .veryActive
        default: self = .physicalJob
        }
    }

    /// Added to the activity level of a day without movement (1.2).
    var activity: Double {
        switch self {
        case .sitting: 0
        case .someWalking: 0.10
        case .onFeet: 0.20
        case .veryActive: 0.30
        case .physicalJob: 0.40
        }
    }

    /// Typical daily steps, used when no measured average exists.
    public var typicalSteps: Int {
        switch self {
        case .sitting: 4_000
        case .someWalking: 6_000
        case .onFeet: 8_500
        case .veryActive: 11_000
        case .physicalJob: 13_000
        }
    }
}

/// Lifting experience: under 6 months, 6 months to 2 years, over 2 years.
public enum Experience: String, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case new, some, experienced
    public var id: String { rawValue }

    public static func < (a: Experience, b: Experience) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
}

/// The body numbers behind calories, protein and water.
public struct BodyProfile: Equatable, Sendable {
    public var sex: Sex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double

    public init(sex: Sex, age: Int, heightCm: Double, weightKg: Double) {
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weightKg = weightKg
    }

    private var heightSquared: Double { (heightCm / 100) * (heightCm / 100) }

    public var bmi: Double { heightSquared > 0 ? weightKg / heightSquared : 0 }

    /// Protein and fat follow the weight at BMI 27 at most: body fat above that
    /// does not need more of them.
    public var referenceWeightKg: Double { min(weightKg, 27 * heightSquared) }

    /// Calories used at rest (Mifflin-St Jeor, 1990).
    public var restingKcal: Double {
        10 * weightKg + 6.25 * heightCm - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    /// Eating below maintenance is not offered to minors or at a low body weight.
    public var allowsDeficit: Bool { age >= 18 && bmi >= 18.5 }
}

/// A goal the app proposes from the body numbers.
public struct GoalRecommendation: Equatable, Sendable {
    public let goal: TrainingGoal
    public let pace: Pace

    public static func make(body: BodyProfile, experience: Experience?) -> GoalRecommendation? {
        if body.bmi >= 27, body.allowsDeficit {
            // A muscular lifter can weigh this much without much fat.
            if experience == .experienced, body.bmi < 30 { return nil }
            return .init(goal: .loseFat, pace: .steady)
        }
        if body.bmi < 20 { return .init(goal: .buildMuscle, pace: .steady) }
        return nil
    }
}
