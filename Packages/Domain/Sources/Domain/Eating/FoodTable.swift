import Foundation

public enum EatingPattern: String, Codable, CaseIterable, Identifiable, Sendable {
    case everything, noRedMeat, vegetarian, vegan
    public var id: String { rawValue }

    func allows(_ source: Food.Source) -> Bool {
        switch source {
        case .plant: true
        case .dairyOrEgg: self != .vegan
        case .poultryOrFish: self == .everything || self == .noRedMeat
        case .redMeat: self == .everything
        }
    }
}

/// A food with its values per 100 g, as eaten (meat, grains and beans cooked; oats dry).
public struct Food: Equatable, Sendable {
    public enum Source: Sendable { case plant, dairyOrEgg, poultryOrFish, redMeat }

    public let key: String
    public let name: String
    public let source: Source
    /// The food's number in the USDA database.
    public let usdaNumber: String
    public let kcal: Double
    public let protein: Double
    public let fat: Double
    public let carbs: Double
}

/// Values from the USDA National Nutrient Database for Standard Reference,
/// Release 28 (2015). Copied by script from the database, not typed by hand.
public enum FoodTable {
    public static func byKey(_ key: String) -> Food? { index[key] }

    private static let index = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })

    public static let all: [Food] = [
        .init(key: "chicken", name: "Chicken breast", source: .poultryOrFish, usdaNumber: "05064", kcal: 165, protein: 31.02, fat: 3.57, carbs: 0),
        .init(key: "turkey", name: "Turkey breast", source: .poultryOrFish, usdaNumber: "05711", kcal: 136, protein: 29.51, fat: 1.97, carbs: 0),
        .init(key: "beef", name: "Lean beef steak", source: .redMeat, usdaNumber: "23610", kcal: 178, protein: 29.42, fat: 5.84, carbs: 0),
        .init(key: "ground-beef", name: "Lean ground beef", source: .redMeat, usdaNumber: "23560", kcal: 193, protein: 29.17, fat: 7.58, carbs: 0),
        .init(key: "salmon", name: "Salmon", source: .poultryOrFish, usdaNumber: "15237", kcal: 206, protein: 22.1, fat: 12.35, carbs: 0),
        .init(key: "cod", name: "White fish", source: .poultryOrFish, usdaNumber: "15016", kcal: 105, protein: 22.83, fat: 0.86, carbs: 0),
        .init(key: "tuna", name: "Canned tuna", source: .poultryOrFish, usdaNumber: "15184", kcal: 116, protein: 25.51, fat: 0.82, carbs: 0),
        .init(key: "shrimp", name: "Shrimp", source: .poultryOrFish, usdaNumber: "15271", kcal: 99, protein: 23.98, fat: 0.28, carbs: 0.2),
        .init(key: "eggs", name: "Eggs", source: .dairyOrEgg, usdaNumber: "01129", kcal: 155, protein: 12.58, fat: 10.61, carbs: 1.12),
        .init(key: "greek-yogurt", name: "Greek yogurt", source: .dairyOrEgg, usdaNumber: "01287", kcal: 73, protein: 9.95, fat: 1.92, carbs: 3.94),
        .init(key: "cottage-cheese", name: "Cottage cheese", source: .dairyOrEgg, usdaNumber: "01015", kcal: 81, protein: 10.45, fat: 2.27, carbs: 4.76),
        .init(key: "feta", name: "Feta", source: .dairyOrEgg, usdaNumber: "01019", kcal: 264, protein: 14.21, fat: 21.28, carbs: 4.09),
        .init(key: "milk", name: "Milk", source: .dairyOrEgg, usdaNumber: "01079", kcal: 50, protein: 3.3, fat: 1.98, carbs: 4.8),
        .init(key: "whey", name: "Whey protein", source: .dairyOrEgg, usdaNumber: "14066", kcal: 352, protein: 78.13, fat: 1.56, carbs: 6.25),
        .init(key: "soy-protein", name: "Soy protein", source: .plant, usdaNumber: "16122", kcal: 335, protein: 88.32, fat: 3.39, carbs: 0),
        .init(key: "soy-milk", name: "Soy milk", source: .plant, usdaNumber: "16222", kcal: 33, protein: 2.86, fat: 1.61, carbs: 1.74),
        .init(key: "tofu", name: "Tofu", source: .plant, usdaNumber: "16126", kcal: 78, protein: 9.04, fat: 4.17, carbs: 2.85),
        .init(key: "tempeh", name: "Tempeh", source: .plant, usdaNumber: "16174", kcal: 195, protein: 19.91, fat: 11.38, carbs: 7.62),
        .init(key: "edamame", name: "Edamame", source: .plant, usdaNumber: "11212", kcal: 121, protein: 11.91, fat: 5.2, carbs: 8.91),
        .init(key: "lentils", name: "Lentils", source: .plant, usdaNumber: "16070", kcal: 116, protein: 9.02, fat: 0.38, carbs: 20.13),
        .init(key: "chickpeas", name: "Chickpeas", source: .plant, usdaNumber: "16057", kcal: 164, protein: 8.86, fat: 2.59, carbs: 27.42),
        .init(key: "black-beans", name: "Black beans", source: .plant, usdaNumber: "16015", kcal: 132, protein: 8.86, fat: 0.54, carbs: 23.71),
        .init(key: "oats", name: "Oats", source: .plant, usdaNumber: "08120", kcal: 379, protein: 13.15, fat: 6.52, carbs: 67.7),
        .init(key: "white-rice", name: "Rice", source: .plant, usdaNumber: "20045", kcal: 130, protein: 2.69, fat: 0.28, carbs: 28.17),
        .init(key: "brown-rice", name: "Brown rice", source: .plant, usdaNumber: "20037", kcal: 123, protein: 2.74, fat: 0.97, carbs: 25.58),
        .init(key: "bulgur", name: "Bulgur", source: .plant, usdaNumber: "20013", kcal: 83, protein: 3.08, fat: 0.24, carbs: 18.58),
        .init(key: "pasta", name: "Whole-wheat pasta", source: .plant, usdaNumber: "20125", kcal: 149, protein: 5.99, fat: 1.71, carbs: 30.07),
        .init(key: "bread", name: "Whole-wheat bread", source: .plant, usdaNumber: "18075", kcal: 252, protein: 12.45, fat: 3.5, carbs: 42.71),
        .init(key: "potatoes", name: "Potatoes", source: .plant, usdaNumber: "11367", kcal: 86, protein: 1.71, fat: 0.1, carbs: 20.01),
        .init(key: "sweet-potato", name: "Sweet potato", source: .plant, usdaNumber: "11508", kcal: 90, protein: 2.01, fat: 0.15, carbs: 20.71),
        .init(key: "quinoa", name: "Quinoa", source: .plant, usdaNumber: "20137", kcal: 120, protein: 4.4, fat: 1.92, carbs: 21.3),
        .init(key: "banana", name: "Banana", source: .plant, usdaNumber: "09040", kcal: 89, protein: 1.09, fat: 0.33, carbs: 22.84),
        .init(key: "apple", name: "Apple", source: .plant, usdaNumber: "09003", kcal: 52, protein: 0.26, fat: 0.17, carbs: 13.81),
        .init(key: "blueberries", name: "Blueberries", source: .plant, usdaNumber: "09050", kcal: 57, protein: 0.74, fat: 0.33, carbs: 14.49),
        .init(key: "strawberries", name: "Strawberries", source: .plant, usdaNumber: "09316", kcal: 32, protein: 0.67, fat: 0.3, carbs: 7.68),
        .init(key: "broccoli", name: "Broccoli", source: .plant, usdaNumber: "11091", kcal: 35, protein: 2.38, fat: 0.41, carbs: 7.18),
        .init(key: "spinach", name: "Spinach", source: .plant, usdaNumber: "11457", kcal: 23, protein: 2.86, fat: 0.39, carbs: 3.63),
        .init(key: "tomatoes", name: "Tomatoes", source: .plant, usdaNumber: "11529", kcal: 18, protein: 0.88, fat: 0.2, carbs: 3.89),
        .init(key: "cucumber", name: "Cucumber", source: .plant, usdaNumber: "11205", kcal: 15, protein: 0.65, fat: 0.11, carbs: 3.63),
        .init(key: "green-beans", name: "Green beans", source: .plant, usdaNumber: "11053", kcal: 35, protein: 1.89, fat: 0.28, carbs: 7.88),
        .init(key: "peppers", name: "Red peppers", source: .plant, usdaNumber: "11821", kcal: 31, protein: 0.99, fat: 0.3, carbs: 6.03),
        .init(key: "carrots", name: "Carrots", source: .plant, usdaNumber: "11124", kcal: 41, protein: 0.93, fat: 0.24, carbs: 9.58),
        .init(key: "asparagus", name: "Asparagus", source: .plant, usdaNumber: "11012", kcal: 22, protein: 2.4, fat: 0.22, carbs: 4.11),
        .init(key: "olive-oil", name: "Olive oil", source: .plant, usdaNumber: "04053", kcal: 884, protein: 0, fat: 100, carbs: 0),
        .init(key: "avocado", name: "Avocado", source: .plant, usdaNumber: "09037", kcal: 160, protein: 2, fat: 14.66, carbs: 8.53),
        .init(key: "almonds", name: "Almonds", source: .plant, usdaNumber: "12061", kcal: 579, protein: 21.15, fat: 49.93, carbs: 21.55),
        .init(key: "walnuts", name: "Walnuts", source: .plant, usdaNumber: "12155", kcal: 654, protein: 15.23, fat: 65.21, carbs: 13.71),
        .init(key: "peanut-butter", name: "Peanut butter", source: .plant, usdaNumber: "16398", kcal: 598, protein: 22.21, fat: 51.36, carbs: 22.31),
        .init(key: "pumpkin-seeds", name: "Pumpkin seeds", source: .plant, usdaNumber: "12014", kcal: 559, protein: 30.23, fat: 49.05, carbs: 10.71),
    ]
}
