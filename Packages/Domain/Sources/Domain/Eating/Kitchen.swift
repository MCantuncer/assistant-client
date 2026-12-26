import Foundation

/// How a food is bought and measured in a kitchen. The food table holds values as eaten;
/// this turns them into what goes on the scale before cooking, and into a spoon, cup or piece.
struct Kitchen: Sendable {
    enum Measure: Sendable {
        /// Counted pieces. `size` is a word such as "medium" that stands without a noun.
        case pieces(grams: Double, one: String, many: String, tr: String, size: Bool = false)
        /// Grams in one millilitre. English uses a 240 ml cup, Turkish a 200 ml water glass.
        case cup(density: Double)
        /// Grams in one tablespoon.
        case spoon(grams: Double)
        case handful(grams: Double)
        case scoop(grams: Double)
    }

    var name: String
    /// Grams to buy for one gram as eaten.
    var buy = 1.0
    var note: Words?
    var measure: Measure?

    static let raw = Words("raw", "çiğ")
    static let dry = Words("dry", "çiğ")
    static let cooked = Words("cooked or canned", "haşlanmış ya da konserve")

    static func medium(_ grams: Double) -> Measure { .pieces(grams: grams, one: "medium", many: "medium", tr: "orta boy", size: true) }

    static let byKey: [String: Kitchen] = [
        "chicken": .init(name: "Tavuk göğsü", buy: 1.33, note: raw),
        "turkey": .init(name: "Hindi göğsü", buy: 1.33, note: raw),
        "beef": .init(name: "Az yağlı dana biftek", buy: 1.33, note: raw),
        "ground-beef": .init(name: "Az yağlı dana kıyma", buy: 1.33, note: raw),
        "salmon": .init(name: "Somon", buy: 1.2, note: raw),
        "cod": .init(name: "Beyaz balık", buy: 1.25, note: raw),
        "tuna": .init(name: "Konserve ton balığı", note: Words("drained", "süzülmüş")),
        "shrimp": .init(name: "Karides", buy: 1.25, note: Words("raw, peeled", "çiğ, ayıklanmış")),
        "eggs": .init(name: "Yumurta"),
        "greek-yogurt": .init(name: "Süzme yoğurt", measure: .cup(density: 1.03)),
        "cottage-cheese": .init(name: "Lor peyniri", measure: .cup(density: 0.94)),
        "feta": .init(name: "Beyaz peynir"),
        "milk": .init(name: "Süt", measure: .cup(density: 1.03)),
        "whey": .init(name: "Whey protein tozu", measure: .scoop(grams: 30)),
        "soy-protein": .init(name: "Soya protein tozu", measure: .scoop(grams: 30)),
        "soy-milk": .init(name: "Soya sütü", measure: .cup(density: 1.03)),
        "tofu": .init(name: "Tofu"),
        "tempeh": .init(name: "Tempeh"),
        "edamame": .init(name: "Edamame", note: Words("shelled", "ayıklanmış"), measure: .cup(density: 0.65)),
        "lentils": .init(name: "Yeşil mercimek", note: cooked, measure: .cup(density: 0.83)),
        "chickpeas": .init(name: "Nohut", note: cooked, measure: .cup(density: 0.68)),
        "black-beans": .init(name: "Siyah fasulye", note: cooked, measure: .cup(density: 0.72)),
        "oats": .init(name: "Yulaf ezmesi", measure: .cup(density: 0.375)),
        "white-rice": .init(name: "Pirinç", buy: 0.33, note: dry, measure: .cup(density: 0.83)),
        "brown-rice": .init(name: "Esmer pirinç", buy: 0.4, note: dry, measure: .cup(density: 0.79)),
        "bulgur": .init(name: "Bulgur", buy: 0.36, note: dry, measure: .cup(density: 0.58)),
        "pasta": .init(name: "Tam buğday makarna", buy: 0.43, note: dry),
        "bread": .init(name: "Tam buğday ekmeği", measure: .pieces(grams: 30, one: "slice", many: "slices", tr: "dilim")),
        "potatoes": .init(name: "Patates", measure: medium(170)),
        "sweet-potato": .init(name: "Tatlı patates", measure: medium(200)),
        "quinoa": .init(name: "Kinoa", buy: 0.33, note: dry, measure: .cup(density: 0.71)),
        "banana": .init(name: "Muz", measure: medium(120)),
        "apple": .init(name: "Elma", measure: medium(180)),
        "blueberries": .init(name: "Yaban mersini", measure: .cup(density: 0.62)),
        "strawberries": .init(name: "Çilek", measure: .pieces(grams: 15, one: "berry", many: "berries", tr: "adet")),
        "broccoli": .init(name: "Brokoli", measure: .pieces(grams: 300, one: "head", many: "heads", tr: "baş")),
        "spinach": .init(name: "Ispanak", measure: .handful(grams: 50)),
        "tomatoes": .init(name: "Domates", measure: medium(120)),
        "cucumber": .init(name: "Salatalık"),
        "green-beans": .init(name: "Taze fasulye", measure: .handful(grams: 75)),
        "peppers": .init(name: "Kırmızı biber", measure: medium(150)),
        "carrots": .init(name: "Havuç", measure: medium(60)),
        "asparagus": .init(name: "Kuşkonmaz", measure: .pieces(grams: 16, one: "spear", many: "spears", tr: "adet")),
        "olive-oil": .init(name: "Zeytinyağı", measure: .spoon(grams: 13.5)),
        "avocado": .init(name: "Avokado", measure: medium(150)),
        "almonds": .init(name: "Badem", measure: .pieces(grams: 1.2, one: "almond", many: "almonds", tr: "adet")),
        "walnuts": .init(name: "Ceviz içi", measure: .pieces(grams: 2, one: "half", many: "halves", tr: "yarım")),
        "peanut-butter": .init(name: "Fıstık ezmesi", measure: .spoon(grams: 16)),
        "pumpkin-seeds": .init(name: "Kabak çekirdeği içi", measure: .spoon(grams: 9))
    ]
}

