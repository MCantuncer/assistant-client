import SwiftUI

/// Icon tile: a light wash of the color with a colored glyph, never solid paint.
public struct IconTile: View {
    private let symbol: String
    private let color: Color
    private let size: CGFloat

    public init(symbol: String, color: Color, size: CGFloat = 30) {
        self.symbol = symbol
        self.color = color
        self.size = size
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: size > 34 ? Radius.md : Radius.sm, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Selectable row used for single-choice questions.
public struct ChoiceRow: View {
    private let title: String
    private let subtitle: String?
    private let symbol: String?
    private let selected: Bool
    private let action: () -> Void

    public init(title: String, subtitle: String? = nil, symbol: String? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s3) {
                if let symbol { IconTile(symbol: symbol, color: selected ? Theme.accent : Theme.ink2, size: 36) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(Theme.ink)
                    if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Theme.ink2) }
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.accent : Theme.glyph)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Space.s4)
            .frame(minHeight: subtitle == nil ? Space.row : Space.row2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.6) : .clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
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
