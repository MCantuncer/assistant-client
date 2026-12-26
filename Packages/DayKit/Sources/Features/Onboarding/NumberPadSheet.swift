import DesignSystem
import Domain
import SwiftUI

/// Types a body number with big keys instead of stepping to it.
struct NumberPadSheet: View {
    let title: String
    let units: [NumberEntry.Unit]
    /// Accepted metric values.
    let range: ClosedRange<Double>
    let done: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var entry: NumberEntry

    init(title: String, value: Double?, units: [NumberEntry.Unit], range: ClosedRange<Double>, done: @escaping (Double) -> Void) {
        self.title = title
        self.units = units
        self.range = range
        self.done = done
        let metric = Locale.current.measurementSystem != .us
        _entry = State(initialValue: NumberEntry(value: value, unit: metric ? units[0] : units[1]))
    }

    private var accepted: Double? {
        entry.value.flatMap { range.contains($0) ? $0 : nil }
    }

    var body: some View {
        VStack(spacing: Space.s4) {
            HStack {
                Button("Cancel") { dismiss() }.foregroundStyle(Theme.ink2)
                Spacer()
                Button("Done") {
                    if let accepted { done(accepted) }
                    dismiss()
                }
                .fontWeight(.semibold)
                .foregroundStyle(Theme.ink)
                .disabled(accepted == nil)
                .opacity(accepted == nil ? 0.35 : 1)
            }
            .overlay { Text(title).font(.headline).foregroundStyle(Theme.ink) }
            .frame(minHeight: Space.tapMin)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(entry.text.replacingOccurrences(of: ".", with: decimalSeparator))
                    .font(.metric(56)).foregroundStyle(entry.isUntouched ? Theme.ink2 : Theme.ink)
                if entry.unit != .ft { Text(entry.unit.rawValue).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink2) }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)

            Picker("Unit", selection: Binding(get: { entry.unit }, set: { entry.change(to: $0) })) {
                ForEach(units, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 140)

            Grid(horizontalSpacing: Space.s2, verticalSpacing: Space.s2) {
                ForEach(0..<3, id: \.self) { row in
                    GridRow {
                        ForEach(1...3, id: \.self) { column in digit(row * 3 + column) }
                    }
                }
                GridRow {
                    key(label: Text(verbatim: decimalSeparator), name: String(localized: "Decimal point")) { entry.typePoint() }
                        .opacity(entry.allowsPoint ? 1 : 0)
                        .disabled(!entry.allowsPoint)
                    digit(0)
                    key(label: Image(systemName: "delete.left"), name: String(localized: "Delete")) { entry.delete() }
                }
            }
        }
        .padding(Space.s4)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.surface)
        .sensoryFeedback(.selection, trigger: entry)
        .presentationDetents([.height(520)])
        .presentationDragIndicator(.visible)
    }

    /// "," in Turkish and most of Europe. Typed values keep "." inside.
    private var decimalSeparator: String { Locale.current.decimalSeparator ?? "." }

    private func digit(_ value: Int) -> some View {
        key(label: Text("\(value)"), name: "\(value)") { entry.type(digit: value) }
    }

    private func key(label: some View, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label
                .font(.title2.weight(.medium))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