extension Kitchen.Measure {
    /// "1½ cups", "yarım su bardağı", "2 medium", "1 tatlı kaşığı". Nil when the amount is too small to name.
    func text(_ grams: Double, _ language: Language) -> String? {
        let tr = language == .tr
        switch self {
        case let .pieces(each, one, many, trUnit, size):
            // Small things are counted whole; large ones can be a quarter or a half.
            let exact = grams / each
            let count = each < 30 ? Swift.max(exact.rounded(), 1) : exact < 0.375 ? 0.25 : exact < 0.75 ? 0.5 : (exact * 2).rounded() / 2
            if count < 1 {
                let part = Self.part(count, language)
                if size { return part }
                return tr ? "\(part) \(trUnit)" : (count == 0.5 ? "half a \(one)" : "\(part) \(one)")
            }
            return "\(Self.number(count, language)) \(tr ? trUnit : (count == 1 ? one : many))"
        case let .cup(density):
            let cups = Self.rounded(grams / density / (tr ? 200 : 240))
            guard cups >= 0.25 else { return nil }
            if tr { return "\(cups < 1 ? Self.part(cups, language) : Self.number(cups, language)) su bardağı" }
            return "\(Self.number(cups, language)) \(cups > 1 ? "cups" : "cup")"
        case let .spoon(each):
            let spoons = grams / each
            if spoons < 0.75 {
                let small = max((spoons * 3).rounded(), 1)
                return "\(Int(small)) \(tr ? "tatlı kaşığı" : (small == 1 ? "teaspoon" : "teaspoons"))"
            }
            let count = max((spoons * 2).rounded() / 2, 1)
            return "\(Self.number(count, language)) \(tr ? "yemek kaşığı" : (count == 1 ? "tablespoon" : "tablespoons"))"
        case let .handful(each):
            let count = max((grams / each).rounded(), 1)
            return "\(Int(count)) \(tr ? "avuç" : (count == 1 ? "handful" : "handfuls"))"
        case let .scoop(each):
            let scoops = Self.rounded(grams / each)
            guard scoops >= 0.25 else { return nil }
            if tr { return "\(scoops < 1 ? Self.part(scoops, language) : Self.number(scoops, language)) ölçek" }
            return scoops == 0.5 ? "half a scoop" : "\(Self.number(scoops, language)) \(scoops > 1 ? "scoops" : "scoop")"
        }
    }

    /// Quarters below one, halves above.
    private static func rounded(_ value: Double) -> Double {
        value < 1 ? min((value * 4).rounded() / 4, 1) : (value * 2).rounded() / 2
    }

    private static func part(_ value: Double, _ language: Language) -> String {
        switch (value, language) {
        case (0.25, .en): "a quarter"
        case (0.5, .en): "half"
        case (_, .en): "three quarters"
        case (0.25, .tr): "çeyrek"
        case (0.5, .tr): "yarım"
        default: "dörtte üç"
        }
    }

    /// "1", "1½" and "¾" in English; "1" and "1,5" in Turkish.
    private static func number(_ value: Double, _ language: Language) -> String {
        let whole = Int(value)
        let rest = value - Double(whole)
        if rest == 0 { return "\(whole)" }
        if language == .tr { return whole == 0 ? part(value, language) : "\(whole),5" }
        let fraction = rest == 0.25 ? "¼" : rest == 0.5 ? "½" : "¾"
        return whole == 0 ? fraction : "\(whole)\(fraction)"
    }
}
