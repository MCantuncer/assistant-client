import Foundation
import Testing
@testable import Domain

struct EnergyPlanTests {
    /// The worked example in the plan logic doc.
    let body = BodyProfile(sex: .male, age: 32, heightCm: 180, weightKg: 102)

    private func plan(_ goal: TrainingGoal, _ pace: Pace = .steady, body: BodyProfile? = nil, experience: Experience = .some) -> EnergyPlan {
        EnergyPlan.make(body: body ?? self.body, goal: goal, pace: pace, experience: experience, movement: .someWalking, trainingHoursPerWeek: 4)
    }

    @Test func workedExample() {
        let energy = plan(.loseFat)
        #expect(energy.restingKcal == 1_990)
        #expect(abs(energy.maintenanceKcal - 2_786) < 0.01)
        #expect(energy.targetKcal == 2_250)
        #expect(energy.limit == nil)
        #expect(energy.weight(after: 12, from: 102).rounded() == 96)

        let food = NutritionPlan.make(body: body, goal: .loseFat, pace: .steady, targetKcal: 2_250, movement: .someWalking, averageSteps: 6_200)
        #expect(food.proteinG == 175)
        #expect(food.fatG == 65)
        #expect(food.carbsG == 240)
        #expect(food.waterRestDayMl == 2_000)
        #expect(food.waterTrainingDayMl == 2_500)
        #expect(food.stepGoal == 7_000)
    }

    @Test func gentleAndFastFromTheScreens() {
        let gentle = plan(.loseFat, .gentle)
        #expect(gentle.targetKcal == 2_500)
        #expect(gentle.weight(after: 12, from: 102).rounded() == 99)
        let fast = plan(.loseFat, .fast)
        #expect(fast.targetKcal == 2_100)
        #expect(fast.limit == .floor)
        #expect(abs(fast.weeklyChangeKg + 0.62) < 0.01)
    }

    @Test func caloriesStayAboveEveryFloor() {
        for sex in Sex.allCases {
            for weight in stride(from: 45.0, through: 180, by: 9) {
                for height in stride(from: 150.0, through: 200, by: 10) {
                    for movement in Movement.allCases {
                        for age in [18, 40, 70] {
                            let body = BodyProfile(sex: sex, age: age, heightCm: height, weightKg: weight)
                            let e = EnergyPlan.make(body: body, goal: .loseFat, pace: .fast, experience: .some, movement: movement, trainingHoursPerWeek: 2)
                            let lowest = min(max(e.restingKcal, e.maintenanceKcal * 0.75, sex == .male ? 1_500 : 1_200), e.maintenanceKcal - 25)
                            #expect(e.targetKcal >= lowest - 0.001)
                            #expect(e.weeklyChangeKg <= 0)
                        }
                    }
                }
            }
        }
    }

    @Test func noDeficitForMinorsOrLowWeight() {
        let minor = plan(.loseFat, body: BodyProfile(sex: .male, age: 17, heightCm: 180, weightKg: 102))
        #expect(minor.limit == .noDeficit)
        #expect(minor.weeklyChangeKg == 0)
        #expect(plan(.loseFat, body: BodyProfile(sex: .female, age: 25, heightCm: 170, weightKg: 52)).limit == .noDeficit)
    }

    @Test func experiencedLiftersDoNotGainFast() {
        #expect(plan(.buildMuscle, .fast, experience: .experienced) == plan(.buildMuscle, .steady, experience: .experienced))
        #expect(plan(.buildMuscle, .fast).targetKcal > plan(.buildMuscle, .steady).targetKcal)
    }

    @Test func recommendations() {
        func suggest(_ weight: Double, age: Int = 30, _ experience: Experience? = .some) -> TrainingGoal? {
            GoalRecommendation.make(body: BodyProfile(sex: .male, age: age, heightCm: 180, weightKg: weight), experience: experience)?.goal
        }
        #expect(suggest(102) == .loseFat)
        #expect(suggest(90, .experienced) == nil)
        #expect(suggest(100, .experienced) == .loseFat)
        #expect(suggest(75) == nil)
        #expect(suggest(60) == .buildMuscle)
        #expect(suggest(102, age: 16) == nil)
    }

