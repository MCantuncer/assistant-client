import SwiftUI
import UIKit

// Design tokens from the Day tracker design system (tokens.json v5).
// "Ink" with Ember: neutral ground, white buttons, and one warm accent only
// where something is earned or next (streak, checks, bars, the next block).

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

/// Ink: black, white and gray only (picked by Can on 22 Dec 2026).
/// Areas are told apart by icon and words, not color. The one color is `signal`,
/// a small dot for what is next and the label of destructive actions.
public nonisolated enum Theme {
    // Neutrals
    public static let bg = Color.themed(dark: 0x0E0E10, light: 0xF5F5F6)
    public static let surface = Color.themed(dark: 0x1A1A1D, light: 0xFFFFFF)
    public static let fill = Color.themed(dark: 0x27272A, light: 0xEBEBED)
    public static let line = Color.themed(dark: 0x303034, light: 0xE1E1E4)
    public static let ink = Color.themed(dark: 0xF2F2F3, light: 0x0A0A0B)
    public static let ink2 = Color.themed(dark: 0x9C9CA3, light: 0x62626A)
    public static let ink3 = Color.themed(dark: 0x87878F, light: 0x6F6F76)
    /// Border of an empty check circle; disclosure chevrons.
    public static let outline = Color.themed(dark: 0x6F6F76, light: 0xA9A9AF)
    /// Label on the filled button, icon on an ink node.
    public static let onInk = Color.themed(dark: 0x0A0A0B, light: 0xFFFFFF)
    /// Circle behind a check, the selected tab.
    public static let wash = Color.themed(darkWhite: 1, darkAlpha: 0.12, lightWhite: 0, lightAlpha: 0.07)
    /// Unfilled part of a bar.
    public static let track = Color.themed(darkWhite: 1, darkAlpha: 0.10, lightWhite: 0, lightAlpha: 0.08)
    /// Ember: the one color. Only where something is earned or next.
    public static let ember = Color.themed(dark: 0xFE8169, light: 0xC13F29)
    /// Circle behind an earned check.
    public static let emberWash = ember.opacity(0.18)
    /// Icon on an ember node.
    public static let onEmber = Color.themed(dark: 0x0A0A0B, light: 0xFFFFFF)
    /// Destructive labels only.
    public static let signal = Color.themed(dark: 0xFF5A4F, light: 0xC62A20)
    /// Hairline edge of a card in light mode only.
    public static let cardEdge = Color.themed(darkWhite: 0, darkAlpha: 0, lightWhite: 0, lightAlpha: 0.06)

    // Roles. Every area draws in the one accent; buttons stay ink.
    public static let accent = ember
    public static let streak = ember
    public static let record = ember
    public static let train = ember
    public static let eat = ember
    public static let work = ember
    public static let water = ember
    public static let glyph = outline
    public static let onTint = onInk
    public static let danger = signal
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
