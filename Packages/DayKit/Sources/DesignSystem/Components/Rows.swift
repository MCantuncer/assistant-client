import SwiftUI

/// Icon tile: a light wash of the color with a colored glyph, never solid paint.
public struct IconTile: View {
    /// An SF Symbol, or one of the app's own training icons.
    public enum Icon: Equatable, Sendable {
        case symbol(String)
        case routine(RoutineGlyph)
    }

    private let icon: Icon
    private let color: Color
    private let size: CGFloat

    public init(icon: Icon, color: Color, size: CGFloat = 30) {
        self.icon = icon
        self.color = color
        self.size = size
    }

    public init(symbol: String, color: Color, size: CGFloat = 30) {
        self.init(icon: .symbol(symbol), color: color, size: size)
    }

    public var body: some View {
        image
            .frame(width: size, height: size)
            .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: size > 34 ? Radius.md : Radius.sm, style: .continuous))
            .accessibilityHidden(true)
    }

    @ViewBuilder private var image: some View {
        switch icon {
        case let .symbol(name):
            Image(systemName: name)
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(color)
        case let .routine(glyph):
            RoutineGlyphView(glyph, color: color)
                .frame(width: size * 0.7, height: size * 0.7)
        }
    }
}

/// Selectable row for questions. A selected row is filled with ink; the accent stays for what is earned or next.
public struct ChoiceRow: View {
    private let title: String
    private let subtitle: String?
    private let symbol: String?
    private let trailing: (value: String, detail: String)?
    private let selected: Bool
    private let action: () -> Void

    public init(
        title: String, subtitle: String? = nil, symbol: String? = nil, trailing: (String, String)? = nil,
        selected: Bool, action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.trailing = trailing.map { (value: $0.0, detail: $0.1) }
        self.selected = selected
        self.action = action
    }

    private var main: Color { selected ? Theme.onInk : Theme.ink }
    private var quiet: Color { selected ? Theme.onInk.opacity(0.65) : Theme.ink2 }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s3) {
                if let symbol { IconTile(symbol: symbol, color: quiet, size: 36) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(main)
                    if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(quiet) }
                }
                Spacer(minLength: Space.s2)
                if let trailing {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(trailing.value).font(.body.weight(.semibold)).foregroundStyle(main)
                        Text(trailing.detail).font(.subheadline).foregroundStyle(quiet)
                    }
                    .fixedSize()
                } else if selected {
                    Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(main).accessibilityHidden(true)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Space.s4)
            .padding(.vertical, Space.s2)
            .frame(minHeight: subtitle == nil ? Space.row : Space.row2)
            .background(selected ? Theme.ink : Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: selected)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Row with a time picker bound to minutes from midnight.
public struct TimeRow: View {
    private let title: String
    @Binding private var minutes: Int

    public init(title: String, minutes: Binding<Int>) {
        self.title = title
        self._minutes = minutes
    }

    public var body: some View {
        DatePicker(title, selection: timeBinding, displayedComponents: .hourAndMinute)
            .font(.body)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Space.s4)
            .frame(minHeight: Space.row)
    }

    private var timeBinding: Binding<Date> {
        Binding<Date>(
            get: { Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: .now)) ?? .now },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}
