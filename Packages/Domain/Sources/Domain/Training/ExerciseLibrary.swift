import Foundation

public enum TrainingGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case buildMuscle, getStronger, loseFat, stayFit
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .buildMuscle: "Build Muscle"
        case .getStronger: "Get Stronger"
        case .loseFat: "Lose Fat"
        case .stayFit: "Stay Fit and Healthy"
        }
    }
}

public enum Equipment: String, Codable, CaseIterable, Identifiable, Sendable {
    case gym, dumbbells, pullUpBar, bodyweight
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .gym: "Full Gym"
        case .dumbbells: "Dumbbells and a Bench"
        case .pullUpBar: "Pull-Up Bar"
        case .bodyweight: "No Equipment"
        }
    }
}

/// The kind of movement; exercises of one pattern can replace each other.
public enum Pattern: String, Sendable {
    case squat, hinge, lunge, legCurl, legExtension, glute, calves
    case horizontalPush, inclinePush, verticalPush, chestFly, sideDelt, triceps
    case horizontalPull, verticalPull, rearDelt, biceps
    case core
}

public enum Muscle: String, CaseIterable, Sendable {
    case chest, back, shoulders, biceps, triceps, quads, hamstrings, glutes, calves, core
    public var title: String { rawValue.capitalized }
}

/// A joint the user wants to go easy on.
public enum Joint: String, Codable, CaseIterable, Identifiable, Sendable {
    case shoulders, lowerBack, knees, wrists
    public var id: String { rawValue }
}

public struct ExerciseTemplate: Sendable, Equatable, Identifiable {
    public var id: String { key }
    public let key: String
    public let name: String
    public let pattern: Pattern
    /// Any one of these is enough.
    public let equipment: Set<Equipment>
    /// A set counts fully for these muscles and half for the ones that assist.
    public let targets: [Muscle]
    public let assists: [Muscle]
    /// The least experience it suits.
    public let level: Experience
    public let joints: Set<Joint>
    public let cues: [String]
    public let steps: [String]
    /// The smallest weight step; 0 for body weight only.
    public let increment: Double
    /// A light weight to start from when the working weight is unknown; nil for body weight only.
    public let firstWeightKg: Double?

    public var muscles: [String] { (targets + assists).map(\.title) }
    public var isWeighted: Bool { firstWeightKg != nil }
}

/// Built-in exercise library with written cues. Demo clips come later.
/// Within a pattern the preferred exercise comes first.
public enum ExerciseLibrary {
    public static let all: [ExerciseTemplate] = legs + push + pull + core

    private static let index = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })

    public static func byKey(_ key: String) -> ExerciseTemplate? { index[key] }

    /// Every exercise of the pattern the user can do, best first.
    public static func options(_ pattern: Pattern, equipment: Set<Equipment>, level: Experience, avoiding joints: Set<Joint>) -> [ExerciseTemplate] {
        // Everyone can train with body weight.
        let available = equipment.union([.bodyweight])
        return all.filter {
            $0.pattern == pattern && $0.level <= level && !$0.equipment.isDisjoint(with: available) && $0.joints.isDisjoint(with: joints)
        }
    }

    /// What can replace an exercise in a routine: the same movement, not already there.
    public static func alternatives(
        to key: String, in routine: Set<String>, equipment: Set<Equipment>, level: Experience, avoiding joints: Set<Joint>
    ) -> [ExerciseTemplate] {
        guard let current = byKey(key) else { return [] }
        return options(current.pattern, equipment: equipment, level: level, avoiding: joints).filter { $0.key != key && !routine.contains($0.key) }
    }
}
