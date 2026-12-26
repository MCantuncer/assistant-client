import Foundation

/// One meal as a recipe: portions that fit its protein and calorie share, and how to cook it.
public struct MealIdea: Equatable, Sendable {
    public struct Portion: Equatable, Sendable {
        public let food: Food
        /// Grams as eaten, which is what the food values count.
        public let grams: Double

        /// "Chicken breast 150 g", "3 eggs".
        public var text: String {
            if let eggs { return eggs == 1 ? "1 egg" : "\(eggs) eggs" }
            return "\(food.name) \(Int(grams)) g"
        }

        public func name(_ language: Language) -> String {
            language == .tr ? Kitchen.byKey[food.key]?.name ?? food.name : food.name
        }

        /// Grams to weigh before cooking: raw meat and fish, dry grains.
        public var buyGrams: Double {
            let amount = grams * (Kitchen.byKey[food.key]?.buy ?? 1)
            let step = amount < 50 ? 5.0 : 10
            return max((amount / step).rounded() * step, step)
        }

        /// The number and its unit, apart: ("240", "g"), ("3", "").
        public var amount: (number: String, unit: String) {
            if let eggs { return ("\(eggs)", "") }
            return ("\(Int(buyGrams))", "g")
        }

        /// "⅓ cup, dry", "1 medium", "raw". Nil when there is nothing useful to add.
        public func measure(_ language: Language) -> String? {
            let kitchen = Kitchen.byKey[food.key]
            let parts = [kitchen?.measure?.text(buyGrams, language), kitchen?.note?(language)].compactMap(\.self)
            return parts.isEmpty ? nil : parts.joined(separator: ", ")
        }

        /// The amount inside a step: "60 g rice", "3 eggs", "100 g lor peyniri".
        public func inStep(_ language: Language, share: Double = 1) -> String {
            let name = name(language).lowercased(with: language.locale)
            if let eggs { return "\(max(Int((Double(eggs) * share).rounded()), 1)) \(language == .tr || eggs > 1 ? name : "egg")" }
            let part = buyGrams * share
            return "\(Int((part / 5).rounded() * 5)) g \(name)"
        }

        public var proteinG: Double { food.protein * grams / 100 }

        private var eggs: Int? {
            food.key == "eggs" ? Int((grams / MealIdeas.eggGrams).rounded()) : nil
        }
    }

    /// One thing to do, short enough to read with a pan in the other hand.
    public struct Step: Equatable, Sendable {
        public let title: Words
        /// The foods that go in at this step, with the share of each.
        public let uses: [Use]
        public let heat: Heat?
        /// How long it takes, for the timer.
        public let seconds: Int?
        /// The time is for each side.
        public let perSide: Bool
        /// Short extras: "2 cm pieces", "salt, pepper".
        public let tags: [Words]
        /// The one sentence that prevents a mistake.
        public let cue: Words?

        public struct Use: Equatable, Sendable {
            public let key: String
            public let share: Double
        }
    }

    public enum Heat: String, Sendable {
        case low, mediumLow, medium, mediumHigh, veryHot, off, boiling, simmerCovered

        public var words: Words {
            switch self {
            case .low: Words("Low heat", "Kısık ateş")
            case .mediumLow: Words("Medium-low", "Orta-kısık ateş")
            case .medium: Words("Medium heat", "Orta ateş")
            case .mediumHigh: Words("Medium-high", "Orta-yüksek ateş")
            case .veryHot: Words("Very hot pan", "Çok kızgın tava")
            case .off: Words("Off the heat", "Ocaktan al")
            case .boiling: Words("Boiling salted water", "Kaynar tuzlu su")
            case .simmerCovered: Words("Low heat, lid on", "Kısık ateş, kapak kapalı")
            }
        }
    }

    /// Stays the same for a dish in every language and at every size.
    public let key: String
    public let titles: Words
    public let portions: [Portion]
    public let minutes: Int
    public let tools: Words
    public let pantry: Words
    public let steps: [Step]

    /// The English title, which is also what a plan stores.
    public var title: String { titles.en }

