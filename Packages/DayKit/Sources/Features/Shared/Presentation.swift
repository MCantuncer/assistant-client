import DesignSystem
import Domain
import SwiftUI

// How domain values look on screen. Domain stays free of UI.

extension Area {
    var title: String {
        switch self {
        case .train: String(localized: "Train")
        case .eat: String(localized: "Eat")
        case .work: String(localized: "Work")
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
    var title: String {
        switch self {
        case .buildMuscle: String(localized: "Build Muscle")
        case .getStronger: String(localized: "Get Stronger")
        case .loseFat: String(localized: "Lose Fat")
        case .stayFit: String(localized: "Stay Fit and Healthy")
        }
    }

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
    var title: String {
        switch self {
        case .gym: String(localized: "Full Gym")
        case .dumbbells: String(localized: "Dumbbells and a Bench")
        case .pullUpBar: String(localized: "Pull-Up Bar")
        case .bodyweight: String(localized: "No Equipment")
        }
    }

    var symbol: String {
        switch self {
        case .gym: "building.2.fill"
        case .dumbbells: "dumbbell.fill"
        case .pullUpBar: "figure.climbing"
        case .bodyweight: "figure.core.training"
        }
    }
}

extension InterviewAnswers.TrainingTime {
    var title: String {
        switch self {
        case .morning: String(localized: "Morning")
        case .midday: String(localized: "Midday")
        case .evening: String(localized: "After Work")
        }
    }
}

/// App-wide appearance setting.
public enum Appearance: String, CaseIterable, Identifiable, Sendable {
    case dark, light, system

    public var id: String { rawValue }
    var title: String {
        switch self {
        case .dark: String(localized: "Dark")
        case .light: String(localized: "Light")
        case .system: String(localized: "System")
        }
    }

    public var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

extension Muscle {
    /// The stored English name in the app's language.
    var localizedTitle: String { Content.text(title) }
}

/// An icon per kind of training day, read from the routine's name or focus (stored in English).
enum RoutineIcon {
    private static let rules: [(keys: [String], icon: IconTile.Icon)] = [
        (["full"], .routine(.fullBody)),
        (["push", "chest"], .routine(.push)),
        (["pull", "back"], .routine(.pull)),
        (["leg", "squat"], .routine(.legs)),
        (["upper"], .routine(.upper)),
        (["lower", "glute"], .routine(.lower)),
        (["core", "abs"], .symbol("figure.core.training")),
        (["cardio", "conditioning"], .symbol("figure.run")),
        (["mobility", "stretch"], .symbol("figure.flexibility")),
    ]

    static func icon(for name: String, focus: String = "") -> IconTile.Icon {
        // The name decides first ("Upper" with a chest-and-back focus is Upper); the focus is a fallback.
        for text in [name.lowercased(), focus.lowercased()] {
            if let rule = rules.first(where: { rule in rule.keys.contains { text.contains($0) } }) { return rule.icon }
        }
        return .symbol("dumbbell.fill")
    }
}
