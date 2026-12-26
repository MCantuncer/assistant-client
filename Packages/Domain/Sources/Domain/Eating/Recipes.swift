import Foundation

// The dishes. Every text is written in English and in Turkish, not translated word for word.
// A step is a short name, the foods it uses, the heat and the time; a cue is added only where
// it prevents a mistake.

private typealias Step = MealIdea.Step

private func step(
    _ en: String, _ tr: String, _ uses: [String] = [], share: Double = 1, heat: MealIdea.Heat? = nil, minutes: Double? = nil,
    perSide: Bool = false, tags: [Words] = [], cue: Words? = nil
) -> Step {
    Step(title: Words(en, tr), uses: uses.map { .init(key: $0, share: share) }, heat: heat, seconds: minutes.map { Int($0 * 60) },
         perSide: perSide, tags: tags, cue: cue)
}

private enum Tools {
    static let none = Words("No cooking", "Pişirme yok")
    static let pan = Words("1 pan", "1 tava")
    static let pot = Words("1 pot", "1 tencere")
    static let both = Words("1 pan, 1 pot", "1 tava, 1 tencere")
    static let blender = Words("1 blender", "1 blender")
}

private enum Tag {
    static let twiceWater = Words("twice its volume of water", "hacminin 2 katı su")
    static let cubes = Words("2 cm pieces", "2 cm’lik parçalar")
    static let lemon = Words("lemon", "limon")
    static let patDry = Words("pat dry", "kâğıt havluyla kurula")
    static let saltPepper = Words("salt, pepper", "tuz, karabiber")
    static let garlic = Words("1 clove garlic", "1 diş sarımsak")
    static let sliced = Words("sliced", "dilimlenmiş")
}

private enum Shared {
    static func grain(_ key: String, _ en: String, _ tr: String, minutes: Double, rinse: Bool = true) -> Step {
        step("Cook the \(en)", "\(tr) pişir", [key], heat: .simmerCovered, minutes: minutes, tags: [Tag.twiceWater],
             cue: Words("\(rinse ? "Rinse it first. " : "")Leave the lid on after the heat is off.",
                        "\(rinse ? "Önce yıka. " : "")Ocağı kapatınca kapağını açmadan demlendir."))
    }

    static let pasta = step("Boil the pasta", "Makarnayı haşla", ["pasta"], heat: .boiling, minutes: 10,
                            cue: Words("Use the time on the packet. Keep a few spoons of the water.",
                                       "Paketteki süreye uy. Haşlama suyundan birkaç kaşık ayır."))
    static let broccoli = step("Steam the broccoli", "Brokoliyi buharda pişir", ["broccoli"], minutes: 4,
                               cue: Words("Stop when it turns bright green.", "Rengi canlı yeşile dönünce al."))
}

