import SwiftData
import SwiftUI

struct RootView: View {
    @Query private var profiles: [Profile]
    @State private var tab: AppTab = .today

    var body: some View {
        Group {
            if profiles.first?.onboardingDone == true {
                TabView(selection: $tab) {
                    Tab("Today", systemImage: "sun.max.fill", value: AppTab.today) {
                        NavigationStack { TodayView(tab: $tab) }
                    }
                    Tab("Train", systemImage: "dumbbell.fill", value: AppTab.train) {
                        NavigationStack { TrainView() }
                    }
                    Tab("Eat", systemImage: "fork.knife", value: AppTab.eat) {
                        NavigationStack { EatView() }
                    }
                    Tab("Work", systemImage: "laptopcomputer", value: AppTab.work) {
                        NavigationStack { WorkView() }
                    }
                }
            } else {
                OnboardingFlow()
            }
        }
        .background(Theme.bg)
    }
}

enum AppTab: Hashable {
    case today, train, eat, work
}
