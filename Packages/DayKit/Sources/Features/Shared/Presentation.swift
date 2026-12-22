import DesignSystem
import Domain
import SwiftUI

// How domain values look on screen. Domain stays free of UI.

extension Area {
    var title: String {
        switch self {
        case .train: "Train"
        case .eat: "Eat"
        case .work: "Work"
        }
    }

    var symbol: String {
        switch self {
        case .train: "dumbbell.fill"
        case .eat: "fork.knife"
        case .work: "laptopcomputer"
        }
    }

    var color: Color {
        switch self {
        case .train: Theme.train
        case .eat: Theme.eat
        case .work: Theme.work
        }
    }

    /// End stop of the ring gradient: the next step of the family.
    var colorEnd: Color {
        switch self {
        case .train: Theme.eat
        case .eat: Theme.work
        case .work: Theme.water
        }
    }
}

extension TrainingGoal {
    var symbol: String {
        switch self {
        case .buildMuscle: "figure.strengthtraining.traditional"
        case .getStronger: "scalemass.fill"
        case .loseFat: "flame.fill"
        case .stayFit: "heart.fill"
        }
    }
}

extension Equipment {
    var symbol: String {
        switch self {
        case .gym: "building.2.fill"
        case .dumbbells: "dumbbell.fill"
        case .bodyweight: "figure.core.training"
        }
    }
}

extension InterviewAnswers.TrainingTime {
    var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "After Work"
        }
    }
}

/// App-wide appearance setting.
public enum Appearance: String, CaseIterable, Identifiable, Sendable {
    case dark, light, system

    public var id: String { rawValue }
    var title: String { rawValue.capitalized }

    public var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

/// An icon per kind of training day, read from the routine's name or focus.
enum RoutineIcon {
    static func symbol(for name: String, focus: String = "") -> String {
        let rules: [(keys: [String], symbol: String)] = [
            (["full"], "figure.cross.training"),
            (["push", "chest"], "figure.strengthtraining.traditional"),
            (["pull", "back"], "figure.rower"),
            (["leg", "squat"], "figure.step.training"),
            (["upper"], "figure.arms.open"),
            (["lower", "glute"], "figure.strengthtraining.functional"),
            (["core", "abs"], "figure.core.training"),
            (["cardio", "conditioning"], "figure.highintensity.intervaltraining"),
            (["mobility", "stretch"], "figure.flexibility"),
        ]
        // The name decides first ("Upper" with a chest-and-back focus is Upper); the focus is a fallback.
        for text in [name.lowercased(), focus.lowercased()] {
            if let rule = rules.first(where: { rule in rule.keys.contains { text.contains($0) } }) { return rule.symbol }
        }
        return "dumbbell.fill"
    }
}