    public var proteinG: Double { total(\.protein) }
    public var kcal: Double { total(\.kcal) }
    public var carbsG: Double { total(\.carbs) }
    public var fatG: Double { total(\.fat) }

    public func portion(_ key: String) -> Portion? { portions.first { $0.food.key == key } }

    /// The amounts a step needs, in the order it names them.
    public func amounts(in step: Step, _ language: Language) -> [String] {
        step.uses.compactMap { use in portion(use.key)?.inStep(language, share: use.share) }
    }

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

    /// The share of the day's protein and calories each meal carries: breakfast 25, lunch and
    /// dinner 30 each and a snack 15 of every 100, scaled to the meals the day has.
    public static func shares(for names: [String]) -> [Double] {
        let weights = names.map { name -> Double in
            switch Slot(mealName: name) {
            case .breakfast: 25
            case .snack: 15
            case .lunch, .dinner: 30
            }
        }
        let total = weights.reduce(0, +)
        return weights.map { $0 / total }
    }

    /// Protein and calories for each meal. The parts add up to the day's numbers.
    public static func targets(for names: [String], proteinG: Double, kcal: Double) -> [Target] {
        var targets = shares(for: names).enumerated().map { index, share in
            Target(name: names[index], proteinG: (proteinG * share).rounded(), kcal: (kcal * share / 10).rounded() * 10)
        }
        if let last = targets.indices.last {
            targets[last].proteinG += proteinG.rounded() - targets.reduce(0) { $0 + $1.proteinG }
        }
        return targets
    }

    /// The day's ideas, in the order of `targets`. `day` is any number that grows by one a day.
    /// `swaps` moves a meal on to its next dish: meal name to the number of swaps.
    public static func make(for targets: [Target], pattern: EatingPattern, day: Int, swaps: [String: Int] = [:]) -> [MealIdea] {
        var used = Set<String>()
        let plantEater = pattern == .vegetarian || pattern == .vegan
        return targets.enumerated().map { index, target in
            let slot = Slot(mealName: target.name)
            var options = slot.recipes.filter { $0.fits(pattern) && (!$0.plant || plantEater) }
            // Red meat is dinner on two days of the week, and never on the others.
            let red = options.filter(\.isRedMeat)
            if slot == .dinner, !red.isEmpty, red.count < options.count {
                options = redMeatDays.contains(day % 7) ? red : options.filter { !$0.isRedMeat }
            }
            let sized = options.map { ($0, $0.portioned(proteinG: target.proteinG, kcal: target.kcal)) }
            // A dish is served only when real food reaches the protein. When none can, the dish
            // comes with a shake beside it, and says so.
            let reaching = sized.filter { reaches($0.1, target) }
            let turn = day + index + (swaps[target.name] ?? 0)
            func rotated<T>(_ list: [T]) -> [T] {
                guard !list.isEmpty else { return [] }
                let start = turn % list.count
                return Array(list[start...] + list[..<start])
            }
            let fresh: ((Recipe, MealIdea)) -> Bool = { !used.contains($0.0.main.key) }
            let pool = rotated(reaching)
            // No protein food twice in a day, even if that means a dish that needs the shake.
            let pick = pool.first(where: fresh) ?? rotated(sized).first(where: fresh) ?? pool.first ?? rotated(sized)[0]
            used.insert(pick.0.main.key)
            guard !reaches(pick.1, target) else { return pick.1 }
            return pick.0.portioned(proteinG: target.proteinG, kcal: target.kcal, shake: pattern.allows(.dairyOrEgg) ? "whey" : "soy-protein")
        }
    }

    static let redMeatDays: Set<Int> = [1, 4]

