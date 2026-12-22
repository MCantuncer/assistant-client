import SwiftUI

/// Icons for the kinds of training day. SF Symbols has activities (rowing, yoga)
/// but no training splits, so these are drawn on a 24-point grid.
public enum RoutineGlyph: CaseIterable, Sendable {
    case push, pull, legs, upper, lower, fullBody

    enum Mark: Sendable {
        case disc(x: Double, y: Double, radius: Double)
        /// A line with round ends and corners.
        case line(width: Double, [CGPoint])
        /// A filled shape with softened corners.
        case solid([CGPoint])
    }

    var marks: [Mark] {
        switch self {
        case .push: Self.pushMarks
        case .pull: Self.pullMarks
        case .legs: Self.legsMarks
        case .upper: Self.upperMarks
        case .lower: Self.lowerMarks
        case .fullBody: Self.fullBodyMarks
        }
    }

    /// Bench press, from the side.
    private static let pushMarks: [Mark] = [
        .disc(x: 3.8, y: 13.4, radius: 2.1),
        .line(width: 3.4, [.init(x: 8.6, y: 14), .init(x: 14, y: 14)]),
        .line(width: 2.6, [.init(x: 14, y: 14), .init(x: 18.6, y: 12.6), .init(x: 20.2, y: 20.8)]),
        .line(width: 2.4, [.init(x: 9.6, y: 13.4), .init(x: 9.6, y: 5.4)]),
        .line(width: 1.8, [.init(x: 1.8, y: 5), .init(x: 17.4, y: 5)]),
        .line(width: 2.6, [.init(x: 4, y: 2.2), .init(x: 4, y: 7.8)]),
        .line(width: 2.6, [.init(x: 15.2, y: 2.2), .init(x: 15.2, y: 7.8)]),
        .line(width: 1.8, [.init(x: 2.4, y: 18.4), .init(x: 14.8, y: 18.4)]),
        .line(width: 1.8, [.init(x: 8.6, y: 18.4), .init(x: 8.6, y: 21.6)]),
    ]

    /// Pull-up, from the front.
    private static let pullMarks: [Mark] = [
        .line(width: 1.8, [.init(x: 2, y: 2.6), .init(x: 22, y: 2.6)]),
        .line(width: 2, [.init(x: 5.6, y: 2.8), .init(x: 6.2, y: 8), .init(x: 9.6, y: 10.6)]),
        .line(width: 2, [.init(x: 18.4, y: 2.8), .init(x: 17.8, y: 8), .init(x: 14.4, y: 10.6)]),
        .disc(x: 12, y: 6.6, radius: 2.1),
        .line(width: 3.6, [.init(x: 10.8, y: 11.8), .init(x: 11.4, y: 15)]),
        .line(width: 3.6, [.init(x: 13.2, y: 11.8), .init(x: 12.6, y: 15)]),
        .line(width: 2.2, [.init(x: 11, y: 16), .init(x: 10.4, y: 21.6)]),
        .line(width: 2.2, [.init(x: 13, y: 16), .init(x: 13.6, y: 21.6)]),
    ]

    /// Barbell squat, from the front.
    private static let legsMarks: [Mark] = [
        .disc(x: 12, y: 3.6, radius: 2),
        .line(width: 1.6, [.init(x: 1.6, y: 7.4), .init(x: 22.4, y: 7.4)]),
        .line(width: 2.2, [.init(x: 3.6, y: 4.6), .init(x: 3.6, y: 10.2)]),
        .line(width: 2.2, [.init(x: 20.4, y: 4.6), .init(x: 20.4, y: 10.2)]),
        .line(width: 4.2, [.init(x: 12, y: 9), .init(x: 12, y: 13)]),
        .line(width: 2.6, [.init(x: 11, y: 14.4), .init(x: 5.6, y: 15.6), .init(x: 6.6, y: 21.4)]),
        .line(width: 2.6, [.init(x: 13, y: 14.4), .init(x: 18.4, y: 15.6), .init(x: 17.4, y: 21.4)]),
    ]

    /// Head, torso and flexed arms, cut at the waist.
    private static let upperMarks: [Mark] = [
        .disc(x: 12, y: 4.6, radius: 2.5),
        .line(width: 3.2, [.init(x: 9, y: 10.6), .init(x: 3.4, y: 11.6), .init(x: 4.4, y: 5.2)]),
        .line(width: 3.2, [.init(x: 15, y: 10.6), .init(x: 20.6, y: 11.6), .init(x: 19.6, y: 5.2)]),
        .solid([
            .init(x: 8.6, y: 9.8), .init(x: 15.4, y: 9.8), .init(x: 16.2, y: 12.6), .init(x: 14.2, y: 17),
            .init(x: 14.4, y: 21), .init(x: 9.6, y: 21), .init(x: 9.8, y: 17), .init(x: 7.8, y: 12.6),
        ]),
    ]

    /// From the waist down.
    private static let lowerMarks: [Mark] = [
        .solid([
            .init(x: 8, y: 2.8), .init(x: 16, y: 2.8), .init(x: 17, y: 7.6), .init(x: 12.6, y: 9),
            .init(x: 11.4, y: 9), .init(x: 7, y: 7.6),
        ]),
        .line(width: 4.6, [.init(x: 9, y: 7.4), .init(x: 8.4, y: 12.6)]),
        .line(width: 4.6, [.init(x: 15, y: 7.4), .init(x: 15.6, y: 12.6)]),
        .line(width: 3, [.init(x: 8.2, y: 13), .init(x: 8.6, y: 20.6), .init(x: 5.8, y: 20.6)]),
        .line(width: 3, [.init(x: 15.8, y: 13), .init(x: 15.4, y: 20.6), .init(x: 18.2, y: 20.6)]),
    ]

    /// The whole person, pressing overhead.
    private static let fullBodyMarks: [Mark] = [
        .line(width: 1.6, [.init(x: 2.4, y: 3), .init(x: 21.6, y: 3)]),
        .line(width: 2.2, [.init(x: 4, y: 1.2), .init(x: 4, y: 4.8)]),
        .line(width: 2.2, [.init(x: 20, y: 1.2), .init(x: 20, y: 4.8)]),
        .disc(x: 12, y: 6.6, radius: 2),
        .line(width: 2, [.init(x: 7.4, y: 3.2), .init(x: 7.2, y: 8.4), .init(x: 10.4, y: 11)]),
        .line(width: 2, [.init(x: 16.6, y: 3.2), .init(x: 16.8, y: 8.4), .init(x: 13.6, y: 11)]),
        .line(width: 4, [.init(x: 12, y: 12), .init(x: 12, y: 14.6)]),
        .line(width: 2.2, [.init(x: 11, y: 15.6), .init(x: 9, y: 22)]),
        .line(width: 2.2, [.init(x: 13, y: 15.6), .init(x: 15, y: 22)]),
    ]
}

/// Draws a `RoutineGlyph` in one color, scaled to its frame.
public struct RoutineGlyphView: View {
    private let glyph: RoutineGlyph
    private let color: Color

    public init(_ glyph: RoutineGlyph, color: Color) {
        self.glyph = glyph
        self.color = color
    }

    public var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.scaleBy(x: scale, y: scale)
            for mark in glyph.marks {
                switch mark {
                case let .disc(x, y, radius):
                    let box = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: box), with: .color(color))
                case let .line(width, points):
                    let path = Path { $0.addLines(points) }
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                case let .solid(points):
                    let path = Path { $0.addLines(points); $0.closeSubpath() }
                    context.fill(path, with: .color(color))
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
