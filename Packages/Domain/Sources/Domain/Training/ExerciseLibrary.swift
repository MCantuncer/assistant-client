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
    /// Main lifts rep range and accessory rep range.
    public var mainReps: ClosedRange<Int> {
        switch self {
        case .getStronger: 4...6
        case .buildMuscle: 6...10
        case .loseFat, .stayFit: 8...12
        }
    }
    public var accessoryReps: ClosedRange<Int> {
        switch self {
        case .getStronger: 6...10
        case .buildMuscle: 10...15
        case .loseFat, .stayFit: 12...15
        }
    }
}

public enum Equipment: String, Codable, CaseIterable, Identifiable, Sendable {
    case gym, dumbbells, bodyweight
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .gym: "Full Gym"
        case .dumbbells: "Dumbbells at Home"
        case .bodyweight: "No Equipment"
        }
    }
}

public enum Pattern: String, Sendable {
    case squat, hinge, horizontalPush, verticalPush, horizontalPull, verticalPull, lunge, chestIso, shoulderIso, biceps, triceps, calves, core
}

public struct ExerciseTemplate: Sendable, Equatable {
    public let key: String
    public let name: String
    public let pattern: Pattern
    public let equipment: Set<Equipment>
    public let muscles: [String]
    public let cues: [String]
    public let steps: [String]
    /// Starting weight as a fraction of body weight; nil for bodyweight work.
    public let startRatio: Double?
    public let increment: Double
    public let isMain: Bool
}

