import Foundation

/// A dish drawn from above, made from the foods it holds. Plain shapes in a square that runs
/// from -100 to 100, so the same drawing serves the recipe card at any size.
nonisolated struct PlateArt: Equatable {
    enum Vessel: Equatable { case plate, bowl, glass }

    struct Mark: Equatable {
        enum Shape: Equatable {
            case ellipse
            case rect(corner: Double)
            /// A stroke `w` long and `h` thick, bent sideways by `bend`.
            case curve(bend: Double)
        }

        var shape: Shape = .ellipse
        var x: Double
        var y: Double
        var w: Double
        var h: Double
        var angle: Double = 0
        var color: UInt32
        var opacity: Double = 1

        func grown(by scale: Double) -> Mark {
            var mark = self
            mark.x *= scale
            mark.y *= scale
            mark.w *= scale
            mark.h *= scale
            if case let .rect(corner) = shape { mark.shape = .rect(corner: corner * scale) }
            if case let .curve(bend) = shape { mark.shape = .curve(bend: bend * scale) }
            return mark
        }
    }

    /// A place on the plate for one food.
    struct Zone: Equatable {
        var x: Double
        var y: Double
        var rx: Double
        var ry: Double
    }

    var vessel: Vessel
    var marks: [Mark] = []

    init(dish key: String, foods: [String]) {
        var dice = Dice(key)
        let shown = foods.filter { Self.styles[$0] != nil }
        let first = shown.first ?? ""
        if key.contains("shake") {
            vessel = .glass
            marks.append(Mark(x: 0, y: 0, w: 124, h: 124, color: key.contains("soy") ? 0xDCC6A0 : 0xEAD9BC))
            marks.append(Mark(shape: .curve(bend: 26), x: -6, y: -8, w: 70, h: 7, angle: 20, color: 0xF6ECD8, opacity: 0.8))
            place(shown, in: Self.ring(shown.count, radius: 30, size: 22), dice: &dice)
        } else if first == "greek-yogurt" || first == "oats" || (first == "cottage-cheese" && !shown.contains("bread")) {
            vessel = .bowl
            base(first, dice: &dice)
            let tops = Array(shown.dropFirst())
            place(tops, in: Self.ring(tops.count, radius: 30, size: 25), dice: &dice)
        } else {
            vessel = .plate
            place(Self.ordered(shown), in: Self.zones[min(shown.count, 5)] ?? [], dice: &dice)
            marks = marks.map { $0.grown(by: 1.22) }
        }
    }

    // MARK: Layout

    private static let zones: [Int: [Zone]] = [
        1: [Zone(x: 0, y: 0, rx: 46, ry: 46)],
        2: [Zone(x: -32, y: 0, rx: 30, ry: 44), Zone(x: 34, y: 0, rx: 28, ry: 42)],
        3: [Zone(x: -34, y: -12, rx: 30, ry: 40), Zone(x: 36, y: -32, rx: 26, ry: 26), Zone(x: 14, y: 34, rx: 38, ry: 24)],
        4: [
            Zone(x: -32, y: -30, rx: 28, ry: 27), Zone(x: 34, y: -30, rx: 26, ry: 26),
            Zone(x: -32, y: 32, rx: 27, ry: 26), Zone(x: 34, y: 32, rx: 26, ry: 26)
        ],
        5: [
            Zone(x: -38, y: -32, rx: 24, ry: 23), Zone(x: 38, y: -32, rx: 23, ry: 23),
            Zone(x: -40, y: 30, rx: 23, ry: 23), Zone(x: 40, y: 30, rx: 23, ry: 23), Zone(x: 0, y: 2, rx: 21, ry: 21)
        ]
    ]

    /// With three foods the grain takes the wide left side, the greens the top and the main the front.
    private static func ordered(_ foods: [String]) -> [String] {
        guard foods.count == 3 else { return foods }
        return [foods[1], foods[2], foods[0]]
    }

    private static func ring(_ count: Int, radius: Double, size: Double) -> [Zone] {
        guard count > 1 else { return [Zone(x: 0, y: 0, rx: size * 1.2, ry: size * 1.2)] }
        return (0..<count).map { index in
            let turn = Double(index) / Double(count) * 2 * .pi - 2.2
            return Zone(x: cos(turn) * radius, y: sin(turn) * radius, rx: size, ry: size)
        }
    }

    private mutating func place(_ foods: [String], in zones: [Zone], dice: inout Dice) {
        for (food, zone) in zip(foods, zones) {
            guard let style = Self.styles[food] else { continue }
            draw(style, in: zone, dice: &dice)
        }
    }

    /// What fills a bowl before the toppings go on.
    private mutating func base(_ food: String, dice: inout Dice) {
        let whole = Zone(x: 0, y: 0, rx: 62, ry: 62)
        switch food {
        case "oats":
            marks.append(Mark(x: 0, y: 0, w: 124, h: 124, color: 0xD9C295))
            scatter(90, size: (4, 6), flat: 0.62, colors: [0xE8D6AE, 0xCDB483, 0xF0E2C0], in: whole, dice: &dice)
        case "cottage-cheese":
            marks.append(Mark(x: 0, y: 0, w: 124, h: 124, color: 0xEDE9DF))
            scatter(120, size: (6, 9), flat: 0.85, colors: [0xFFFFFF, 0xF6F3EC, 0xFBF9F4], in: whole, dice: &dice)
        default:
            marks.append(Mark(x: 0, y: 0, w: 124, h: 124, color: 0xF8F6F0))
            marks.append(Mark(shape: .curve(bend: 34), x: -4, y: -6, w: 84, h: 5, angle: 12, color: 0xE7E2D6))
            marks.append(Mark(shape: .curve(bend: -16), x: 4, y: 8, w: 40, h: 5, angle: 30, color: 0xE7E2D6))
        }
    }

    // MARK: Foods

    enum Style {
        case scatter(Int, size: (Double, Double), flat: Double, colors: [UInt32], bed: UInt32?)
        case fan(Int, edge: UInt32, middle: UInt32)
        case chunks(Int, color: UInt32, light: UInt32)
        case sticks(Int, length: Double, width: Double, bend: Double, colors: [UInt32], core: UInt32?, loose: Bool)
        case rounds(Int, radius: Double, outer: UInt32, inner: UInt32)
        case fillet(color: UInt32, line: UInt32)
        case florets
        case leaves
        case toast
        case dollop(color: UInt32, swirl: UInt32)
    }

    static let styles: [String: Style] = [
        "chicken": .fan(6, edge: 0xC8975C, middle: 0xEFD3A6),
        "turkey": .fan(6, edge: 0xB88455, middle: 0xE9CDA8),
        "beef": .fan(7, edge: 0x4F2C1F, middle: 0xBF5D57),
        "tempeh": .fan(5, edge: 0x94703F, middle: 0xD4B586),
        "ground-beef": .scatter(46, size: (6, 10), flat: 0.8, colors: [0x7A4A30, 0x8D5A3A, 0x6A3D27], bed: nil),
        "salmon": .fillet(color: 0xEC8468, line: 0xF6BDA8),
        "cod": .fillet(color: 0xF1E3BF, line: 0xD3B987),
        "tuna": .chunks(6, color: 0xD3A08B, light: 0xE9C3B2),
        "shrimp": .sticks(7, length: 20, width: 7.5, bend: 11, colors: [0xF08F78, 0xF4A58F], core: nil, loose: true),
        "eggs": .scatter(42, size: (9, 15), flat: 0.9, colors: [0xF4CF55, 0xF8DC78, 0xEEC344, 0xFBE69A], bed: nil),
        "greek-yogurt": .dollop(color: 0xF8F6F0, swirl: 0xE3DED2),
        "cottage-cheese": .scatter(40, size: (6, 10), flat: 0.9, colors: [0xFFFFFF, 0xF7F4EE, 0xFBF9F4], bed: 0xDDD8CC),
        "tofu": .chunks(6, color: 0xEFE2C2, light: 0xFBF4DF),
        "edamame": .scatter(26, size: (9, 11), flat: 0.62, colors: [0x7FB24F, 0x8FC25C, 0x6FA343], bed: nil),
        "lentils": .scatter(80, size: (4.4, 6), flat: 0.9, colors: [0x8A7A4A, 0x9C8A55, 0x76683E], bed: 0x7D6F44),
        "chickpeas": .scatter(24, size: (8.5, 10.5), flat: 0.92, colors: [0xE0C48A, 0xD4B477, 0xE8D09C], bed: nil),
        "black-beans": .scatter(28, size: (9, 11), flat: 0.62, colors: [0x2B2326, 0x3A2F33, 0x231C1F], bed: nil),
        "oats": .scatter(34, size: (6, 8), flat: 0.64, colors: [0xE3CFA3, 0xD4BD8C, 0xEEDDB8], bed: nil),
        "white-rice": .scatter(150, size: (6.6, 7.6), flat: 0.42, colors: [0xFBF9F1, 0xF3EFE2, 0xFFFDF6], bed: 0xE9E4D6),
        "brown-rice": .scatter(150, size: (6.6, 7.6), flat: 0.42, colors: [0xCDAE7E, 0xBF9D6B, 0xD9BE92], bed: 0xB6935F),
        "bulgur": .scatter(130, size: (3.2, 4.4), flat: 0.9, colors: [0xD9A95E, 0xC9954A, 0xE3BB78], bed: 0xC48F45),
        "quinoa": .scatter(130, size: (2.8, 4), flat: 0.95, colors: [0xEFE3C2, 0xE2D3AA, 0xF6EED6], bed: 0xDCCBA0),
        "pasta": .sticks(20, length: 17, width: 6.5, bend: 2, colors: [0xE2BF7A, 0xD6B06A, 0xEBCB8C], core: nil, loose: true),
        "bread": .toast,
        "potatoes": .chunks(6, color: 0xE2B955, light: 0xF4DC8C),
        "sweet-potato": .chunks(6, color: 0xDE7E38, light: 0xF0A565),
        "banana": .rounds(6, radius: 8.5, outer: 0xEBD98E, inner: 0xF9F0C4),
        "apple": .sticks(5, length: 28, width: 9, bend: 8, colors: [0xC93A2F], core: 0xF6EDCF, loose: false),
        "blueberries": .rounds(14, radius: 5, outer: 0x34427F, inner: 0x5566AA),
        "strawberries": .rounds(6, radius: 8, outer: 0xCF2F3C, inner: 0xF08088),
        "broccoli": .florets,
        "spinach": .leaves,
        "tomatoes": .rounds(4, radius: 11.5, outer: 0xC93A2F, inner: 0xE2594A),
        "cucumber": .rounds(6, radius: 9, outer: 0x4F8F45, inner: 0xCFE3A6),
        "green-beans": .sticks(10, length: 50, width: 4.6, bend: 5, colors: [0x4F8F45, 0x5C9E4F, 0x437D3B], core: nil, loose: false),
        "peppers": .sticks(10, length: 26, width: 5.5, bend: 7, colors: [0xD8382E, 0xE2594A, 0xF0A03A], core: nil, loose: true),
        "carrots": .rounds(9, radius: 6.5, outer: 0xE07A24, inner: 0xF3A552),
        "asparagus": .sticks(6, length: 54, width: 5, bend: 2, colors: [0x5C9E4F, 0x6FAE5A, 0x4F8F45], core: nil, loose: false),
        "avocado": .sticks(4, length: 30, width: 9, bend: 9, colors: [0x5D7F33], core: 0xD6E392, loose: false),
        "almonds": .scatter(9, size: (10, 12), flat: 0.6, colors: [0xA8713C, 0x96622F, 0xB67F48], bed: nil),
        "walnuts": .rounds(5, radius: 7, outer: 0xA8763C, inner: 0x8A5F2E),
        "pumpkin-seeds": .scatter(16, size: (7.5, 9), flat: 0.5, colors: [0x6D8C3F, 0x7D9C4C, 0x5F7D35], bed: nil),
        "peanut-butter": .dollop(color: 0x9A6A33, swirl: 0xBB8A4B)
    ]

    private mutating func draw(_ style: Style, in zone: Zone, dice: inout Dice) {
        switch style {
        case let .scatter(count, size, flat, colors, bed):
            if let bed { marks.append(Mark(x: zone.x, y: zone.y, w: zone.rx * 2, h: zone.ry * 2, color: bed)) }
            scatter(count, size: size, flat: flat, colors: colors, in: zone, dice: &dice)
        case let .fan(count, edge, middle): fan(count, edge: edge, middle: middle, in: zone, dice: &dice)
        case let .chunks(count, color, light): chunks(count, color: color, light: light, in: zone, dice: &dice)
        case let .sticks(count, length, width, bend, colors, core, loose):
            for index in 0..<count {
                let spot = loose ? Self.spot(index, of: count, in: zone, dice: &dice) : (x: zone.x, y: zone.y)
                let row = (Double(index) - Double(count - 1) / 2) * min(width * 1.15, zone.ry * 1.7 / Double(count))
                let reach = min(length, zone.rx * 2.1)
                var mark = Mark(
                    shape: .curve(bend: bend * dice.between(0.5, 1.2)), x: spot.x + (loose ? 0 : dice.between(-4, 4)),
                    y: spot.y + (loose ? 0 : row), w: reach * dice.between(0.85, 1), h: width,
                    angle: loose ? dice.between(0, 180) : dice.between(-24, -8), color: dice.pick(colors)
                )
                marks.append(mark)
                if let core {
                    mark.color = core
                    mark.h = width * 0.55
                    mark.w *= 0.86
                    marks.append(mark)
                }
            }
        case let .rounds(count, radius, outer, inner):
            for index in 0..<count {
                let spot = Self.spot(index, of: count, in: zone, dice: &dice, jitter: 1.5)
                let size = radius * 2 * dice.between(0.9, 1.08)
                marks.append(Mark(x: spot.x, y: spot.y, w: size, h: size, color: outer))
                marks.append(Mark(x: spot.x - size * 0.06, y: spot.y - size * 0.06, w: size * 0.68, h: size * 0.68, color: inner))
            }
        case let .fillet(color, line): fillet(color: color, line: line, in: zone)
        case .florets: florets(in: zone, dice: &dice)
        case .leaves: leaves(in: zone, dice: &dice)
        case .toast:
            let side = min(zone.rx, zone.ry) * 1.75
            marks.append(Mark(shape: .rect(corner: side * 0.2), x: zone.x, y: zone.y, w: side, h: side * 0.94, angle: -12, color: 0x8E5D2B))
            marks.append(Mark(shape: .rect(corner: side * 0.16), x: zone.x, y: zone.y, w: side - 7, h: side * 0.94 - 7, angle: -12, color: 0xCF9C5E))
            marks.append(Mark(x: zone.x, y: zone.y, w: side * 0.6, h: side * 0.55, angle: -12, color: 0xDDB077, opacity: 0.7))
        case let .dollop(color, swirl):
            let size = min(zone.rx, zone.ry) * 1.5
            marks.append(Mark(x: zone.x, y: zone.y, w: size + 3, h: size * 0.9 + 3, color: swirl))
            marks.append(Mark(x: zone.x, y: zone.y, w: size, h: size * 0.9, color: color))
            marks.append(Mark(shape: .curve(bend: size * 0.3), x: zone.x, y: zone.y, w: size * 0.55, h: 3, angle: 20, color: swirl))
        }
    }

    /// Points spread evenly over the zone, the way seeds sit in a sunflower.
    private static func spot(_ index: Int, of count: Int, in zone: Zone, dice: inout Dice, jitter: Double = 2.5) -> (x: Double, y: Double) {
        let reach = (Double(index) + 0.5) / Double(count)
        let turn = Double(index) * 2.399_963 + 0.6
        return (
            zone.x + cos(turn) * reach.squareRoot() * zone.rx * 0.86 + dice.between(-jitter, jitter),
            zone.y + sin(turn) * reach.squareRoot() * zone.ry * 0.86 + dice.between(-jitter, jitter)
        )
    }

    private mutating func scatter(_ count: Int, size: (Double, Double), flat: Double, colors: [UInt32], in zone: Zone, dice: inout Dice) {
        for index in 0..<count {
            let spot = Self.spot(index, of: count, in: zone, dice: &dice)
            let long = dice.between(size.0, size.1)
            marks.append(Mark(x: spot.x, y: spot.y, w: long, h: long * flat, angle: dice.between(0, 180), color: dice.pick(colors)))
        }
    }

    /// Slices of meat laid over each other.
    private mutating func fan(_ count: Int, edge: UInt32, middle: UInt32, in zone: Zone, dice: inout Dice) {
        let wide = zone.rx > zone.ry
        let step = (wide ? zone.rx : zone.ry) * 1.7 / Double(count)
        let long = (wide ? zone.ry : zone.rx) * 1.9
        for index in 0..<count {
            let shift = (Double(index) - Double(count - 1) / 2) * step
            let angle = (wide ? 62.0 : -24.0) + dice.between(-4, 4)
            let x = zone.x + (wide ? shift : shift * 0.3)
            let y = zone.y + (wide ? shift * 0.25 : shift)
            marks.append(Mark(shape: .rect(corner: step * 0.6), x: x, y: y, w: long, h: step * 1.45, angle: angle, color: edge))
            marks.append(Mark(shape: .rect(corner: step * 0.45), x: x, y: y, w: long - 5, h: step * 1.45 - 5, angle: angle, color: middle))
        }
    }

    private mutating func chunks(_ count: Int, color: UInt32, light: UInt32, in zone: Zone, dice: inout Dice) {
        let scale = min(zone.rx, zone.ry) / 26
        for index in 0..<count {
            let spot = Self.spot(index, of: count, in: zone, dice: &dice, jitter: 1)
            let angle = dice.between(0, 90)
            let w = dice.between(17, 22) * scale
            let h = dice.between(14, 18) * scale
            marks.append(Mark(shape: .rect(corner: 4.5 * scale), x: spot.x, y: spot.y, w: w, h: h, angle: angle, color: color))
            marks.append(Mark(shape: .rect(corner: 3 * scale), x: spot.x, y: spot.y, w: w * 0.6, h: h * 0.5, angle: angle, color: light, opacity: 0.7))
        }
    }

    private mutating func fillet(color: UInt32, line: UInt32, in zone: Zone) {
        let wide = zone.rx > zone.ry
        let long = max(zone.rx, zone.ry) * 1.9
        let short = min(zone.rx, zone.ry) * 1.35
        let angle = wide ? -10.0 : -62.0
        marks.append(Mark(shape: .rect(corner: short * 0.44), x: zone.x, y: zone.y, w: long + 3, h: short + 3, angle: angle, color: line))
        marks.append(Mark(shape: .rect(corner: short * 0.42), x: zone.x, y: zone.y, w: long, h: short, angle: angle, color: color))
        let turn = angle * .pi / 180
        for index in 0..<5 {
            let along = (Double(index) - 2) * long * 0.17
            marks.append(Mark(
                shape: .curve(bend: short * 0.16), x: zone.x + cos(turn) * along, y: zone.y + sin(turn) * along,
                w: short * 0.72, h: 1.6, angle: angle + 90, color: line
            ))
        }
    }

    private mutating func florets(in zone: Zone, dice: inout Dice) {
        let greens: [UInt32] = [0x3F7A34, 0x4F9040, 0x5FA34B, 0x356B2C]
        for index in 0..<5 {
            let spot = Self.spot(index, of: 5, in: zone, dice: &dice, jitter: 1)
            let size = dice.between(0.85, 1.1) * min(zone.rx, zone.ry) / 26
            marks.append(Mark(
                shape: .rect(corner: 2 * size), x: spot.x, y: spot.y + 7 * size, w: 5 * size, h: 13 * size,
                angle: dice.between(-25, 25), color: 0xA9C878
            ))
            for _ in 0..<11 {
                let turn = dice.between(0, 2 * .pi)
                let reach = dice.between(0, 8) * size
                let wide = dice.between(7.2, 11.2) * size
                marks.append(Mark(x: spot.x + cos(turn) * reach, y: spot.y - 3 * size + sin(turn) * reach * 0.8, w: wide, h: wide, color: dice.pick(greens)))
            }
            for _ in 0..<6 {
                let turn = dice.between(0, 2 * .pi)
                let reach = dice.between(0, 7) * size
                marks.append(Mark(
                    x: spot.x + cos(turn) * reach, y: spot.y - 4 * size + sin(turn) * reach * 0.8, w: 3.2 * size, h: 3.2 * size,
                    color: 0x7CBB5F, opacity: 0.8
                ))
            }
        }
    }

    private mutating func leaves(in zone: Zone, dice: inout Dice) {
        for index in 0..<10 {
            let spot = Self.spot(index, of: 10, in: zone, dice: &dice)
            let angle = dice.between(0, 180)
            let long = dice.between(17, 23) * min(zone.rx, zone.ry) / 26
            marks.append(Mark(x: spot.x, y: spot.y, w: long, h: long * 0.58, angle: angle, color: dice.pick([0x2F6B2E, 0x3A7A36, 0x28592A, 0x45873D])))
            marks.append(Mark(shape: .curve(bend: 1.5), x: spot.x, y: spot.y, w: long * 0.8, h: 1.1, angle: angle, color: 0x6FAE5A, opacity: 0.8))
        }
    }
}

/// The same dish gets the same drawing every time.
nonisolated struct Dice {
    private var state: UInt64

    init(_ text: String) {
        state = 1_469_598_103_934_665_603
        for byte in text.utf8 { state = (state ^ UInt64(byte)) &* 1_099_511_628_211 }
    }

    mutating func between(_ low: Double, _ high: Double) -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return low + (high - low) * Double(state >> 11) / Double(UInt64(1) << 53)
    }

    mutating func pick(_ colors: [UInt32]) -> UInt32 {
        colors[min(Int(between(0, Double(colors.count))), colors.count - 1)]
    }
}