extension Recipe {
    static let breakfasts: [Recipe] = [
        Recipe(
            key: "eggs-cottage-toast",
            title: Words("Scrambled eggs and cottage cheese on toast", "Kızarmış ekmek üstünde lorlu çırpılmış yumurta"),
            main: Part("eggs", 100, 150), side: Part("cottage-cheese", 80, 250), carb: Part("bread", 30, 90),
            produce: Part("tomatoes", 100, 100), fat: Part("avocado", 30, 80),
            minutes: 10, tools: Tools.pan, pantry: Words("Salt, black pepper, chili flakes", "tuz, karabiber, pul biber"),
            steps: [
                step("Toast and slice", "Kızart ve dilimle", ["bread", "tomatoes", "avocado"]),
                step("Scramble the eggs", "Yumurtayı çırpıp pişir", ["eggs"], heat: .mediumLow, minutes: 2,
                     cue: Words("Stir slowly. Stop while they still look glossy.", "Yavaşça karıştır. Hâlâ parlakken ocaktan al.")),
                step("Fold in half the cheese", "Lorun yarısını ekle", ["cottage-cheese"], share: 0.5, heat: .off),
                step("Plate", "Tabağa al", tags: [Words("eggs and avocado on the toast", "yumurta ve avokado ekmeğin üstüne"),
                                                 Words("the rest beside it", "kalanı yanına")])
            ]
        ),
        Recipe(
            key: "yogurt-oats-blueberries",
            title: Words("Yogurt bowl with oats, blueberries and almonds", "Yulaflı, yaban mersinli ve bademli yoğurt"),
            main: Part("greek-yogurt", 120, 400), carb: Part("oats", 20, 90), produce: Part("blueberries", 100, 100), fat: Part("almonds", 10, 40),
            minutes: 5, tools: Tools.none, pantry: Words("Cinnamon, if you like", "istersen tarçın"),
            steps: [
                step("Stir in the oats", "Yulafı yoğurda karıştır", ["greek-yogurt", "oats"], minutes: 2,
                     cue: Words("Two minutes soften the oats.", "İki dakika bekleyince yulaf yumuşar.")),
                step("Top", "Üstünü süsle", ["blueberries", "almonds"], tags: [Words("almonds roughly chopped", "bademler iri doğranmış")])
            ]
        ),
        Recipe(
            key: "cottage-toast-eggs",
            title: Words("Cottage cheese toast with boiled eggs", "Lor peynirli kızarmış ekmek ve haşlanmış yumurta"),
            main: Part("cottage-cheese", 90, 300), side: Part("eggs", 50, 150), carb: Part("bread", 30, 90),
            produce: Part("cucumber", 100, 100), fat: Part("walnuts", 10, 30),
            minutes: 12, tools: Tools.pot, pantry: Words("Salt, black pepper, dried mint", "tuz, karabiber, kuru nane"),
            steps: [
                step("Boil the eggs", "Yumurtaları haşla", ["eggs"], heat: .boiling, minutes: 8,
                     cue: Words("Eight minutes give a firm yolk. Cool under cold water, then peel.",
                                "Sekiz dakikada sarısı katı olur. Soğuk suda soğut, sonra soy.")),
                step("Toast and slice", "Kızart ve dilimle", ["bread", "cucumber"]),
                step("Build the toast", "Ekmeği hazırla", ["cottage-cheese", "walnuts"],
                     tags: [Words("eggs halved beside it", "yumurtalar ikiye bölünmüş, yanında")])
            ]
        ),
        Recipe(
            key: "tofu-scramble-toast", plant: true,
            title: Words("Tofu scramble on toast with spinach and avocado", "Kızarmış ekmek üstünde ıspanaklı tofu ve avokado"),
            main: Part("tofu", 100, 300), carb: Part("bread", 30, 120), produce: Part("spinach", 100, 100), fat: Part("avocado", 30, 80),
            minutes: 10, tools: Tools.pan, pantry: Words("Salt, black pepper, turmeric", "tuz, karabiber, zerdeçal"),
            steps: [
                step("Toast and crumble", "Kızart ve ufala", ["bread", "tofu"], tags: [Tag.patDry]),
                step("Cook the tofu", "Tofuyu pişir", heat: .mediumHigh, minutes: 4,
                     tags: [Words("salt, pepper, a pinch of turmeric", "tuz, karabiber, bir tutam zerdeçal")]),
                step("Wilt the spinach", "Ispanağı söndür", ["spinach"], minutes: 1),
                step("Plate", "Tabağa al", ["avocado"], tags: [Tag.sliced])
            ]
        ),
        Recipe(
            key: "protein-oats-banana", plant: true,
            title: Words("Protein oats with banana and peanut butter", "Muzlu ve fıstık ezmeli proteinli yulaf"),
            main: Part("soy-protein", 15, 50), carb: Part("oats", 30, 100), produce: Part("banana", 100, 100), fat: Part("peanut-butter", 10, 30),
            minutes: 7, tools: Tools.pot, pantry: Words("Cinnamon, a pinch of salt", "tarçın, bir tutam tuz"),
            steps: [
                step("Simmer the oats", "Yulafı pişir", ["oats"], heat: .low, minutes: 4, tags: [Tag.twiceWater]),
                step("Stir in the protein", "Protein tozunu ekle", ["soy-protein"], heat: .off,
                     cue: Words("Mix the powder with a splash of water first, so it stays smooth.", "Tozu önce biraz suyla karıştır ki topaklanmasın.")),
                step("Top", "Üstünü süsle", ["banana", "peanut-butter"], tags: [Tag.sliced])
            ]
        )
    ]

