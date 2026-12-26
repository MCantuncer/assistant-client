import DesignSystem
import Integrations
import SwiftUI

/// Each permission is asked with one line on what is read and why. The app only reads.
struct ConnectionsPage: View {
    @Environment(HealthService.self) private var health
    @Environment(CalendarService.self) private var calendars

    var body: some View {
        QuestionTitle(title: "Connect Your Day", helper: "Optional. You can connect them later in Settings.")
        ConnectionCard(
            symbol: "applewatch",
            title: "Apple Watch and Health",
            detail: "Reads workouts, heart rate, sleep, steps and active energy to confirm training and go easier after a short night.",
            connected: health.requested,
            action: { Task { await health.requestAccess() } }
        )
        ConnectionCard(
            symbol: "calendar",
            title: "Calendars",
            detail: "Reads every calendar on your iPhone, including Google accounts added in Settings, to show meetings and find open time.",
            connected: calendars.authorized,
            action: { Task { await calendars.requestAccess() } }
        )
    }
}

struct ConnectionCard: View {
    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let connected: Bool
    let action: () -> Void

    var body: some View {
        Card {
            HStack(spacing: Space.s3) {
                IconTile(symbol: symbol, color: Theme.ink2, size: 40)
                Text(title).font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                if connected {
                    Label("Connected", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
            }
            Text(detail).font(.subheadline).foregroundStyle(Theme.ink2)
            if !connected {
                Button("Connect", action: action).buttonStyle(.gray)
            }
        }
    }
}
