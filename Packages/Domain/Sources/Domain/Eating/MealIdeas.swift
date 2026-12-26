import Foundation

/// One meal with portions that fit its protein and calorie share.
public struct MealIdea: Equatable, Sendable {
    public struct Portion: Equatable, Sendable {
        public let food: Food
        public let grams: Double

        /// "Chicken breast 150 g", "3 eggs".
        public var text: String {
            if food.key == "eggs" {
                let count = Int((grams / MealIdeas.eggGrams).rounded())
                return count == 1 ? "1 egg" : "\(count) eggs"
            }
            return "\(food.name) \(Int(grams)) g"
        }
    }

    public let title: String
    public let portions: [Portion]

    public var proteinG: Double { total(\.protein) }
    public var kcal: Double { total(\.kcal) }

    private func total(_ value: KeyPath<Food, Double>) -> Double {
        portions.reduce(0) { $0 + $1.food[keyPath: value] * $1.grams / 100 }
    }
}

/// Meal ideas that change from day to day and never repeat a protein food within a day.
public enum MealIdeas {
    public struct Target: Equatable, Sendable {
        public var name: String
        public var proteinG: Double
        public var kcal: Double

        public init(name: String, proteinG: Double, kcal: Double) {
            self.name = name
            self.proteinG = proteinG
            self.kcal = kcal
        }
    }

    public static let eggGrams = 50.0

    /// The day's ideas, in the order of `targets`. `day` is any number that grows by one a day.
    public static func make(for targets: [Target], pattern: EatingPattern, day: Int) -> [MealIdea] {
        var used = Set<String>()
        return targets.enumerated().map { index, target in
            let options = Slot(mealName: target.name).recipes.filter { $0.fits(pattern) }
            let start = (day + index) % options.count
            let rotated = options[start...] + options[..<start]
            let recipe = rotated.first { !used.contains($0.main) } ?? options[start]
            used.insert(recipe.main)
            return recipe.portioned(proteinG: target.proteinG, kcal: target.kcal)
        }
    }
}

enum Slot: CaseIterable {
    case breakfast, lunch, dinner, snack

    init(mealName: String) {
        if mealName.contains("Snack") {
            self = .snack
        } else if mealName == "Breakfast" {
            self = .breakfast
        } else if mealName == "Lunch" {
            self = .lunch
        } else {
            self = .dinner
        }
    }

    var recipes: [Recipe] {
        switch self {
        case .breakfast: Recipe.breakfasts
        case .lunch: Recipe.lunches
        case .dinner: Recipe.dinners
        case .snack: Recipe.snacks
        }
    }
}

/// A protein food, carbohydrate, vegetable or fruit, and fat. Grams are worked out per meal.
struct Recipe: Sendable {
    let title: String
    let main: String
    /// The largest sensible portion of the protein food, in grams.
    let mainMax: Double
    /// Covers the protein the main food cannot reach.
    var booster: String?
    let carb: String
    let produce: String
    let fat: String

    var foodKeys: [String] { [main, carb, produce, fat] + (booster.map { [$0] } ?? []) }

    func fits(_ pattern: EatingPattern) -> Bool {
        foodKeys.compactMap(FoodTable.byKey).allSatisfy { pattern.allows($0.source) }
    }

    func portioned(proteinG: Double, kcal: Double) -> MealIdea {
        var grams = [produce: 100.0]
        func food(_ key: String) -> Food { FoodTable.byKey(key)! }
        /// What every other food in the meal already gives.
        func others(than key: String, _ value: KeyPath<Food, Double>) -> Double {
            // The booster only tops up, so the main food is sized without it.
            grams.reduce(0) { $1.key == key || (key == main && $1.key == booster) ? $0 : $0 + food($1.key)[keyPath: value] * $1.value / 100 }
        }
        func fill(_ key: String, _ value: KeyPath<Food, Double>, to target: Double, max limit: Double) {
            let missing = target - others(than: key, value)
            grams[key] = min(max(missing / food(key)[keyPath: value] * 100, 0), limit)
        }
        // Each food changes what the others must cover, so settle in a few rounds.
        for _ in 0..<30 {
            fill(main, \.protein, to: proteinG, max: mainMax)
            if let booster { fill(booster, \.protein, to: proteinG, max: Self.boosterMax(booster)) }
            fill(fat, \.fat, to: kcal * 0.28 / 9, max: Self.fatMax(food(fat)))
            fill(carb, \.kcal, to: kcal, max: food(carb).kcal > 200 ? 200 : 600)
        }
        // A big meal can use up the carbohydrate portion; fat covers the rest.
        if kcal > others(than: "", \.kcal) * 1.05 { fill(fat, \.kcal, to: kcal, max: Self.fatMax(food(fat))) }

        let portions = [main, booster, carb, produce, fat].compactMap { key -> MealIdea.Portion? in
            guard let key, let amount = grams[key] else { return nil }
            let step = Self.step(food(key))
            let rounded = (amount / step).rounded() * step
            return rounded > 0 ? .init(food: food(key), grams: rounded) : nil
        }
        return MealIdea(title: title, portions: portions)
    }

