import DesignSystem
import SwiftUI
import UIKit

/// The photo of a dish at the top of its recipe. Shows nothing until the app carries
/// a photo named "dish-<key>".
struct DishPicture: View {
    let key: String

    var body: some View {
        if let photo = UIImage(named: "dish-\(key)") {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .padding(.bottom, Space.s4)
                .accessibilityHidden(true)
        }
    }
}
