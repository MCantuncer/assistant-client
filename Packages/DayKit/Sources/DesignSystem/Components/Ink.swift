import SwiftUI

/// The one color in the app: a 7 pt dot for what is next or running.
public struct SignalDot: View {
    public init() {}

    public var body: some View {
        Circle().fill(Theme.signal).frame(width: 7, height: 7).accessibilityHidden(true)
    }
}

/// A 32 pt circle that is a check on a wash when done, or an empty outline when not.
public struct CheckCircle: View {
    private let done: Bool
    private let size: CGFloat

    public init(done: Bool, size: CGFloat = 32) {
        self.done = done
        self.size = size
    }

    public var body: some View {
        ZStack {
            if done {
                Circle().fill(Theme.wash)
                Image(systemName: "checkmark").font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(Theme.ink)
            } else {
                Circle().strokeBorder(Theme.outline, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .contentTransition(.symbolEffect(.replace))
        .animation(.snappy, value: done)
    }
}

/// Small gray capsule action: "+ 250 ml", "Postpone".
public struct ChipButtonStyle: ButtonStyle {
    private let height: CGFloat

    public init(height: CGFloat = 36) {
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: height)
            .background(Theme.fill, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule().inset(by: -(Space.tapMin - height) / 2))
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    public static var chip: ChipButtonStyle { ChipButtonStyle() }
    public static var smallChip: ChipButtonStyle { ChipButtonStyle(height: 28) }
}

/// Root screen of a tab: date overline, large title, an optional round glass button,
/// and content with 16 pt margins. The system navigation bar is hidden.
public struct TabScreen<Trailing: View, Content: View>: View {
    private let title: String
    private let overline: String
    private let trailing: Trailing
    private let content: Content

    public init(
        title: String,
        overline: String,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.overline = overline
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(overline.uppercased())
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.ink2)
                        Text(title)
                            .font(.largeTitle.bold())
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    trailing
                }
                .padding(.top, Space.s2)
                .padding(.bottom, 18)
                content
            }
            .padding(.horizontal, Space.s4)
            .padding(.bottom, Space.s6)
        }
        .background(Theme.bg)
        .scrollContentBackground(.hidden)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// 44 pt round glass button for the header.
public struct HeaderButtonLabel: View {
    private let symbol: String

    public init(symbol: String = "ellipsis") {
        self.symbol = symbol
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .frame(width: Space.tapMin, height: Space.tapMin)
            .glassEffect(.regular, in: Circle())
    }
}