    static let lunches: [Recipe] = [
        Recipe(
            key: "chicken-rice-broccoli",
            title: Words("Chicken, rice and broccoli", "Tavuk, pilav ve brokoli"),
            main: Part("chicken", 80, 300), carb: Part("white-rice", 80, 350), produce: Part("broccoli", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, paprika, lemon", "tuz, karabiber, toz kırmızı biber, limon"),
            steps: [
                Shared.grain("white-rice", "rice", "Pilavı", minutes: 12),
                step("Season the chicken", "Tavuğu hazırla", ["chicken"], tags: [Words("flatten evenly", "eşit kalınlıkta incelt"),
                                                                             Words("salt, pepper, paprika", "tuz, karabiber, toz kırmızı biber")]),
                step("Sear the chicken", "Tavuğu pişir", ["olive-oil"], heat: .mediumHigh, minutes: 5.5, perSide: true,
                     cue: Words("Done when white all the way through. Rest 3 minutes, then slice.",
                                "İçi tamamen beyazlaşınca hazır. 3 dakika dinlendir, sonra dilimle.")),
                Shared.broccoli
            ]
        ),
        Recipe(
            key: "tuna-pasta-tomatoes",
            title: Words("Tuna pasta with tomatoes", "Ton balıklı ve domatesli makarna"),
            main: Part("tuna", 60, 250), carb: Part("pasta", 80, 350), produce: Part("tomatoes", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 15, tools: Tools.pot, pantry: Words("Salt, black pepper, garlic, dried oregano", "tuz, karabiber, sarımsak, kekik"),
            steps: [
                Shared.pasta,
                step("Chop", "Doğra", ["tomatoes"], tags: [Tag.garlic]),
                step("Cook the tomatoes", "Domatesi pişir", ["olive-oil"], heat: .medium, minutes: 2, tags: [Words("in the empty pot", "boşalan tencerede")]),
                step("Toss together", "Hepsini karıştır", ["tuna"], tags: [Words("pasta water", "haşlama suyu"), Words("pepper, oregano", "karabiber, kekik")])
            ]
        ),
        Recipe(
            key: "turkey-bulgur-peppers",
            title: Words("Turkey with bulgur and peppers", "Hindi, bulgur pilavı ve biber"),
            main: Part("turkey", 80, 300), carb: Part("bulgur", 80, 350), produce: Part("peppers", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, cumin, lemon", "tuz, karabiber, kimyon, limon"),
            steps: [
                Shared.grain("bulgur", "bulgur", "Bulguru", minutes: 10, rinse: false),
                step("Cut into strips", "Şeritler hâlinde kes", ["turkey", "peppers"], tags: [Words("salt, pepper, cumin", "tuz, karabiber, kimyon")]),
                step("Cook the turkey", "Hindiyi pişir", ["olive-oil"], heat: .mediumHigh, minutes: 5),
                step("Add the peppers", "Biberi ekle",
                     minutes: 4, cue: Words("Done when the turkey is white all the way through.", "Hindinin içi tamamen beyazlaşınca hazır."))
            ]
        ),
        Recipe(
            key: "lentils-bulgur-yogurt",
            title: Words("Lentils and bulgur with yogurt", "Yoğurtlu mercimek ve bulgur pilavı"),
            main: Part("lentils", 80, 250), side: Part("greek-yogurt", 80, 250), carb: Part("bulgur", 60, 300),
            produce: Part("tomatoes", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 15, tools: Tools.both, pantry: Words("Salt, cumin, chili flakes, dried mint", "tuz, kimyon, pul biber, kuru nane"),
            steps: [
                Shared.grain("bulgur", "bulgur", "Bulguru", minutes: 10, rinse: false),
                step("Cook the tomatoes", "Domatesi pişir", ["tomatoes", "olive-oil"], heat: .medium, minutes: 3,
                     tags: [Words("cumin, chili flakes", "kimyon, pul biber")]),
                step("Warm the lentils", "Mercimeği ısıt", ["lentils"], minutes: 2),
                step("Top with yogurt", "Üstüne yoğurt ekle", ["greek-yogurt"], tags: [Words("dried mint", "kuru nane")])
            ]
        ),
        Recipe(
            key: "chickpea-cottage-quinoa",
            title: Words("Chickpea and cottage cheese bowl with quinoa", "Nohutlu ve lorlu kinoa kâsesi"),
            main: Part("chickpeas", 60, 200), side: Part("cottage-cheese", 80, 300), carb: Part("quinoa", 60, 300),
            produce: Part("cucumber", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 20, tools: Tools.pot, pantry: Words("Salt, black pepper, lemon, parsley", "tuz, karabiber, limon, maydanoz"),
            steps: [
                Shared.grain("quinoa", "quinoa", "Kinoayı", minutes: 15),
                step("Dice and drain", "Doğra ve süz", ["cucumber", "chickpeas"]),
                step("Toss", "Karıştır", ["olive-oil"], tags: [Words("lemon, salt, pepper", "limon, tuz, karabiber")]),
                step("Top with the cheese", "Üstüne loru ekle", ["cottage-cheese"], tags: [Words("parsley", "maydanoz")])
            ]
        ),
        Recipe(
            key: "tempeh-rice-broccoli", plant: true,
            title: Words("Tempeh with brown rice and broccoli", "Tempeh, esmer pirinç pilavı ve brokoli"),
            main: Part("tempeh", 60, 250), carb: Part("brown-rice", 80, 350), produce: Part("broccoli", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 35, tools: Tools.both, pantry: Words("Salt, soy sauce, garlic", "tuz, soya sosu, sarımsak"),
            steps: [
                Shared.grain("brown-rice", "rice", "Pilavı", minutes: 25),
                step("Slice the tempeh", "Tempehi dilimle", ["tempeh"], tags: [Words("1 cm slices", "1 cm’lik dilimler")]),
                step("Brown the tempeh", "Tempehi kızart", ["olive-oil"], heat: .medium, minutes: 3, perSide: true,
                     tags: [Words("garlic and soy sauce at the end", "sonda sarımsak ve soya sosu")]),
                Shared.broccoli
            ]
        ),
        Recipe(
            key: "lentil-quinoa-edamame", plant: true,
            title: Words("Lentil and quinoa bowl with edamame", "Mercimekli ve edamameli kinoa kâsesi"),
            main: Part("lentils", 80, 300), side: Part("edamame", 50, 150), carb: Part("quinoa", 60, 300),
            produce: Part("carrots", 100, 100), fat: Part("olive-oil", 5, 25),
            minutes: 20, tools: Tools.pot, pantry: Words("Salt, black pepper, lemon, cumin", "tuz, karabiber, limon, kimyon"),
            steps: [
                Shared.grain("quinoa", "quinoa", "Kinoayı", minutes: 15),
                step("Add the edamame", "Edamameyi ekle", ["edamame"], tags: [Words("for the last 3 minutes", "son 3 dakikada")]),
                step("Grate and drain", "Rendele ve süz", ["carrots", "lentils"]),
                step("Toss", "Karıştır", ["olive-oil"], tags: [Words("lemon, cumin, salt, pepper", "limon, kimyon, tuz, karabiber")])
            ]
        )
    ]

    static let dinners: [Recipe] = [
        Recipe(
            key: "salmon-potatoes-asparagus",
            title: Words("Salmon with potatoes and asparagus", "Somon, patates ve kuşkonmaz"),
            main: Part("salmon", 80, 250), carb: Part("potatoes", 100, 400), produce: Part("asparagus", 150, 150), fat: Part("olive-oil", 5, 15),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, lemon", "tuz, karabiber, limon"),
            steps: [
                step("Boil the potatoes", "Patatesi haşla", ["potatoes", "asparagus"], heat: .boiling, minutes: 14, tags: [Tag.cubes],
                     cue: Words("Add the asparagus for the last 3 minutes.", "Son 3 dakikada kuşkonmazı ekle.")),
                step("Season the salmon", "Somonu hazırla", ["salmon"], tags: [Tag.patDry, Tag.saltPepper]),
                step("Sear skin side down", "Derili tarafından pişir", ["olive-oil"], heat: .mediumHigh, minutes: 4),
                step("Turn and finish", "Çevir ve bitir", minutes: 3, tags: [Tag.lemon])
            ]
        ),
        Recipe(
            key: "steak-potatoes-green-beans",
            title: Words("Steak, potatoes and green beans", "Biftek, patates ve taze fasulye"),
            main: Part("beef", 80, 250), carb: Part("potatoes", 100, 400), produce: Part("green-beans", 150, 150), fat: Part("olive-oil", 5, 15),
            minutes: 30, tools: Tools.both, pantry: Words("Salt, black pepper", "tuz, karabiber"),
            steps: [
                step("Boil the potatoes", "Patatesi haşla", ["potatoes", "green-beans"], heat: .boiling, minutes: 15, tags: [Tag.cubes],
                     cue: Words("Add the beans for the last 4 minutes.", "Son 4 dakikada fasulyeyi ekle.")),
                step("Sear the steak", "Bifteği mühürle", ["beef", "olive-oil"], heat: .veryHot, minutes: 2.5, perSide: true,
                     tags: [Tag.patDry], cue: Words("This gives medium-rare for a 2 cm steak.", "2 cm’lik biftek için orta-az pişmiş olur.")),
                step("Rest the steak", "Bifteği dinlendir", minutes: 5, tags: [Words("toss the vegetables in the pan", "sebzeleri tavada çevir")]),
                step("Slice and serve", "Dilimle ve servis et", tags: [Words("across the grain", "liflerine dik")])
            ]
        ),
        Recipe(
            key: "white-fish-rice-spinach",
            title: Words("White fish with rice and spinach", "Beyaz balık, pilav ve ıspanak"),
            main: Part("cod", 80, 300), carb: Part("white-rice", 80, 350), produce: Part("spinach", 100, 100), fat: Part("olive-oil", 5, 25),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, garlic, lemon", "tuz, karabiber, sarımsak, limon"),
            steps: [
                Shared.grain("white-rice", "rice", "Pilavı", minutes: 12),
                step("Cook the fish", "Balığı pişir", ["cod", "olive-oil"], heat: .mediumHigh, minutes: 3, perSide: true,
                     tags: [Tag.patDry, Tag.saltPepper], cue: Words("Done when it flakes easily.", "Kolayca ayrılınca hazır.")),
                step("Wilt the spinach", "Ispanağı söndür", ["spinach"], minutes: 1.5, tags: [Words("same pan", "aynı tavada"), Tag.garlic]),
                step("Serve", "Servis et", tags: [Tag.lemon])
            ]
        ),
        Recipe(
            key: "tofu-rice-peppers-edamame", plant: true,
            title: Words("Tofu with brown rice, peppers and edamame", "Tofu, esmer pirinç pilavı, biber ve edamame"),
            main: Part("tofu", 100, 300), side: Part("edamame", 50, 150), carb: Part("brown-rice", 80, 350),
            produce: Part("peppers", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 35, tools: Tools.both, pantry: Words("Salt, soy sauce, garlic, ginger", "tuz, soya sosu, sarımsak, zencefil"),
            steps: [
                Shared.grain("brown-rice", "rice", "Pilavı", minutes: 25),
                step("Cube and slice", "Küp küp kes ve dilimle", ["tofu", "peppers"], tags: [Tag.patDry]),
                step("Brown the tofu", "Tofuyu kızart", ["olive-oil"], heat: .mediumHigh, minutes: 6),
                step("Add the rest", "Kalanları ekle", ["edamame"], minutes: 4, tags: [Words("garlic, ginger, soy sauce", "sarımsak, zencefil, soya sosu")])
            ]
        ),
        Recipe(
            key: "beef-tomato-pasta",
            title: Words("Beef and tomato pasta", "Kıymalı ve domatesli makarna"),
            main: Part("ground-beef", 80, 250), carb: Part("pasta", 80, 350), produce: Part("tomatoes", 200, 200), fat: Part("olive-oil", 5, 15),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, garlic, dried oregano", "tuz, karabiber, sarımsak, kekik"),
            steps: [
                Shared.pasta,
                step("Brown the beef", "Kıymayı kavur", ["ground-beef", "olive-oil"], heat: .mediumHigh, minutes: 5),
                step("Simmer the sauce", "Sosu pişir", ["tomatoes"], heat: .low, minutes: 8,
                     tags: [Tag.garlic, Words("salt, pepper, oregano", "tuz, karabiber, kekik")]),
                step("Stir in the pasta", "Makarnayı sosa ekle")
            ]
        ),
        Recipe(
            key: "shrimp-quinoa-peppers",
            title: Words("Shrimp with quinoa, peppers and avocado", "Karides, kinoa, biber ve avokado"),
            main: Part("shrimp", 80, 300), carb: Part("quinoa", 60, 300), produce: Part("peppers", 150, 150), fat: Part("avocado", 30, 100),
            minutes: 20, tools: Tools.both, pantry: Words("Salt, chili flakes, garlic, lemon", "tuz, pul biber, sarımsak, limon"),
            steps: [
                Shared.grain("quinoa", "quinoa", "Kinoayı", minutes: 15),
                step("Cook the peppers", "Biberi pişir", ["peppers"], heat: .mediumHigh, minutes: 3, tags: [Tag.sliced]),
                step("Add the shrimp", "Karidesi ekle", ["shrimp"], minutes: 2, perSide: true, tags: [Tag.garlic, Words("chili flakes", "pul biber")],
                     cue: Words("Done when the shrimp turn pink.", "Karidesler pembeleşince hazır.")),
                step("Serve", "Servis et", ["avocado"], tags: [Tag.sliced, Tag.lemon])
            ]
        ),
        Recipe(
            key: "chicken-sweet-potato-green-beans",
            title: Words("Chicken with sweet potato and green beans", "Tavuk, tatlı patates ve taze fasulye"),
            main: Part("chicken", 80, 300), carb: Part("sweet-potato", 100, 400), produce: Part("green-beans", 150, 150), fat: Part("olive-oil", 5, 25),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, black pepper, thyme, lemon", "tuz, karabiber, kekik, limon"),
            steps: [
                step("Boil the sweet potato", "Tatlı patatesi haşla", ["sweet-potato", "green-beans"], heat: .boiling, minutes: 11, tags: [Tag.cubes],
                     cue: Words("Add the beans for the last 4 minutes.", "Son 4 dakikada fasulyeyi ekle.")),
                step("Season the chicken", "Tavuğu hazırla", ["chicken"], tags: [Words("flatten evenly", "eşit kalınlıkta incelt"),
                                                                             Words("salt, pepper, thyme", "tuz, karabiber, kekik")]),
                step("Sear the chicken", "Tavuğu pişir", ["olive-oil"], heat: .mediumHigh, minutes: 5.5, perSide: true,
                     cue: Words("Done when white all the way through. Rest 3 minutes.", "İçi tamamen beyazlaşınca hazır. 3 dakika dinlendir.")),
                step("Serve", "Servis et", tags: [Tag.lemon])
            ]
        ),
        Recipe(
            key: "black-beans-sweet-potato-tofu", plant: true,
            title: Words("Black beans and sweet potato with tofu", "Siyah fasulye, tatlı patates ve tofu"),
            main: Part("black-beans", 80, 250), side: Part("tofu", 80, 250), carb: Part("sweet-potato", 100, 400),
            produce: Part("spinach", 100, 100), fat: Part("avocado", 30, 100),
            minutes: 25, tools: Tools.both, pantry: Words("Salt, cumin, chili flakes, lemon", "tuz, kimyon, pul biber, limon"),
            steps: [
                step("Boil the sweet potato", "Tatlı patatesi haşla", ["sweet-potato"], heat: .boiling, minutes: 11, tags: [Tag.cubes]),
                step("Brown the tofu", "Tofuyu kızart", ["tofu"], heat: .mediumHigh, minutes: 5, tags: [Words("cubed", "küp küp")]),
                step("Add beans and spinach", "Fasulye ve ıspanağı ekle", ["black-beans", "spinach"], minutes: 2,
                     tags: [Words("cumin, chili flakes", "kimyon, pul biber")]),
                step("Serve", "Servis et", ["avocado"], tags: [Tag.sliced, Tag.lemon])
            ]
        )
    ]

    static let snacks: [Recipe] = [
        Recipe(
            key: "yogurt-strawberries-walnuts",
            title: Words("Yogurt, strawberries and walnuts", "Çilekli ve cevizli süzme yoğurt"),
            main: Part("greek-yogurt", 100, 400), produce: Part("strawberries", 100, 100), fat: Part("walnuts", 10, 40),
            minutes: 3, tools: Tools.none, pantry: Words("Cinnamon, if you like", "istersen tarçın"),
            steps: [
                step("Fill the bowl", "Kâseyi doldur", ["greek-yogurt", "strawberries"], tags: [Tag.sliced]),
                step("Top", "Üstünü süsle", ["walnuts"], tags: [Words("crushed", "kırılmış")])
            ]
        ),
        Recipe(
            key: "whey-shake-banana-oats",
            title: Words("Banana and oat protein shake with almonds", "Muzlu ve yulaflı protein içeceği, yanında badem"),
            main: Part("whey", 10, 45), carb: Part("oats", 10, 80), produce: Part("banana", 100, 100), fat: Part("almonds", 5, 30),
            minutes: 3, tools: Tools.blender, pantry: Words("Ice, cinnamon if you like", "buz, istersen tarçın"),
            steps: [
                step("Blend until smooth", "Pürüzsüz olana kadar karıştır", ["whey", "oats", "banana"], tags: [Words("300 ml cold water", "300 ml soğuk su")]),
                step("Almonds on the side", "Bademi yanında ye", ["almonds"])
            ]
        ),
        Recipe(
            key: "cottage-apple-walnuts",
            title: Words("Cottage cheese with apple and walnuts", "Elmalı ve cevizli lor"),
            main: Part("cottage-cheese", 100, 350), produce: Part("apple", 100, 100), fat: Part("walnuts", 10, 40),
            minutes: 3, tools: Tools.none, pantry: Words("Cinnamon", "tarçın"),
            steps: [
                step("Fill the bowl", "Kâseyi doldur", ["cottage-cheese", "apple"], tags: [Words("diced", "küp küp")]),
                step("Top", "Üstünü süsle", ["walnuts"], tags: [Words("crushed", "kırılmış")])
            ]
        ),
        Recipe(
            key: "edamame-apple-seeds", plant: true,
            title: Words("Edamame with apple and pumpkin seeds", "Edamame, elma ve kabak çekirdeği"),
            main: Part("edamame", 60, 250), produce: Part("apple", 100, 100), fat: Part("pumpkin-seeds", 10, 40),
            minutes: 6, tools: Tools.pot, pantry: Words("Coarse salt", "iri tuz"),
            steps: [
                step("Boil the edamame", "Edamameyi haşla", ["edamame"], heat: .boiling, minutes: 4, tags: [Words("coarse salt after", "sonra iri tuz")]),
                step("Serve", "Servis et", ["apple", "pumpkin-seeds"], tags: [Tag.sliced])
            ]
        ),
        Recipe(
            key: "chickpeas-carrots-seeds", plant: true,
            title: Words("Spiced chickpeas with carrots and pumpkin seeds", "Baharatlı nohut, havuç ve kabak çekirdeği"),
            main: Part("chickpeas", 60, 120), produce: Part("carrots", 100, 100), fat: Part("pumpkin-seeds", 10, 40),
            minutes: 6, tools: Tools.pan, pantry: Words("Salt, cumin, paprika", "tuz, kimyon, toz kırmızı biber"),
            steps: [
                step("Toast the chickpeas", "Nohutu tavada çevir", ["chickpeas"], heat: .medium, minutes: 4,
                     tags: [Words("cumin, paprika, salt", "kimyon, toz kırmızı biber, tuz")]),
                step("Serve", "Servis et", ["carrots", "pumpkin-seeds"], tags: [Words("carrots cut into sticks", "havuç çubuk çubuk")])
            ]
        ),
        Recipe(
            key: "soy-shake-banana-peanut", plant: true,
            title: Words("Banana and peanut butter soy shake", "Muzlu ve fıstık ezmeli soya proteini içeceği"),
            main: Part("soy-protein", 10, 45), carb: Part("oats", 10, 80), produce: Part("banana", 100, 100), fat: Part("peanut-butter", 5, 30),
            minutes: 3, tools: Tools.blender, pantry: Words("Ice", "buz"),
            steps: [
                step("Blend until smooth", "Pürüzsüz olana kadar karıştır", ["soy-protein", "oats", "banana", "peanut-butter"],
                     tags: [Words("300 ml cold water", "300 ml soğuk su")])
            ]
        )
    ]
}
