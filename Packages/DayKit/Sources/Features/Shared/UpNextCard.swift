import DesignSystem
import SwiftUI

/// The card for what is next (every text comes in already in the app's language): signal dot and overline, a title and one line,
/// one filled action and at most one gray action.
struct UpNextCard<Trailing: View>: View {
    let overline: String
    let title: String
    let subtitle: String
    var primary: (title: String, action: () -> Void)?
    var secondary: (title: String, action: () -> Void)?
    /// Shown in place of the gray action once it is used ("Postponed 20 min").
    var note: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        Card {
            HStack(spacing: 6) {
                SignalDot()
                Text(overline.localizedUppercase).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
                Spacer()
                trailing
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.bold()).foregroundStyle(Theme.ink)
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.ink2).lineLimit(1)
            }
            .padding(.top, -2)
            if primary != nil || secondary != nil || note != nil {
                HStack(spacing: Space.s2) {
                    if let primary {
                        Button(primary.title, action: primary.action).buttonStyle(.filled())
                    }
                    if let secondary {
                        Button(secondary.title, action: secondary.action)
                            .buttonStyle(GrayButtonStyle())
                            .fixedSize(horizontal: true, vertical: false)
                    } else if let note {
                        Text(note).font(.footnote).foregroundStyle(Theme.ink2)
                            .fixedSize()
                            .padding(.horizontal, Space.s2)
                    }
                }
                .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