    @Test func stepGoalsAddAThousandUpToACap() {
        #expect(NutritionPlan.stepGoal(goal: .stayFit, average: 7_800) == 8_000)
        #expect(NutritionPlan.stepGoal(goal: .loseFat, average: 9_600) == 10_000)
        #expect(NutritionPlan.stepGoal(goal: .stayFit, average: 11_000) == 11_000)
    }

    @Test(arguments: [(3_000, Movement.sitting), (5_000, .someWalking), (7_500, .onFeet), (12_499, .veryActive), (12_500, .physicalJob)])
    func movementFromSteps(steps: Int, expected: Movement) {
        #expect(Movement(averageSteps: steps) == expected)
        #expect(Movement(averageSteps: expected.typicalSteps) == expected)
    }
}

struct MealTests {
    @Test func timesSpreadFromWakingToEvening() {
        let times = MealTimes.make(count: 4, wake: 7 * 60, sleep: 23 * 60, training: nil)
        #expect(times == [7 * 60 + 45, 11 * 60 + 45, 16 * 60, 20 * 60])
    }

    @Test func timesHoldForManyDays() {
        for count in 2...5 {
            for wake in stride(from: 5 * 60, through: 10 * 60, by: 30) {
                for sleep in [21 * 60 + 30, 23 * 60, 30, 90] {
                    for start in [nil, wake + 45, 12 * 60 + 15, 18 * 60 + 30] as [Int?] {
                        let bed = sleep <= wake ? sleep + 1_440 : sleep
                        let training = start.map { $0..<($0 + 60) }
                        if let training, training.upperBound > bed - 90 { continue }
                        let times = MealTimes.make(count: count, wake: wake, sleep: sleep, training: training)
                        let label = "\(count) meals, wake \(wake), bed \(bed), training \(start ?? -1): \(times)"
                        #expect(times.count == count)
                        #expect(times == times.sorted() && Set(times).count == count, "\(label)")
                        #expect(times[0] >= wake + 45, "\(label)")
                        if let training {
                            #expect(times.allSatisfy { $0 + 30 <= training.lowerBound || $0 >= training.upperBound }, "\(label)")
                            #expect(times.contains { $0 >= training.lowerBound - 180 && $0 <= training.upperBound + 180 }, "\(label)")
                        }
                    }
                }
            }
        }
    }

    @Test func namesAreUnique() {
        for count in 2...5 {
            #expect(Set(MealTimes.names(count: count)).count == count)
        }
    }

    @Test func recipesUseKnownFoods() {
        let recipes = Slot.allCases.flatMap(\.recipes)
        for recipe in recipes {
            #expect(recipe.foodKeys.allSatisfy { FoodTable.byKey($0) != nil }, "\(recipe.key)")
            #expect(recipe.foodKeys.allSatisfy { Kitchen.byKey[$0] != nil }, "\(recipe.key)")
        }
        #expect(Set(recipes.map(\.key)).count == recipes.count)
        #expect(Set(FoodTable.all.map(\.usdaNumber)).count == FoodTable.all.count)
        #expect(FoodTable.all.allSatisfy { Kitchen.byKey[$0.key] != nil })
    }

    /// A step is a short name in both languages and only uses foods of its dish.
    @Test func stepsAreShortAndComplete() {
        for recipe in Slot.allCases.flatMap(\.recipes) {
            #expect((1...4).contains(recipe.steps.count), "\(recipe.key)")
            for text in [recipe.title, recipe.tools, recipe.pantry] + recipe.steps.flatMap({ [$0.title] + $0.tags + [$0.cue].compactMap(\.self) }) {
                #expect(!text.en.isEmpty && !text.tr.isEmpty, "\(recipe.key)")
            }
            for step in recipe.steps {
                #expect(step.title.en.split(separator: " ").count <= 5, "\(step.title.en)")
                #expect(step.title.tr.split(separator: " ").count <= 5, "\(step.title.tr)")
                #expect(step.uses.allSatisfy { recipe.foodKeys.contains($0.key) }, "\(recipe.key): \(step.title.en)")
                #expect((step.cue?.en.split(separator: " ").count ?? 0) <= 14, "\(step.cue?.en ?? "")")
            }
            // Every food is used in some step, so no amount is left unexplained.
            let used = Set(recipe.steps.flatMap(\.uses).map(\.key))
            #expect(recipe.foodKeys.allSatisfy(used.contains), "\(recipe.key): \(recipe.foodKeys.filter { !used.contains($0) })")
        }
    }

