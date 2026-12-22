import SwiftData
import SwiftUI

@main
struct DayTrackerApp: App {
    @State private var calendar = CalendarService()
    @State private var health = HealthService()
    @AppStorage("appearance") private var appearance = Appearance.dark

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(calendar)
                .environment(health)
                .tint(Theme.ink)
                .preferredColorScheme(appearance.scheme)
        }
        .modelContainer(for: AppSchema.models)
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case dark, light, system
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}