    static func reaches(_ idea: MealIdea, _ target: Target) -> Bool {
        idea.proteinG >= target.proteinG * 0.9 && idea.kcal <= target.kcal * 1.15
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

/// A dish: a protein food, sometimes a second one, a carbohydrate, a vegetable or fruit, and a fat.
/// Every food of the dish is always on the plate; only the grams change with the meal.
struct Recipe: Sendable {
    /// A food with the least and the most of it that still makes the dish, in grams as eaten.
    struct Part: Sendable {
        let key: String
        let min: Double
        let max: Double

        init(_ key: String, _ min: Double, _ max: Double) {
            self.key = key
            self.min = min
            self.max = max
        }
    }

    let key: String
    /// Made for people who eat no meat or fish; others get dishes with more protein.
    var plant = false
    let title: Words
    let main: Part
    /// A second protein food, named in the title.
    var side: Part?
    var carb: Part?
    let produce: Part
    let fat: Part
    let minutes: Int
    let tools: Words
    let pantry: Words
    let steps: [MealIdea.Step]

    var isRedMeat: Bool { FoodTable.byKey(main.key)?.source == .redMeat }

    var foodKeys: [String] { [main.key, side?.key, carb?.key, produce.key, fat.key].compactMap(\.self) }

    func fits(_ pattern: EatingPattern) -> Bool {
        foodKeys.compactMap(FoodTable.byKey).allSatisfy { pattern.allows($0.source) }
    }

    func portioned(proteinG: Double, kcal: Double, shake: String? = nil) -> MealIdea {
        var grams = [produce.key: produce.min]
        func food(_ key: String) -> Food { FoodTable.byKey(key)! }
        /// What every other food in the meal already gives.
        func others(than key: String, _ value: KeyPath<Food, Double>) -> Double {
            grams.reduce(0) { $1.key == key ? $0 : $0 + food($1.key)[keyPath: value] * $1.value / 100 }
        }
        func fill(_ part: Part, _ value: KeyPath<Food, Double>, to target: Double) {
            let missing = target - others(than: part.key, value)
            grams[part.key] = Swift.min(Swift.max(missing / food(part.key)[keyPath: value] * 100, part.min), part.max)
        }
        // The second protein food and the shake only top up, so they start at their least.
        if let side { grams[side.key] = side.min }
        let powder = shake.flatMap { foodKeys.contains($0) ? nil : Part($0, 0, 45) }
        // Each food changes what the others must cover, so settle in a few rounds.
        for _ in 0..<30 {
            if let side { grams[side.key] = side.min }
            if let powder { grams[powder.key] = 0 }
            fill(main, \.protein, to: proteinG)
            if let side { fill(side, \.protein, to: proteinG) }
            if let powder { fill(powder, \.protein, to: proteinG) }
            fill(fat, \.fat, to: kcal * 0.28 / 9)
            if let carb { fill(carb, \.kcal, to: kcal) }
        }
        // A big meal can use up the carbohydrate portion; fat covers the rest.
        if kcal > others(than: "", \.kcal) * 1.05 { fill(fat, \.kcal, to: kcal) }

        let order = [main.key, side?.key, carb?.key, produce.key, fat.key, powder?.key].compactMap(\.self)
        let portions = order.compactMap { key -> MealIdea.Portion? in
            guard let amount = grams[key] else { return nil }
            let step = Self.step(food(key))
            let rounded = (amount / step).rounded() * step
            return rounded > 0 ? .init(food: food(key), grams: rounded) : nil
        }
        let shaken = powder.flatMap { part in portions.contains { $0.food.key == part.key } ? part.key : nil }
        return MealIdea(
            key: key,
            titles: shaken == nil ? title : Words("\(title.en), with a protein shake", "\(title.tr), yanında protein içeceği"),
            portions: portions, minutes: minutes, tools: tools, pantry: pantry,
            steps: steps + (shaken.map { [Self.shakeStep($0)] } ?? [])
        )
    }

    private static func shakeStep(_ key: String) -> MealIdea.Step {
        .init(title: Words("Shake the protein", "Protein içeceğini hazırla"), uses: [.init(key: key, share: 1)], heat: nil, seconds: nil, perSide: false,
              tags: [Words("300 ml cold water", "300 ml soğuk su")], cue: nil)
    }

    private static func step(_ food: Food) -> Double {
        switch food.key {
        case "eggs": MealIdeas.eggGrams
        case "bread": 30
        default: food.kcal > 300 || food.key == "whey" ? 5 : 10
        }
    }
}
