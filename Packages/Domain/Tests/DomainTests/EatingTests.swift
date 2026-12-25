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
        for recipe in Slot.allCases.flatMap(\.recipes) {
            #expect(recipe.foodKeys.allSatisfy { FoodTable.byKey($0) != nil }, "\(recipe.title)")
        }
        #expect(Set(FoodTable.all.map(\.usdaNumber)).count == FoodTable.all.count)
    }

    /// Protein, fat and carbohydrate explain the calories of every food, so no value was misplaced.
    @Test func foodValuesAddUp() {
        for food in FoodTable.all {
            let sum = food.protein * 4 + food.fat * 9 + food.carbs * 4
            #expect(abs(sum - food.kcal) <= max(food.kcal * 0.2, 15), "\(food.name): \(sum) and \(food.kcal)")
        }
    }

    @Test(arguments: EatingPattern.allCases)
    func ideasFitThePatternAndTheTargets(pattern: EatingPattern) {
        for (protein, kcal) in [(175.0, 2_250.0), (130, 2_000), (100, 1_600), (160, 3_000)] {
            for count in 3...5 {
                let n = Double(count)
                let targets = MealTimes.names(count: count).map { MealIdeas.Target(name: $0, proteinG: protein / n, kcal: kcal / n) }
                for day in 0..<35 {
                    let ideas = MealIdeas.make(for: targets, pattern: pattern, day: day)
                    #expect(ideas.count == count)
                    #expect(Set(ideas.map { $0.portions[0].food.key }).count == count, "repeat on day \(day): \(ideas.map(\.title))")
                    for idea in ideas {
                        let label = "\(idea.title), \(Int(protein / n)) g, \(Int(kcal / n)) kcal: \(idea.portions.map(\.text))"
                        #expect(idea.portions.allSatisfy { pattern.allows($0.food.source) }, "\(label)")
                        #expect(abs(idea.proteinG - protein / n) <= max(protein / n * 0.15, 5), "\(label)")
                        #expect(abs(idea.kcal - kcal / n) <= kcal / n * 0.12, "\(label)")
                    }
                }
            }
        }
    }

    @Test func redMeatIsAtMostTwiceAWeek() {
        let targets = MealTimes.names(count: 4).map { MealIdeas.Target(name: $0, proteinG: 45, kcal: 560) }
        for start in 0..<20 {
            let red = (start..<start + 7).filter { day in
                MealIdeas.make(for: targets, pattern: .everything, day: day).contains { $0.portions.contains { $0.food.source == .redMeat } }
            }
            #expect(red.count <= 2)
        }
    }
}