    @Test func sharesGiveSnacksLess() {
        #expect(MealIdeas.shares(for: MealTimes.names(count: 4)) == [0.25, 0.3, 0.15, 0.3])
        for count in 2...5 {
            let names = MealTimes.names(count: count)
            #expect(abs(MealIdeas.shares(for: names).reduce(0, +) - 1) < 1e-9)
            let targets = MealIdeas.targets(for: names, proteinG: 205, kcal: 2_150)
            #expect(targets.reduce(0) { $0 + $1.proteinG } == 205)
            #expect(abs(targets.reduce(0) { $0 + $1.kcal } - 2_150) <= 20)
        }
        #expect(MealIdeas.targets(for: MealTimes.names(count: 4), proteinG: 205, kcal: 2_150).map(\.proteinG) == [51, 62, 31, 61])
    }

    @Test func kitchenMeasures() {
        func portion(_ key: String, _ grams: Double) -> MealIdea.Portion { .init(food: FoodTable.byKey(key)!, grams: grams) }
        let rice = portion("white-rice", 180)
        #expect(rice.buyGrams == 60)
        #expect(rice.measure(.en) == "¼ cup, dry")
        #expect(rice.measure(.tr) == "çeyrek su bardağı, çiğ")
        #expect(rice.inStep(.en) == "60 g rice")
        #expect(portion("chicken", 180).amount == ("240", "g"))
        #expect(portion("chicken", 180).measure(.tr) == "çiğ")
        #expect(portion("eggs", 150).amount == ("3", ""))
        #expect(portion("eggs", 150).inStep(.tr) == "3 yumurta")
        #expect(portion("eggs", 50).inStep(.en) == "1 egg")
        #expect(portion("olive-oil", 5).measure(.en) == "1 teaspoon")
        #expect(portion("olive-oil", 5).measure(.tr) == "1 tatlı kaşığı")
        #expect(portion("olive-oil", 15).measure(.tr) == "1 yemek kaşığı")
        #expect(portion("greek-yogurt", 300).measure(.tr) == "1,5 su bardağı")
        #expect(portion("greek-yogurt", 300).measure(.en) == "1 cup")
        #expect(portion("avocado", 30).measure(.en) == "a quarter")
        #expect(portion("avocado", 75).measure(.tr) == "yarım")
        #expect(portion("walnuts", 10).measure(.en) == "5 halves")
        #expect(portion("almonds", 15).measure(.en) == "13 almonds")
        #expect(portion("bread", 30).measure(.tr) == "1 dilim")
        #expect(portion("broccoli", 150).measure(.en) == "half a head")
        #expect(portion("spinach", 100).inStep(.tr) == "100 g ıspanak")
        #expect(portion("cottage-cheese", 200).inStep(.tr, share: 0.5) == "100 g lor peyniri")
        #expect(portion("cucumber", 100).measure(.en) == nil)
    }

    /// Protein, fat and carbohydrate explain the calories of every food, so no value was misplaced.
    @Test func foodValuesAddUp() {
        for food in FoodTable.all {
            let sum = food.protein * 4 + food.fat * 9 + food.carbs * 4
            #expect(abs(sum - food.kcal) <= max(food.kcal * 0.2, 15), "\(food.name): \(sum) and \(food.kcal)")
        }
    }

    static let days: [(protein: Double, kcal: Double)] = [(205, 2_150), (175, 2_250), (130, 2_000), (100, 1_600), (160, 3_000)]

