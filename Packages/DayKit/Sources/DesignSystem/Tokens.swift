import SwiftUI
import UIKit

// Design tokens from the Day tracker design system (tokens.json v5).
// Neutral first; one signature color family. Swap `ColorFamily.current`
// to change the hue without touching any screen.

nonisolated extension UIColor {
    public convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    public static func themed(dark: UIColor, light: UIColor) -> UIColor {
        UIColor { traits in traits.userInterfaceStyle == .light ? light : dark }
    }
}

nonisolated extension Color {
    public static func themed(dark: UInt32, light: UInt32) -> Color {
        Color(uiColor: .themed(dark: UIColor(hex: dark), light: UIColor(hex: light)))
    }

    public static func themed(darkWhite: CGFloat, darkAlpha: CGFloat, lightWhite: CGFloat, lightAlpha: CGFloat) -> Color {
        Color(uiColor: .themed(
            dark: UIColor(white: darkWhite, alpha: darkAlpha),
            light: UIColor(white: lightWhite, alpha: lightAlpha)
        ))
    }
}

/// One signature family: accent and four neighboring steps.
public nonisolated struct ColorFamily: Sendable {
    public struct Step: Sendable { let dark: UInt32; let light: UInt32 }
    public let accent: Step
    public let train: Step
    public let eat: Step
    public let work: Step
    public let water: Step

    /// Volt: lime to aqua. Picked by Can on 22 Dec 2026 as the starting point.
    public static let volt = ColorFamily(
        accent: Step(dark: 0xB4F24E, light: 0x4D7002),
        train: Step(dark: 0x6AF37B, light: 0x027824),
        eat: Step(dark: 0x47EDBF, light: 0x04755B),
        work: Step(dark: 0x3AE0E8, light: 0x057176),
        water: Step(dark: 0x5ACDF9, light: 0x006E8D)
    )

    /// The family the whole app uses. Change this one line to try another.
    public static let current = ColorFamily.volt
}

public nonisolated enum Theme {
    private static let f = ColorFamily.current
    private static func step(_ s: ColorFamily.Step) -> Color { .themed(dark: s.dark, light: s.light) }

    // Neutrals
    public static let bg = Color.themed(dark: 0x0C0C0E, light: 0xF4F4F6)
    public static let surface = Color.themed(dark: 0x161619, light: 0xFFFFFF)
    public static let fill = Color.themed(dark: 0x222226, light: 0xE9E9EE)
    public static let line = Color.themed(dark: 0x2C2C31, light: 0xD6D6DC)
    public static let ink = Color.themed(dark: 0xF3F3F5, light: 0x121214)
    public static let ink2 = Color.themed(dark: 0xA0A0A8, light: 0x5F5F66)
    public static let ink3 = Color.themed(dark: 0x87878F, light: 0x6C6C72)
    public static let glyph = Color.themed(dark: 0x55555B, light: 0xC4C4C9)
    public static let onTint = Color.themed(dark: 0x0C0C0E, light: 0xFFFFFF)
    public static let track = Color.themed(darkWhite: 1, darkAlpha: 0.09, lightWhite: 0, lightAlpha: 0.08)
    public static let danger = Color.themed(dark: 0xF47A79, light: 0xC21725)

    // Signature family
    public static let accent = step(f.accent)
    public static let accent2 = step(f.train)
    public static let streak = accent
    public static let record = accent
    public static let train = step(f.train)
    public static let eat = step(f.eat)
    public static let work = step(f.work)
    public static let water = step(f.water)
}

public nonisolated enum Space {
    public static let s1: CGFloat = 4
    public static let s2: CGFloat = 8
    public static let s3: CGFloat = 12
    public static let s4: CGFloat = 16
    public static let s5: CGFloat = 20
    public static let s6: CGFloat = 24
    public static let headerGap: CGFloat = 8
    public static let tapMin: CGFloat = 44
    public static let controlMD: CGFloat = 40
    public static let controlLG: CGFloat = 50
    public static let row: CGFloat = 52
    public static let row2: CGFloat = 60
}

public nonisolated enum Radius {
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 10
    public static let lg: CGFloat = 26
}

nonisolated extension Font {
    /// SF Pro Rounded, monospaced digits, for tracked numbers.
    public static func metric(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
    public static let metricXL = metric(60)
    public static let metricLG = metric(34)
    public static let metricMD = metric(22, weight: .semibold)
    public static let metricSM = metric(17, weight: .medium)
}
