import DesignSystem
import SwiftUI
import UIKit

/// The dish at the top of a recipe: a photo named "dish-<key>" when the app carries one,
/// otherwise the plate drawn from the dish's foods.
struct DishPicture: View {
    let key: String
    let foods: [String]

    var body: some View {
        Group {
            if let photo = UIImage(named: "dish-\(key)") {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                drawing
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .accessibilityHidden(true)
    }

    private var drawing: some View {
        let art = PlateArt(dish: key, foods: foods)
        return Canvas { context, size in
            let table = Gradient(colors: [Color(uiColor: UIColor(hex: 0x2A2A2E)), Color(uiColor: UIColor(hex: 0x151517))])
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    table, center: CGPoint(x: size.width / 2, y: size.height * 0.45), startRadius: 0, endRadius: size.width * 0.7
                )
            )
            let scale = size.height / 216
            context.translateBy(x: size.width / 2, y: size.height / 2 + 2)
            context.scaleBy(x: scale, y: scale)
            Self.vessel(art.vessel, in: &context)
            for mark in art.marks { Self.draw(mark, in: context) }
        }
    }

    nonisolated private static func color(_ hex: UInt32, _ opacity: Double = 1) -> Color {
        Color(uiColor: UIColor(hex: hex)).opacity(opacity)
    }

    nonisolated private static func circle(_ radius: Double, x: Double = 0, y: Double = 0) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    nonisolated private static func vessel(_ vessel: PlateArt.Vessel, in context: inout GraphicsContext) {
        if vessel == .glass {
            context.fill(circle(76), with: .color(color(0xF2F2F3, 0.16)))
            context.stroke(circle(70), with: .color(color(0xF2F2F3, 0.5)), lineWidth: 2)
            return
        }
        var shadow = context
        shadow.addFilter(.blur(radius: 9))
        shadow.fill(circle(96, x: 4, y: 10), with: .color(.black.opacity(0.45)))
        let china = Gradient(stops: [
            .init(color: color(0xFBF9F4), location: 0),
            .init(color: color(0xECE8DF), location: 0.7),
            .init(color: color(0xD5D0C5), location: 1)
        ])
        context.fill(circle(94), with: .radialGradient(china, center: CGPoint(x: -15, y: -26), startRadius: 0, endRadius: 141))
        if vessel == .bowl {
            context.stroke(circle(66), with: .color(color(0xCFCBC1, 0.6)), lineWidth: 8)
        } else {
            context.stroke(circle(86), with: .color(color(0xD9D5CC, 0.9)), lineWidth: 1.2)
        }
    }

    nonisolated private static func draw(_ mark: PlateArt.Mark, in context: GraphicsContext) {
        var local = context
        local.translateBy(x: mark.x, y: mark.y)
        local.rotate(by: .degrees(mark.angle))
        let paint = GraphicsContext.Shading.color(color(mark.color, mark.opacity))
        let box = CGRect(x: -mark.w / 2, y: -mark.h / 2, width: mark.w, height: mark.h)
        switch mark.shape {
        case .ellipse:
            local.fill(Path(ellipseIn: box), with: paint)
        case let .rect(corner):
            local.fill(Path(roundedRect: box, cornerRadius: min(corner, mark.h / 2, mark.w / 2), style: .continuous), with: paint)
        case let .curve(bend):
            var path = Path()
            path.move(to: CGPoint(x: -mark.w / 2, y: 0))
            path.addQuadCurve(to: CGPoint(x: mark.w / 2, y: 0), control: CGPoint(x: 0, y: -bend * 2))
            local.stroke(path, with: paint, style: StrokeStyle(lineWidth: mark.h, lineCap: .round))
        }
    }
}
