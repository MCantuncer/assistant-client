import SwiftUI

/// Neutral card on the screen background. 16pt padding, 26pt continuous corners.
public struct Card<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    public init(padding: CGFloat = Space.s4, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Theme.cardEdge, lineWidth: 0.5)
            }
    }
}

/// Inset grouped list container, matching the iOS inset grouped list.
public struct InsetGroup<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) { content }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Theme.cardEdge, lineWidth: 0.5)
            }
    }
}

/// 0.5pt separator, inset to the start of the row's text.
public struct RowDivider: View {
    private let inset: CGFloat

    public init(inset: CGFloat = Space.s4) {
        self.inset = inset
    }

    public var body: some View {
        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, inset)
    }
}

/// Large-title screen on the charcoal background with 16pt margins.
public struct Screen<Content: View>: View {
    private let title: String
    private let overline: String?
    private let content: Content

    public init(title: String, overline: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.overline = overline
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let overline {
                    Text(overline.localizedUppercase)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink2)
                }
                content
            }
            .padding(.horizontal, Space.s4)
            .padding(.bottom, Space.s6)
        }
        .background { ScreenLight() }
        .scrollContentBackground(.hidden)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
    }
}
