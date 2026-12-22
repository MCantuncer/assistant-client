import SwiftUI

// MARK: - Card

struct Card<Content: View>: View {
    var padding: CGFloat = Space.s4
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }
}

/// Small colored overline inside a card ("Now", "Up First").
struct Overline: View {
    let text: String
    var color: Color = Theme.ink2
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(color)
    }
}

/// 20pt section header for parts of the day to act on.
struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline).foregroundStyle(Theme.ink2)
            }
        }
        .padding(.top, Space.s6)
        .padding(.bottom, Space.headerGap)
    }
}

/// Quiet 13pt label for reference content (form cues, history).
struct ListLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            .padding(.top, Space.s6).padding(.bottom, Space.headerGap)
    }
}

// MARK: - Buttons

/// Filled capsule. One per card; 40pt in cards, 50pt for a lone bottom action.
struct FilledButtonStyle: ButtonStyle {
    var color: Color = Theme.accent
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(Theme.onTint)
            .frame(maxWidth: .infinity, minHeight: large ? Space.controlLG : Space.controlMD)
            .background(color, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Gray capsule for the secondary action beside a filled one.
struct GrayButtonStyle: ButtonStyle {
    var large = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .headline : .subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: large ? Space.controlLG : Space.controlMD)
            .background(Theme.fill, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == FilledButtonStyle {
    static func filled(_ color: Color = Theme.accent, large: Bool = false) -> FilledButtonStyle {
        FilledButtonStyle(color: color, large: large)
    }
}

extension ButtonStyle where Self == GrayButtonStyle {
    static var gray: GrayButtonStyle { GrayButtonStyle() }
    static var grayLarge: GrayButtonStyle { GrayButtonStyle(large: true) }
}

// MARK: - Icon tile (a wash, not paint)

struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.22), in: RoundedRectangle(cornerRadius: size > 34 ? Radius.md : Radius.sm, style: .continuous))
    }
}

// MARK: - Progress ring (color is earned: neutral track, gradient fill, glow when closed)

struct ProgressRing: View {
    let progress: Double
    let start: Color
    let end: Color
    var lineWidth: CGFloat = 10

    var body: some View {
        let p = min(max(progress, 0), 1)
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: p)
                .stroke(
                    AngularGradient(colors: [start, end], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(p, 0.01))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: p >= 1 ? end.opacity(0.55) : .clear, radius: 8)
        }
        .animation(.spring(duration: 0.6), value: p)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int(p * 100)) percent"))
    }
}

// MARK: - Meter (bar brightens from a deep shade to the full color near the goal)

struct Meter: View {
    let title: String
    let value: Double
    let goal: Double
    let unit: String
    let color: Color
    var decimals = 0

    var body: some View {
        let p = goal > 0 ? min(value / goal, 1) : 0
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value, format: .number.precision(.fractionLength(decimals))).font(.metricLG).foregroundStyle(Theme.ink)
                Text("/ \(goal.formatted(.number.precision(.fractionLength(decimals)))) \(unit)").font(.subheadline).foregroundStyle(Theme.ink2)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.45), color.opacity(0.45 + 0.55 * p)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(geo.size.width * p, p > 0 ? 8 : 0))
                }
            }
            .frame(height: 8)
            .animation(.spring(duration: 0.5), value: p)
        }
    }
}

// MARK: - Streak dots (last seven days)

struct StreakDots: View {
    /// Oldest first, seven values.
    let days: [Bool]
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { i, done in
                Circle()
                    .fill(done ? Theme.streak : Theme.track)
                    .frame(width: 10, height: 10)
                    .overlay {
                        if i == days.count - 1 && !done {
                            Circle().stroke(Theme.streak.opacity(0.6), lineWidth: 1.5)
                        }
                    }
            }
        }
        .accessibilityLabel("\(days.filter { $0 }.count) of the last \(days.count) days")
    }
}

// MARK: - Screen scaffold

/// Large-title screen on the charcoal background with 16pt margins.
struct Screen<Content: View>: View {
    let title: String
    var overline: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let overline {
                    Text(overline.uppercased())
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink2)
                }
                content
            }
            .padding(.horizontal, Space.s4)
            .padding(.bottom, Space.s6)
        }
        .background(Theme.bg)
        .scrollContentBackground(.hidden)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
    }
}

