import SwiftUI

/// Filled capsule. One per card; 40pt in cards, 50pt for a lone bottom action.
public struct FilledButtonStyle: ButtonStyle {
    private let color: Color
    private let large: Bool

    public init(color: Color = Theme.accent, large: Bool = false) {
        self.color = color
        self.large = large
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(Theme.onTint)
            .frame(maxWidth: .infinity, minHeight: large ? Space.controlLG : Space.controlMD)
            .background(color, in: Capsule())
            .contentShape(Capsule().inset(by: large ? 0 : -(Space.tapMin - Space.controlMD) / 2))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Gray capsule for the secondary action beside a filled one.
public struct GrayButtonStyle: ButtonStyle {
    private let large: Bool

    public init(large: Bool = false) {
        self.large = large
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Space.s5)
            .frame(maxWidth: .infinity, minHeight: large ? Space.controlLG : Space.controlMD)
            .background(Theme.fill, in: Capsule())
            .contentShape(Capsule().inset(by: large ? 0 : -(Space.tapMin - Space.controlMD) / 2))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == FilledButtonStyle {
    public static func filled(_ color: Color = Theme.accent, large: Bool = false) -> FilledButtonStyle {
        FilledButtonStyle(color: color, large: large)
    }
}

extension ButtonStyle where Self == GrayButtonStyle {
    public static var gray: GrayButtonStyle { GrayButtonStyle() }
    public static var grayLarge: GrayButtonStyle { GrayButtonStyle(large: true) }
}
