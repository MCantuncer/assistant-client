import Foundation

/// What a number pad shows and stores while a body number is typed. Stores metric values.
public struct NumberEntry: Equatable, Sendable {
    public enum Unit: String, CaseIterable, Sendable {
        case kg, lb, cm, ft

        public static let weight: [Unit] = [.kg, .lb]
        public static let height: [Unit] = [.cm, .ft]
    }

    public static let poundsPerKg = 2.204_622_6
    static let cmPerInch = 2.54

    public private(set) var unit: Unit
    /// Typed characters; empty until the first key, when the old value is still shown.
    public private(set) var typed = ""
    private var original: Double?

    public init(value: Double?, unit: Unit) {
        self.original = value
        self.unit = unit
    }

    public var isUntouched: Bool { typed.isEmpty }
    public var allowsPoint: Bool { unit == .kg || unit == .lb }

    /// Kilograms or centimetres, or nil when nothing sensible is typed.
    public var value: Double? {
        if typed.isEmpty { return original }
        switch unit {
        case .kg: return Double(typed)
        case .lb: return Double(typed).map { $0 / Self.poundsPerKg }
        case .cm: return Double(typed)
        case .ft:
            // The first digit is feet, the rest inches: "511" is 5′11″.
            guard let feet = typed.first.flatMap({ Int(String($0)) }) else { return nil }
            let inches = Int(typed.dropFirst()) ?? 0
            return inches < 12 ? (Double(feet * 12 + inches) * Self.cmPerInch) : nil
        }
    }

    public var text: String {
        if typed.isEmpty { return original.map { Self.text($0, unit: unit) } ?? "–" }
        guard unit == .ft else { return typed }
        let inches = typed.dropFirst()
        return "\(typed.prefix(1))′" + (inches.isEmpty ? "" : "\(inches)″")
    }

    public mutating func type(digit: Int) {
        let next = typed == "0" ? "\(digit)" : typed + "\(digit)"
        if let point = next.firstIndex(of: "."), next.distance(from: point, to: next.endIndex) > 2 { return }
        if !next.contains("."), next.count > 3 { return }
        typed = next
    }

    public mutating func typePoint() {
        guard allowsPoint, !typed.isEmpty, !typed.contains(".") else { return }
        typed += "."
    }

    public mutating func delete() {
        if typed.isEmpty {
            original = nil
        } else {
            typed.removeLast()
            if typed.isEmpty { original = nil }
        }
    }

    /// Keeps the value and shows it in the other unit.
    public mutating func change(to unit: Unit) {
        original = value
        typed = ""
        self.unit = unit
    }

    public static func text(_ value: Double, unit: Unit) -> String {
        switch unit {
        case .kg: return value.formatted(.number.precision(.fractionLength(1)).grouping(.never))
        case .lb: return (value * poundsPerKg).formatted(.number.precision(.fractionLength(1)).grouping(.never))
        case .cm: return "\(Int(value.rounded()))"
        case .ft:
            let inches = Int((value / cmPerInch).rounded())
            return "\(inches / 12)′\(inches % 12)″"
        }
    }
}
