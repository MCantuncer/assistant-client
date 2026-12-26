import Domain
import Foundation

/// One screen of the interview.
nonisolated enum OnboardingStep: String, Codable, CaseIterable {
    case welcome
    case body
    case goal, pace
    case health, experience, days, session, equipment, joints, lifts
    case eating, meals
    case work, focus, sleep
    case connections, plan
    /// The list behind "Change Answers"; not part of the walk through.
    case answers

    nonisolated enum Chapter: Int, CaseIterable {
        case you, goal, train, eat, day

        var title: String {
            switch self {
            case .you: String(localized: "You", comment: "Onboarding chapter")
            case .goal: String(localized: "Goal", comment: "Onboarding chapter")
            case .train: String(localized: "Train")
            case .eat: String(localized: "Eat")
            case .day: String(localized: "Day", comment: "Onboarding chapter")
            }
        }
    }

    var chapter: Chapter? {
        switch self {
        case .body: .you
        case .goal, .pace: .goal
        case .health, .experience, .days, .session, .equipment, .joints, .lifts: .train
        case .eating, .meals: .eat
        case .work, .focus, .sleep: .day
        case .welcome, .connections, .plan, .answers: nil
        }
    }

    /// Screens with one choice move on by themselves.
    var movesOnAfterChoice: Bool {
        switch self {
        case .goal, .health, .experience, .eating, .meals: true
        default: false
        }
    }

    /// The screens these answers need, in order.
    static func sequence(for a: InterviewAnswers) -> [OnboardingStep] {
        allCases.filter { step in
            switch step {
            case .answers: false
            case .pace: a.asksPace
            case .lifts: !StartWeight.lifts(for: a).isEmpty
            default: true
            }
        }
    }

    func isAnswered(_ a: InterviewAnswers) -> Bool {
        switch self {
        case .body: a.body() != nil && a.movement != nil
        case .goal: a.goal != nil && !(a.goal == .loseFat && a.body()?.allowsDeficit == false)
        case .health: a.hasHealthLimit != nil
        case .experience: a.experience != nil
        case .days: (2...6).contains(a.trainingDays.count)
        case .eating: a.eating != nil
        case .meals: a.mealsPerDay != nil
        case .work: !a.workDays.isEmpty && a.workEnd > a.workStart
        default: true
        }
    }
}

nonisolated extension InterviewAnswers {
    var asksPace: Bool {
        guard let goal, goal.hasPace else { return false }
        return goal != .loseFat || body()?.allowsDeficit != false
    }

    /// The first unanswered screen, or nil when the plan can be written.
    var firstOpenStep: OnboardingStep? {
        OnboardingStep.sequence(for: self).first { !$0.isAnswered(self) }
    }
}

/// The interview so far, kept on the phone so a restart continues at the same screen.
nonisolated struct OnboardingDraft: Codable, Equatable {
    nonisolated enum HealthField: String, Codable { case sex, birthYear, height, weight, movement, sleep }

    var answers = InterviewAnswers()
    var step = OnboardingStep.welcome
    /// Answers filled from Apple Health and not changed since.
    var fromHealth: Set<HealthField> = []

    private static let key = "onboardingDraft"

    static func load() -> OnboardingDraft? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(OnboardingDraft.self, from: $0) }
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