    private static func fatMax(_ food: Food) -> Double {
        switch food.fat {
        case 90...: 25
        case 40...: 50
        default: 150
        }
    }

    private static func boosterMax(_ key: String) -> Double {
        key == "whey" || key == "soy-protein" ? 60 : 300
    }

    private static func step(_ food: Food) -> Double {
        if food.key == "eggs" { return MealIdeas.eggGrams }
        return food.kcal > 300 || food.key == "whey" ? 5 : 10
    }

    static let breakfasts: [Recipe] = [
        .init(title: "Eggs, toast and avocado", main: "eggs", mainMax: 150, booster: "cottage-cheese",
              carb: "bread", produce: "tomatoes", fat: "avocado"),
        .init(title: "Yogurt, oats and blueberries", main: "greek-yogurt", mainMax: 300, booster: "whey",
              carb: "oats", produce: "blueberries", fat: "almonds"),
        .init(title: "Cottage cheese on toast", main: "cottage-cheese", mainMax: 300, booster: "whey",
              carb: "bread", produce: "cucumber", fat: "walnuts"),
        .init(title: "Tofu scramble on toast", main: "tofu", mainMax: 250, booster: "soy-protein",
              carb: "bread", produce: "spinach", fat: "avocado"),
        .init(title: "Protein oats with banana", main: "soy-protein", mainMax: 60, carb: "oats", produce: "banana", fat: "peanut-butter"),
    ]

    static let lunches: [Recipe] = [
        .init(title: "Chicken, rice and broccoli", main: "chicken", mainMax: 300,
              carb: "white-rice", produce: "broccoli", fat: "olive-oil"),
        .init(title: "Tuna, pasta and tomatoes", main: "tuna", mainMax: 300, carb: "pasta", produce: "tomatoes", fat: "olive-oil"),
        .init(title: "Turkey, bulgur and peppers", main: "turkey", mainMax: 300, carb: "bulgur", produce: "peppers", fat: "olive-oil"),
        .init(title: "Lentils, bulgur and yogurt", main: "lentils", mainMax: 150, booster: "greek-yogurt",
              carb: "bulgur", produce: "tomatoes", fat: "olive-oil"),
        .init(title: "Chickpea and cottage cheese bowl", main: "chickpeas", mainMax: 120, booster: "cottage-cheese",
              carb: "quinoa", produce: "cucumber", fat: "olive-oil"),
        .init(title: "Tempeh, rice and broccoli", main: "tempeh", mainMax: 200, booster: "soy-protein",
              carb: "brown-rice", produce: "broccoli", fat: "olive-oil"),
        .init(title: "Lentil and quinoa bowl", main: "lentils", mainMax: 150, booster: "soy-protein",
              carb: "quinoa", produce: "carrots", fat: "olive-oil"),
    ]

    // Red meat is two dinners in seven.
    static let dinners: [Recipe] = [
        .init(title: "Salmon, potatoes, asparagus", main: "salmon", mainMax: 250,
              carb: "potatoes", produce: "asparagus", fat: "olive-oil"),
        .init(title: "Beef, potatoes, green beans", main: "beef", mainMax: 250,
              carb: "potatoes", produce: "green-beans", fat: "olive-oil"),
        .init(title: "White fish, rice and spinach", main: "cod", mainMax: 300, carb: "white-rice", produce: "spinach", fat: "olive-oil"),
        .init(title: "Tofu, rice and peppers", main: "tofu", mainMax: 300, booster: "soy-protein",
              carb: "brown-rice", produce: "peppers", fat: "olive-oil"),
        .init(title: "Beef pasta with tomatoes", main: "ground-beef", mainMax: 250, carb: "pasta", produce: "tomatoes", fat: "olive-oil"),
        .init(title: "Shrimp, quinoa and peppers", main: "shrimp", mainMax: 300, carb: "quinoa", produce: "peppers", fat: "avocado"),
        .init(title: "Black beans and sweet potato", main: "black-beans", mainMax: 150, booster: "soy-protein",
              carb: "sweet-potato", produce: "spinach", fat: "avocado"),
    ]

    static let snacks: [Recipe] = [
        .init(title: "Yogurt, strawberries and nuts", main: "greek-yogurt", mainMax: 300, booster: "whey",
              carb: "oats", produce: "strawberries", fat: "walnuts"),
        .init(title: "Protein shake, banana and nuts", main: "whey", mainMax: 60, carb: "oats", produce: "banana", fat: "almonds"),
        .init(title: "Cottage cheese, apple and nuts", main: "cottage-cheese", mainMax: 300, booster: "whey",
              carb: "bread", produce: "apple", fat: "walnuts"),
        .init(title: "Edamame, toast and apple", main: "edamame", mainMax: 200, booster: "soy-protein",
              carb: "bread", produce: "apple", fat: "pumpkin-seeds"),
        .init(title: "Chickpeas, toast and peppers", main: "chickpeas", mainMax: 120, booster: "soy-protein",
              carb: "bread", produce: "peppers", fat: "pumpkin-seeds"),
        .init(title: "Soy shake, banana and peanut butter", main: "soy-protein", mainMax: 60,
              carb: "oats", produce: "banana", fat: "peanut-butter"),
    ]
}