    @Test(arguments: EatingPattern.allCases)
    func ideasFitThePatternAndTheTargets(pattern: EatingPattern) {
        for (protein, kcal) in Self.days {
            for count in 3...5 {
                let targets = MealIdeas.targets(for: MealTimes.names(count: count), proteinG: protein, kcal: kcal)
                for day in 0..<35 {
                    let ideas = MealIdeas.make(for: targets, pattern: pattern, day: day)
                    #expect(ideas.count == count)
                    #expect(Set(ideas.map { $0.portions[0].food.key }).count == count, "repeat on day \(day), \(Int(protein)) g: \(ideas.map(\.title))")
                    for (idea, target) in zip(ideas, targets) {
                        let label = "\(idea.title), \(Int(target.proteinG)) g, \(Int(target.kcal)) kcal: \(idea.portions.map(\.text))"
                        #expect(idea.portions.allSatisfy { pattern.allows($0.food.source) }, "\(label)")
                        #expect(idea.proteinG >= target.proteinG * 0.88, "\(label)")
                        #expect(idea.proteinG <= target.proteinG * 1.2 + 4, "\(label)")
                        #expect(idea.kcal <= target.kcal * 1.3, "\(label)")
                    }
                }
            }
        }
    }

    /// The title never names a food that is not on the plate, and nothing is hidden in the dish.
    @Test(arguments: EatingPattern.allCases)
    func everyFoodOfTheDishIsOnThePlate(pattern: EatingPattern) {
        let recipes = Dictionary(uniqueKeysWithValues: Slot.allCases.flatMap(\.recipes).map { ($0.key, $0) })
        let powders: Set = ["whey", "soy-protein"]
        for (protein, kcal) in Self.days {
            for count in 2...5 {
                let targets = MealIdeas.targets(for: MealTimes.names(count: count), proteinG: protein, kcal: kcal)
                for day in 0..<14 {
                    for idea in MealIdeas.make(for: targets, pattern: pattern, day: day) {
                        let recipe = recipes[idea.key]!
                        let plate = Set(idea.portions.map(\.food.key))
                        #expect(recipe.foodKeys.allSatisfy(plate.contains), "\(idea.title): \(idea.portions.map(\.text))")
                        // Protein powder is a shake or oats by name, or a shake beside the meal that the title announces.
                        let extra = plate.subtracting(recipe.foodKeys)
                        #expect(extra.isSubset(of: powders))
                        #expect(extra.isEmpty == !idea.title.hasSuffix("with a protein shake"), "\(idea.title)")
                        #expect(extra.isEmpty == !idea.titles.tr.hasSuffix("yanında protein içeceği"))
                        if !extra.isEmpty { #expect(idea.amounts(in: idea.steps.last!, .en).count == 1) }
                        if powders.contains(recipe.main.key) {
                            #expect(["shake", "Protein oats"].contains { idea.title.contains($0) }, "\(idea.title)")
                        } else {
                            #expect(recipe.foodKeys.allSatisfy { !powders.contains($0) })
                        }
                    }
                }
            }
        }
    }

    /// People who eat meat or fish are not handed tofu with a shake.
    @Test func plantDishesAreForPlantEaters() {
        let plant = Set(Slot.allCases.flatMap(\.recipes).filter(\.plant).map(\.key))
        let targets = MealIdeas.targets(for: MealTimes.names(count: 4), proteinG: 205, kcal: 2_150)
        for day in 0..<28 {
            let ideas = MealIdeas.make(for: targets, pattern: .everything, day: day)
            #expect(ideas.allSatisfy { !plant.contains($0.key) })
            #expect(ideas.allSatisfy { !$0.title.contains("protein shake,") })
        }
    }

    @Test func swappingGivesAnotherDish() {
        let targets = MealIdeas.targets(for: MealTimes.names(count: 4), proteinG: 175, kcal: 2_250)
        let planned = MealIdeas.make(for: targets, pattern: .everything, day: 3)
        let swapped = MealIdeas.make(for: targets, pattern: .everything, day: 3, swaps: ["Lunch": 1])
        #expect(planned[1].key != swapped[1].key)
        #expect(planned[0].key == swapped[0].key)
    }

    @Test func redMeatIsAtMostTwiceAWeek() {
        let targets = MealIdeas.targets(for: MealTimes.names(count: 4), proteinG: 180, kcal: 2_240)
        for start in 0..<20 {
            let red = (start..<start + 7).filter { day in
                MealIdeas.make(for: targets, pattern: .everything, day: day).contains { $0.portions.contains { $0.food.source == .redMeat } }
            }
            #expect(red.count == 2)
        }
    }
}
