import DesignSystem
import Persistence
import SwiftData
import SwiftUI

/// Shows onboarding until a plan exists, then the four tabs.
public struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [Profile]
    @State private var tab: AppTab = LaunchOptions.initialTab

    public init() {}

    public var body: some View {
        Group {
            if profiles.first?.onboardingDone == true, LaunchOptions.onboardingDraft == nil {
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
        .tint(Theme.ink)
        .onAppear {
            #if DEBUG
            SampleData.seedIfNeeded(context)
            #endif
        }
    }
}

enum AppTab: Hashable {
    case today, train, eat, work
}

/// Debug launch arguments: `-demo` seeds sample data, `-tab <name>` opens a tab,
/// `-routineIcons` (with `-demo`) adds one routine of every type.
enum LaunchOptions {
    static var initialTab: AppTab {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab"), args.indices.contains(i + 1) else { return .today }
        switch args[i + 1] {
        case "train": return .train
        case "eat": return .eat
        case "work": return .work
        default: return .today
        }
        #else
        return .today
        #endif
    }
    /// `-onboarding <step>` opens the interview at a screen with sample answers.
    static var onboardingDraft: OnboardingDraft? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-onboarding"), args.indices.contains(i + 1),
              let step = OnboardingStep(rawValue: args[i + 1]) else { return nil }
        return OnboardingDraft(answers: SampleData.answers, step: step, fromHealth: [.sex, .birthYear, .height, .weight, .movement])
        #else
        return nil
        #endif
    }
    /// `-recipe <meal>` opens that meal's recipe on Eat, and `-cooking` shows it two steps in.
    static var recipe: (meal: String, cooking: Bool)? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-recipe"), args.indices.contains(i + 1) else { return nil }
        return (args[i + 1], args.contains("-cooking"))
        #else
        return nil
        #endif
    }
    /// `-numberPad` opens the weight pad with it.
    static var opensNumberPad: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-numberPad")
        #else
        false
        #endif
    }
    /// `-progress` opens Progress from Today.
    static var opensProgress: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-progress")
        #else
        false
        #endif
    }
    /// `-settings` opens Settings from Today.
    static var opensSettings: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-settings")
        #else
        false
        #endif
    }
    /// `-week` opens Today on Week (screenshots only; users always start on Day).
    static var startsOnWeek: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-week")
        #else
        false
        #endif
    }
    /// `-workout start` opens the first routine; `-workout question` opens it at the question after the last set.
    static var workout: String? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-workout"), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
        #else
        return nil
        #endif
    }
}
