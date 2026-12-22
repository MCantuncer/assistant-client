import Features
import Integrations
import OSLog
import Persistence
import SwiftData
import SwiftUI

@main
struct DayTrackerApp: App {
    @State private var calendar = CalendarService()
    @State private var health = HealthService()
    @AppStorage("appearance") private var appearance = Appearance.dark

    private let container: ModelContainer

    init() {
        do {
            container = try AppStore.makeContainer()
        } catch {
            Logger(subsystem: "com.mcantuncer.daytracker", category: "store")
                .fault("Could not open the store: \(error.localizedDescription, privacy: .public)")
            fatalError("Could not open the store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(calendar)
                .environment(health)
                .preferredColorScheme(appearance.scheme)
        }
        .modelContainer(container)
    }
}
