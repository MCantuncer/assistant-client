import Domain
import Foundation
import Persistence

// Words and formats for the plan's answers and numbers.

extension Sex {
    var title: String { self == .male ? String(localized: "Male") : String(localized: "Female") }
}

extension Movement {
    var title: String {
        switch self {
        case .sitting: String(localized: "Mostly Sitting")
        case .someWalking: String(localized: "Some Walking")
        case .onFeet: String(localized: "On My Feet")
        case .veryActive: String(localized: "Very Active")
        case .physicalJob: String(localized: "Physical Job")
        }
    }

    var detail: String {
        switch self {
        case .sitting: String(localized: "Under 5,000 steps")
        case .someWalking: String(localized: "5,000 to 7,500 steps")
        case .onFeet: String(localized: "7,500 to 10,000 steps")
        case .veryActive: String(localized: "10,000 to 12,500 steps")
        case .physicalJob: String(localized: "More than 12,500 steps, or lifting all day")
        }
    }
}

extension Pace {
    var title: String {
        switch self {
        case .gentle: String(localized: "Gentle")
        case .steady: String(localized: "Steady")
        case .fast: String(localized: "Fast")
        }
    }
}

extension Experience {
    var title: String {
        switch self {
        case .new: String(localized: "New to It")
        case .some: String(localized: "Some Experience")
        case .experienced: String(localized: "Experienced")
        }
    }

    var detail: String {
        switch self {
        case .new: String(localized: "Under 6 months")
        case .some: String(localized: "6 months to 2 years")
        case .experienced: String(localized: "More than 2 years")
        }
    }
}

extension EatingPattern {
    var title: String {
        switch self {
        case .everything: String(localized: "Everything")
        case .noRedMeat: String(localized: "No Red Meat")
        case .vegetarian: String(localized: "Vegetarian")
        case .vegan: String(localized: "Vegan")
        }
    }
}

extension TrainingGoal {
    var detail: String {
        switch self {
        case .buildMuscle: String(localized: "Eat a little more, 6 to 10 reps")
        case .getStronger: String(localized: "Heavier weights, 3 to 6 reps")
        case .loseFat: String(localized: "Eat a little less, keep lifting")
        case .stayFit: String(localized: "Balanced training you can keep up")
        }
    }
}

extension Joint {
    var title: String {
        switch self {
        case .shoulders: String(localized: "Shoulders")
        case .lowerBack: String(localized: "Lower Back")
        case .knees: String(localized: "Knees")
        case .wrists: String(localized: "Wrists")
        }
    }
}

enum Split {
    /// Why these days become this split. `routines` are the stored English names.
    static func reason(_ routines: [String]) -> String {
        if routines.count == 2, routines.contains("Lower") {
            return String(localized: "Upper and lower body take turns, so each one rests while the other works.")
        }
        if routines.count <= 3, routines.contains(where: { $0.hasPrefix("Full Body") }) {
            return routines.contains("Lower")
                ? String(localized: "Two of your days touch, so they split into upper and lower. The third trains everything.")
                : String(localized: "Every session trains the whole body, so a missed day costs little.")
        }
        return routines.count == 5
            ? String(localized: "Every muscle twice a week: upper and lower first, then one day each for push, pull and legs.")
            : String(localized: "Every muscle twice a week, in shorter, focused sessions.")
    }
}

enum Weekday {
    static func short(_ weekday: Int) -> String { Calendar.current.shortWeekdaySymbols[(weekday - 1) % 7] }
}

enum PlanDates {
    /// Twelve weeks from today.
    static var endDate: Date { Calendar.current.date(byAdding: .weekOfYear, value: 12, to: .now) ?? .now }

    /// "19 March", or "19 Mar" when short.
    static func end(short: Bool) -> String { dayMonth(endDate, short: short) }

    static func dayMonth(_ date: Date, short: Bool = false) -> String {
        date.formatted(.dateTime.day().month(short ? .abbreviated : .wide))
    }

    /// "by 19 March"; Turkish puts the date first with its ending: "19 Mart'a kadar".
    static func by(_ date: Date, short: Bool = false) -> String {
        String(localized: "by \(dated(date, short: short))", comment: "A deadline. Turkish: the date already carries its dative ending.")
    }

    /// The date as `by` needs it in the app's language. Turkish always writes the month out,
    /// because the ending goes on the spoken word.
    static func dated(_ date: Date, short: Bool = false) -> String {
        guard AppLanguage.isTurkish else { return dayMonth(date, short: short) }
        return dayMonth(date) + Turkish.dative(month: Calendar.current.component(.month, from: date))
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

    /// "2,140" or "2.140": whole numbers in the phone's format.
    static func whole(_ value: Double) -> String { Int(value.rounded()).formatted() }
}

extension Collection where Element == PlannedMeal {
    /// The day's meal ideas by meal name. Empty for plans written before calories were always set.
    /// `swaps` are the dishes the user moved on from that day, by meal name.
    func ideas(on date: Date, for profile: Profile?, swaps: [String: Int] = [:]) -> [String: MealIdea] {
        guard let profile, profile.hasBodyNumbers else { return [:] }
        let meals = sorted { $0.time < $1.time }
        let day = Calendar.current.dateComponents([.day], from: Date(timeIntervalSinceReferenceDate: 0), to: date).day ?? 0
        let ideas = MealIdeas.make(
            for: meals.map { .init(name: $0.name, proteinG: $0.proteinG, kcal: $0.kcal) }, pattern: profile.eating, day: Swift.max(day, 0),
            swaps: swaps
        )
        return Dictionary(zip(meals.map(\.name), ideas)) { first, _ in first }
    }
}