/// Built-in exercise library with written cues. Demo clips come later.
public enum ExerciseLibrary {
    public static let all: [ExerciseTemplate] = [
        .init(key: "back-squat", name: "Back Squat", pattern: .squat, equipment: [.gym], muscles: ["Quads", "Glutes"],
              cues: ["Brace before you descend", "Knees track over toes", "Drive the floor away"],
              steps: ["Bar on upper back, feet shoulder width", "Sit down and back to below parallel", "Stand up keeping the chest tall"], startRatio: 0.6, increment: 2.5, isMain: true),
        .init(key: "goblet-squat", name: "Goblet Squat", pattern: .squat, equipment: [.dumbbells, .gym], muscles: ["Quads", "Glutes"],
              cues: ["Elbows inside the knees", "Chest up", "Full depth"],
              steps: ["Hold one dumbbell at the chest", "Squat between your heels", "Stand tall"], startRatio: 0.25, increment: 2, isMain: true),
        .init(key: "air-squat", name: "Tempo Squat", pattern: .squat, equipment: [.bodyweight], muscles: ["Quads", "Glutes"],
              cues: ["Three seconds down", "Pause at the bottom", "Drive up fast"],
              steps: ["Feet shoulder width", "Lower slowly to full depth", "Stand up"], startRatio: nil, increment: 0, isMain: true),
        .init(key: "romanian-deadlift", name: "Romanian Deadlift", pattern: .hinge, equipment: [.gym], muscles: ["Hamstrings", "Glutes"],
              cues: ["Soft knees", "Push hips back", "Bar close to the legs"],
              steps: ["Stand holding the bar", "Hinge until hamstrings stretch", "Squeeze glutes to stand"], startRatio: 0.6, increment: 2.5, isMain: true),
        .init(key: "db-rdl", name: "Dumbbell Romanian Deadlift", pattern: .hinge, equipment: [.dumbbells], muscles: ["Hamstrings", "Glutes"],
              cues: ["Hips back", "Flat back", "Weights close"],
              steps: ["Dumbbells at the thighs", "Hinge to mid shin", "Stand up"], startRatio: 0.2, increment: 2, isMain: true),
        .init(key: "glute-bridge", name: "Single-Leg Glute Bridge", pattern: .hinge, equipment: [.bodyweight], muscles: ["Glutes", "Hamstrings"],
              cues: ["Ribs down", "Push through the heel", "Pause at the top"],
              steps: ["Lie on your back, one foot planted", "Lift hips until straight", "Lower with control"], startRatio: nil, increment: 0, isMain: false),
        .init(key: "bench-press", name: "Bench Press", pattern: .horizontalPush, equipment: [.gym], muscles: ["Chest", "Triceps"],
              cues: ["Shoulder blades pinned", "Bar to lower chest", "Feet drive into floor"],
              steps: ["Lie with eyes under the bar", "Lower to the chest", "Press up and slightly back"], startRatio: 0.5, increment: 2.5, isMain: true),
        .init(key: "db-bench", name: "Dumbbell Press", pattern: .horizontalPush, equipment: [.dumbbells], muscles: ["Chest", "Triceps"],
              cues: ["Elbows at 45°", "Control the descent", "Press together"],
              steps: ["Lie back with dumbbells at the chest", "Press up", "Lower slowly"], startRatio: 0.18, increment: 2, isMain: true),
        .init(key: "push-up", name: "Push-Up", pattern: .horizontalPush, equipment: [.bodyweight, .dumbbells], muscles: ["Chest", "Triceps"],
              cues: ["Body in one line", "Chest to the floor", "Elbows at 45°"],
              steps: ["Hands under shoulders", "Lower until chest nearly touches", "Push away"], startRatio: nil, increment: 0, isMain: true),
        .init(key: "overhead-press", name: "Overhead Press", pattern: .verticalPush, equipment: [.gym], muscles: ["Shoulders", "Triceps"],
              cues: ["Squeeze glutes", "Head through at the top", "Bar over mid foot"],
              steps: ["Bar on front shoulders", "Press straight up", "Lower to the chin"], startRatio: 0.35, increment: 2.5, isMain: true),
        .init(key: "db-shoulder-press", name: "Dumbbell Shoulder Press", pattern: .verticalPush, equipment: [.dumbbells], muscles: ["Shoulders", "Triceps"],
              cues: ["Ribs down", "Wrists over elbows"],
              steps: ["Dumbbells at the shoulders", "Press overhead", "Lower to the ears"], startRatio: 0.12, increment: 2, isMain: false),
        .init(key: "pike-push-up", name: "Pike Push-Up", pattern: .verticalPush, equipment: [.bodyweight], muscles: ["Shoulders", "Triceps"],
              cues: ["Hips high", "Head forward of hands"],
              steps: ["Form an upside-down V", "Lower the head to the floor", "Press back up"], startRatio: nil, increment: 0, isMain: false),
        .init(key: "barbell-row", name: "Barbell Row", pattern: .horizontalPull, equipment: [.gym], muscles: ["Back", "Biceps"],
              cues: ["Flat back", "Pull to the belly", "Pause at the top"],
              steps: ["Hinge to 45° holding the bar", "Row to the lower ribs", "Lower with control"], startRatio: 0.5, increment: 2.5, isMain: true),
        .init(key: "db-row", name: "One-Arm Dumbbell Row", pattern: .horizontalPull, equipment: [.dumbbells, .gym], muscles: ["Back", "Biceps"],
              cues: ["Elbow to the hip", "Don't twist"],
              steps: ["Hand and knee on a bench", "Row the dumbbell to the hip", "Lower fully"], startRatio: 0.25, increment: 2, isMain: false),
        .init(key: "inverted-row", name: "Table Row", pattern: .horizontalPull, equipment: [.bodyweight], muscles: ["Back", "Biceps"],
              cues: ["Body straight", "Chest to the edge"],
              steps: ["Lie under a sturdy table", "Pull the chest up", "Lower slowly"], startRatio: nil, increment: 0, isMain: true),
        .init(key: "lat-pulldown", name: "Lat Pulldown", pattern: .verticalPull, equipment: [.gym], muscles: ["Lats", "Biceps"],
              cues: ["Chest up", "Elbows to the pockets"],
              steps: ["Grip just outside shoulders", "Pull the bar to the upper chest", "Let it rise with control"], startRatio: 0.5, increment: 2.5, isMain: true),
        .init(key: "pull-up", name: "Pull-Up", pattern: .verticalPull, equipment: [.bodyweight, .dumbbells], muscles: ["Lats", "Biceps"],
              cues: ["Start from a dead hang", "Chin over the bar"],
              steps: ["Hang with straight arms", "Pull until chin clears", "Lower fully"], startRatio: nil, increment: 0, isMain: false),
        .init(key: "walking-lunge", name: "Walking Lunge", pattern: .lunge, equipment: [.gym, .dumbbells, .bodyweight], muscles: ["Quads", "Glutes"],
              cues: ["Long step", "Back knee kisses the floor"],
              steps: ["Step forward", "Lower the back knee", "Drive into the next step"], startRatio: nil, increment: 2, isMain: false),
        .init(key: "incline-db-press", name: "Incline Dumbbell Press", pattern: .chestIso, equipment: [.gym, .dumbbells], muscles: ["Upper Chest"],
              cues: ["30° bench", "Stretch at the bottom"],
              steps: ["Set the bench to 30°", "Press up over the chest", "Lower to a deep stretch"], startRatio: 0.15, increment: 2, isMain: false),
        .init(key: "lateral-raise", name: "Lateral Raise", pattern: .shoulderIso, equipment: [.gym, .dumbbells], muscles: ["Side Delts"],
              cues: ["Lead with the elbows", "Stop at shoulder height"],
              steps: ["Dumbbells at your sides", "Raise out to the sides", "Lower slowly"], startRatio: 0.07, increment: 1, isMain: false),
        .init(key: "biceps-curl", name: "Dumbbell Curl", pattern: .biceps, equipment: [.gym, .dumbbells], muscles: ["Biceps"],
              cues: ["Elbows still", "Squeeze at the top"],
              steps: ["Arms straight", "Curl up", "Lower fully"], startRatio: 0.1, increment: 1, isMain: false),
        .init(key: "triceps-pushdown", name: "Triceps Pushdown", pattern: .triceps, equipment: [.gym], muscles: ["Triceps"],
              cues: ["Elbows pinned", "Lock out"],
              steps: ["Hold the rope at chest height", "Push down to straight arms", "Return slowly"], startRatio: 0.25, increment: 2.5, isMain: false),
        .init(key: "overhead-triceps", name: "Overhead Triceps Extension", pattern: .triceps, equipment: [.dumbbells], muscles: ["Triceps"],
              cues: ["Elbows forward", "Deep stretch"],
              steps: ["Hold one dumbbell overhead", "Lower behind the head", "Extend up"], startRatio: 0.12, increment: 2, isMain: false),
        .init(key: "dips", name: "Chair Dip", pattern: .triceps, equipment: [.bodyweight], muscles: ["Triceps", "Chest"],
              cues: ["Shoulders down", "Elbows back"],
              steps: ["Hands on a chair behind you", "Lower until elbows reach 90°", "Press up"], startRatio: nil, increment: 0, isMain: false),
        .init(key: "calf-raise", name: "Standing Calf Raise", pattern: .calves, equipment: [.gym, .dumbbells, .bodyweight], muscles: ["Calves"],
              cues: ["Full stretch", "Pause at the top"],
              steps: ["Balls of feet on a step", "Rise as high as you can", "Lower below the step"], startRatio: nil, increment: 2.5, isMain: false),
        .init(key: "plank", name: "Plank", pattern: .core, equipment: [.gym, .dumbbells, .bodyweight], muscles: ["Core"],
              cues: ["Squeeze glutes", "Ribs down"],
              steps: ["Forearms under shoulders", "Hold a straight line"], startRatio: nil, increment: 0, isMain: false),
    ]

    public static func byKey(_ key: String) -> ExerciseTemplate? { all.first { $0.key == key } }

    /// The best exercise for a pattern with the given equipment.
    public static func pick(_ pattern: Pattern, for equipment: Equipment) -> ExerciseTemplate? {
        all.first { $0.pattern == pattern && $0.equipment.contains(equipment) }
    }

    /// The best exercise for a pattern with any of the given equipment. The library
    /// lists the stronger option first, so a gym lift wins over a home variant.
    public static func pick(_ pattern: Pattern, for equipment: Set<Equipment>) -> ExerciseTemplate? {
        all.first { $0.pattern == pattern && !$0.equipment.isDisjoint(with: equipment.isEmpty ? [.bodyweight] : equipment) }
    }
}
