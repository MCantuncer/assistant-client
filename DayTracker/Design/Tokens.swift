import SwiftUI
import UIKit

// Design tokens from the Day tracker design system (tokens.json v5).
// Neutral first; one signature color family. Swap `ColorFamily.current`
// to change the hue without touching any screen.

nonisolated extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    static func themed(dark: UIColor, light: UIColor) -> UIColor {
        UIColor { traits in traits.userInterfaceStyle == .light ? light : dark }
    }
}

nonisolated extension Color {
    static func themed(dark: UInt32, light: UInt32) -> Color {
        Color(uiColor: .themed(dark: UIColor(hex: dark), light: UIColor(hex: light)))
    }

    static func themed(darkWhite: CGFloat, darkAlpha: CGFloat, lightWhite: CGFloat, lightAlpha: CGFloat) -> Color {
        Color(uiColor: .themed(
            dark: UIColor(white: darkWhite, alpha: darkAlpha),
            light: UIColor(white: lightWhite, alpha: lightAlpha)
        ))
    }
}

/// One signature family: accent and four neighboring steps.
nonisolated struct ColorFamily: Sendable {
    struct Step: Sendable { let dark: UInt32; let light: UInt32 }
    let accent: Step
    let train: Step
    let eat: Step
    let work: Step
    let water: Step

    /// Volt: lime to aqua. Picked by Can on 22 Dec 2026 as the starting point.
    static let volt = ColorFamily(
        accent: Step(dark: 0xB4F24E, light: 0x4D7002),
        train: Step(dark: 0x6AF37B, light: 0x027824),
        eat: Step(dark: 0x47EDBF, light: 0x04755B),
        work: Step(dark: 0x3AE0E8, light: 0x057176),
        water: Step(dark: 0x5ACDF9, light: 0x006E8D)
    )

    /// The family the whole app uses. Change this one line to try another.
    static let current = ColorFamily.volt
}

nonisolated enum Area: String, Codable, CaseIterable, Identifiable, Sendable {
    case train, eat, work
    var id: String { rawValue }

    var title: String {
        switch self {
        case .train: "Train"
        case .eat: "Eat"
        case .work: "Work"
        }
    }

    var symbol: String {
        switch self {
        case .train: "dumbbell.fill"
        case .eat: "fork.knife"
        case .work: "laptopcomputer"
        }
    }

    var color: Color {
        switch self {
        case .train: Theme.train
        case .eat: Theme.eat
        case .work: Theme.work
        }
    }

    /// End stop of the ring gradient: the next step of the family.
    var colorEnd: Color {
        switch self {
        case .train: Theme.eat
        case .eat: Theme.work
        case .work: Theme.water
        }
    }
}

nonisolated enum Theme {
    private static let f = ColorFamily.current
    private static func step(_ s: ColorFamily.Step) -> Color { .themed(dark: s.dark, light: s.light) }

    // Neutrals
    static let bg = Color.themed(dark: 0x0C0C0E, light: 0xF4F4F6)
    static let surface = Color.themed(dark: 0x161619, light: 0xFFFFFF)
    static let fill = Color.themed(dark: 0x222226, light: 0xE9E9EE)
    static let line = Color.themed(dark: 0x2C2C31, light: 0xD6D6DC)
    static let ink = Color.themed(dark: 0xF3F3F5, light: 0x121214)
    static let ink2 = Color.themed(dark: 0xA0A0A8, light: 0x5F5F66)
    static let ink3 = Color.themed(dark: 0x87878F, light: 0x6C6C72)
    static let glyph = Color.themed(dark: 0x55555B, light: 0xC4C4C9)
    static let onTint = Color.themed(dark: 0x0C0C0E, light: 0xFFFFFF)
    static let track = Color.themed(darkWhite: 1, darkAlpha: 0.09, lightWhite: 0, lightAlpha: 0.08)
    static let danger = Color.themed(dark: 0xF47A79, light: 0xC21725)

    // Signature family
    static let accent = step(f.accent)
    static let accent2 = step(f.train)
    static let streak = accent
    static let record = accent
    static let train = step(f.train)
    static let eat = step(f.eat)
    static let work = step(f.work)
    static let water = step(f.water)
}

nonisolated enum Space {
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 20
    static let s6: CGFloat = 24
    static let headerGap: CGFloat = 8
    static let tapMin: CGFloat = 44
    static let controlMD: CGFloat = 40
    static let controlLG: CGFloat = 50
    static let row: CGFloat = 52
    static let row2: CGFloat = 60
}

nonisolated enum Radius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 10
    static let lg: CGFloat = 26
}

nonisolated extension Font {
    /// SF Pro Rounded, monospaced digits, for tracked numbers.
    static func metric(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
    static let metricXL = metric(60)
    static let metricLG = metric(34)
    static let metricMD = metric(22, weight: .semibold)
    static let metricSM = metric(17, weight: .medium)
}
