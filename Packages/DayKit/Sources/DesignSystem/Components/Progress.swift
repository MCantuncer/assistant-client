import SwiftUI

/// Ring with a neutral track and a solid fill. Not used on Today.
public struct ProgressRing: View {
    private let progress: Double
    private let start: Color
    private let end: Color
    private let lineWidth: CGFloat

    public init(progress: Double, start: Color, end: Color, lineWidth: CGFloat = 10) {
        self.progress = progress
        self.start = start
        self.end = end
        self.lineWidth = lineWidth
    }

    public var body: some View {
        let p = min(max(progress, 0), 1)
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: p)
                .stroke(start, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.spring(duration: 0.6), value: p)
        .accessibilityElement()
        .accessibilityValue(Text(p, format: .percent.precision(.fractionLength(0))))
    }
}

/// Thin bar: accent on track, fully rounded.
public struct ProgressBar: View {
    private let progress: Double
    private let color: Color
    private let height: CGFloat

    public init(progress: Double, color: Color = Theme.accent, height: CGFloat = 4) {
        self.progress = progress
        self.color = color
        self.height = height
    }

    public var body: some View {
        let p = min(max(progress, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(color)
                    .frame(width: max(geo.size.width * p, p > 0 ? height : 0))
            }
        }
        .frame(height: height)
        .animation(.spring(duration: 0.5), value: p)
        .accessibilityElement()
        .accessibilityValue(Text(p, format: .percent.precision(.fractionLength(0))))
    }
}

/// A titled value against a goal with a progress bar.
public struct Meter: View {
    private let title: String
    private let value: Double
    private let goal: Double
    private let unit: String
    private let color: Color
    private let decimals: Int

    public init(title: String, value: Double, goal: Double, unit: String, color: Color, decimals: Int = 0) {
        self.title = title
        self.value = value
        self.goal = goal
        self.unit = unit
        self.color = color
        self.decimals = decimals
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value, format: .number.precision(.fractionLength(decimals))).font(.metric(28)).foregroundStyle(Theme.ink)
                Text(verbatim: "/ \(goal.formatted(.number.precision(.fractionLength(decimals)))) \(unit)")
                    .font(.subheadline).foregroundStyle(Theme.ink2)
            }
            ProgressBar(progress: goal > 0 ? value / goal : 0, color: color)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Seven dots for the last seven days, oldest first; today ringed when still open.
public struct StreakDots: View {
    private let days: [Bool]

    public init(days: [Bool]) {
        self.days = days
    }

    public var body: some View {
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
        .accessibilityElement()
        .accessibilityLabel("\(days.filter { $0 }.count) of the last \(days.count) days")
    }
}
