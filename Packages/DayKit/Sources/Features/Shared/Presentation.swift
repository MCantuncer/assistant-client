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
