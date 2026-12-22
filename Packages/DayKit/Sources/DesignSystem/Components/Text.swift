import SwiftUI

/// Small colored overline inside a card ("Now", "Up First").
public struct Overline: View {
    private let text: String
    private let color: Color

    public init(_ text: String, color: Color = Theme.ink2) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(color)
    }
}

/// 20pt section header for parts of the day to act on.
public struct SectionHeader: View {
    private let title: String
    private let trailing: String?

    public init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline).foregroundStyle(Theme.ink2)
            }
        }
        .padding(.top, Space.s6)
        .padding(.bottom, Space.headerGap)
    }
}

/// Quiet 13pt label for reference content such as form cues or history.
public struct ListLabel: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            .padding(.top, Space.s6).padding(.bottom, Space.headerGap)
            .accessibilityAddTraits(.isHeader)
    }
}
