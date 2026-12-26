import Domain
import Foundation
import Persistence

// Words and formats for the plan's answers and numbers.

extension Sex {
    var title: String { self == .male ? "Male" : "Female" }
}

extension Movement {
    var title: String {
        switch self {
        case .sitting: "Mostly Sitting"
        case .someWalking: "Some Walking"
        case .onFeet: "On My Feet"
        case .veryActive: "Very Active"
        case .physicalJob: "Physical Job"
        }
    }

    var detail: String {
        switch self {
        case .sitting: "Under 5,000 steps"
        case .someWalking: "5,000 to 7,500 steps"
        case .onFeet: "7,500 to 10,000 steps"
        case .veryActive: "10,000 to 12,500 steps"
        case .physicalJob: "More than 12,500 steps, or lifting all day"
        }
    }
}

extension Pace {
    var title: String {
        switch self {
        case .gentle: "Gentle"
        case .steady: "Steady"
        case .fast: "Fast"
        }
    }
}

extension Experience {
    var title: String {
        switch self {
        case .new: "New to It"
        case .some: "Some Experience"
        case .experienced: "Experienced"
        }
    }

    var detail: String {
        switch self {
        case .new: "Under 6 months"
        case .some: "6 months to 2 years"
        case .experienced: "More than 2 years"
        }
    }
}

extension EatingPattern {
    var title: String {
        switch self {
        case .everything: "Everything"
        case .noRedMeat: "No Red Meat"
        case .vegetarian: "Vegetarian"
        case .vegan: "Vegan"
        }
    }
}

extension TrainingGoal {
    var detail: String {
        switch self {
        case .buildMuscle: "Eat a little more, 6 to 10 reps"
        case .getStronger: "Heavier weights, 3 to 6 reps"
        case .loseFat: "Eat a little less, keep lifting"
        case .stayFit: "Balanced training you can keep up"
        }
    }
}

extension Joint {
    var title: String {
        switch self {
        case .shoulders: "Shoulders"
        case .lowerBack: "Lower Back"
        case .knees: "Knees"
        case .wrists: "Wrists"
        }
    }
}

enum Split {
    /// Why these days become this split.
    static func reason(_ routines: [String]) -> String {
        if routines.count == 2, routines.contains("Lower") { return "Upper and lower body take turns, so each one rests while the other works." }
        if routines.count <= 3, routines.contains(where: { $0.hasPrefix("Full Body") }) {
            return routines.contains("Lower")
                ? "Two of your days touch, so they split into upper and lower. The third trains everything."
                : "Every session trains the whole body, so a missed day costs little."
        }
        return routines.count == 5
            ? "Every muscle twice a week: upper and lower first, then one day each for push, pull and legs."
            : "Every muscle twice a week, in shorter, focused sessions."
    }
}

enum Weekday {
    static func short(_ weekday: Int) -> String { Calendar.current.shortWeekdaySymbols[(weekday - 1) % 7] }
}

enum PlanDates {
    /// Twelve weeks from today: "19 March", or "19 Mar" when short.
    static func end(short: Bool) -> String {
        let date = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: .now) ?? .now
        return date.formatted(.dateTime.day().month(short ? .abbreviated : .wide))
    }
}

enum Measure {
    private static var isMetric: Bool { Locale.current.measurementSystem != .us }

    static func height(_ cm: Double) -> String {
        isMetric ? "\(NumberEntry.text(cm, unit: .cm)) cm" : NumberEntry.text(cm, unit: .ft)
    }

    static func weight(_ kg: Double) -> String {
        isMetric ? "\(NumberEntry.text(kg, unit: .kg)) kg" : "\(NumberEntry.text(kg, unit: .lb)) lb"
    }

    /// "0.5 kg"
    static func weeklyChange(_ kg: Double) -> String {
        WeightText().weekly(kg)
    }

    static func liters(_ ml: Double) -> String { "\((ml / 1000).formatted(.number.precision(.fractionLength(0...1)))) L" }
}

extension Collection where Element == PlannedMeal {
    /// The day's meal ideas by meal name. Empty for plans written before calories were always set.
    func ideas(on date: Date, for profile: Profile?) -> [String: MealIdea] {
        guard let profile, profile.hasBodyNumbers else { return [:] }
        let meals = sorted { $0.time < $1.time }
        let day = Calendar.current.dateComponents([.day], from: Date(timeIntervalSinceReferenceDate: 0), to: date).day ?? 0
        let ideas = MealIdeas.make(
            for: meals.map { .init(name: $0.name, proteinG: $0.proteinG, kcal: $0.kcal) }, pattern: profile.eating, day: Swift.max(day, 0)
        )
        return Dictionary(zip(meals.map(\.name), ideas)) { first, _ in first }
    }
}
