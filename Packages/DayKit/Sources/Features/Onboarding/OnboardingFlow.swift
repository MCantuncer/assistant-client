import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

/// The interview: a few questions in five chapters, then a plan with its reasons.
struct OnboardingFlow: View {
    @Environment(\.modelContext) private var context
    @State private var draft: OnboardingDraft
    @State private var loaded = false
    /// A plan is already saved, so the interview can be closed without finishing.
    @State private var hasPlan = false
    /// Changing one answer from the list; the next step is the plan again.
    @State private var editing = false
    @State private var saveError: String?

    init() {
        _draft = State(initialValue: LaunchOptions.onboardingDraft ?? OnboardingDraft())
    }

    private var step: OnboardingStep { draft.step }
    private var answers: InterviewAnswers { draft.answers }
    private var sequence: [OnboardingStep] { OnboardingStep.sequence(for: answers) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s3) { page }
                    .padding(.horizontal, Space.s4)
                    .padding(.top, step == .welcome ? 48 : Space.s5)
                    .padding(.bottom, Space.s6)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
            footer
        }
        .background { ScreenLight() }
        .animation(.snappy, value: step)
        .sensoryFeedback(.selection, trigger: step)
        .onAppear(perform: load)
        .onChange(of: draft) { if loaded { draft.save() } }
        .alert("Could Not Save the Plan", isPresented: .constant(saveError != nil)) {
            Button("OK") { saveError = nil }
        } message: { Text(saveError ?? "") }
    }

    // MARK: Header

    @ViewBuilder private var header: some View {
        HStack(spacing: Space.s3) {
            if step != .welcome || hasPlan {
                Button(action: goBack) {
                    Image(systemName: closes ? "xmark" : "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(closes ? String(localized: "Close") : String(localized: "Back"))
            }
            if let chapter = step.chapter {
                ChapterBar(chapter: chapter, progress: chapterProgress)
                Text(chapter.title.localizedUppercase)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink2)
            } else {
                Spacer()
            }
        }
        .padding(.leading, Space.s2)
        .padding(.trailing, Space.s4)
        .frame(height: Space.tapMin)
        .padding(.top, Space.s1)
    }

    private var closes: Bool { hasPlan && (step == .welcome || step == .answers) }

    private var chapterProgress: Double {
        let steps = sequence.filter { $0.chapter == step.chapter }
        guard let index = steps.firstIndex(of: step) else { return 0 }
        return Double(index + 1) / Double(steps.count + 1)
    }

    // MARK: Page

    @ViewBuilder private var page: some View {
        switch step {
        case .welcome: WelcomePage(isUpdate: hasPlan)
        case .body: BodyQuestion(draft: $draft)
        case .goal: GoalQuestion(answers: $draft.answers, chosen: moveOn)
        case .pace: PaceQuestion(answers: $draft.answers)
        case .health: HealthLimitQuestion(answers: $draft.answers, chosen: moveOn)
        case .experience: ExperienceQuestion(answers: $draft.answers, chosen: moveOn)
        case .days: DaysQuestion(answers: $draft.answers)
        case .session: SessionQuestion(answers: $draft.answers)
        case .equipment: EquipmentQuestion(answers: $draft.answers)
        case .joints: JointsQuestion(answers: $draft.answers)
        case .lifts: KnownLiftsQuestion(answers: $draft.answers)
        case .eating: EatingQuestion(answers: $draft.answers, chosen: moveOn)
        case .meals: MealsQuestion(answers: $draft.answers, chosen: moveOn)
        case .work: WorkHoursQuestion(answers: $draft.answers)
        case .focus: FocusQuestion(answers: $draft.answers)
        case .sleep: SleepQuestion(draft: $draft)
        case .connections: ConnectionsPage()
        case .plan: PlanReviewPage(answers: $draft.answers)
        case .answers: AnswersPage(answers: answers, open: edit)
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: Space.s1) {
            Button(primaryTitle, action: advance)
                .buttonStyle(.filled(large: true))
                .disabled(!canAdvance)
                .opacity(canAdvance ? 1 : 0.35)
            if step == .plan {
                Button("Change Answers") { draft.step = .answers }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: Space.tapMin)
            }
        }
        .padding(.horizontal, Space.s4)
        .padding(.bottom, Space.s2)
        // Nothing to press before the choice: it moves on by itself.
        .opacity(step.movesOnAfterChoice && !step.isAnswered(answers) ? 0 : 1)
    }

    private var canAdvance: Bool {
        step == .plan || step == .answers ? answers.firstOpenStep == nil : step.isAnswered(answers)
    }

    private var primaryTitle: String {
        if editing { return String(localized: "Done") }
        return switch step {
        case .welcome: String(localized: "Let's Begin")
        case .connections: String(localized: "Write My Plan")
        case .plan: String(localized: "Start My Plan")
        case .answers: String(localized: "See My Plan")
        default: String(localized: "Next")
        }
    }

    // MARK: Moving

    private func moveOn() {
        let from = step
        Task {
            // Long enough to see the choice land.
            try? await Task.sleep(for: .milliseconds(280))
            if step == from { advance() }
        }
    }

    private func advance() {
        guard canAdvance else { return }
        if step == .plan { return finish() }
        if step == .answers { draft.step = .plan; return }
        if editing, !(step == .goal && answers.asksPace) {
            // A new body number can rule out the goal; ask for that before the plan.
            let open = answers.firstOpenStep
            editing = open != nil
            draft.step = open ?? .plan
            return
        }
        guard let index = sequence.firstIndex(of: step), index + 1 < sequence.count else { return }
        draft.step = sequence[index + 1]
    }

    private func goBack() {
        if closes { return close() }
        if editing || step == .answers {
            draft.step = editing ? .answers : .plan
            editing = false
            return
        }
        guard let index = sequence.firstIndex(of: step), index > 0 else { return }
        draft.step = sequence[index - 1]
    }

    private func edit(_ step: OnboardingStep) {
        editing = true
        draft.step = step
    }

    // MARK: Storage

    private func load() {
        guard !loaded else { return }
        defer { loaded = true }
        let saved = try? PlanStore.savedAnswers(in: context)
        hasPlan = saved != nil
        if LaunchOptions.onboardingDraft != nil { return }
        if let unfinished = OnboardingDraft.load() {
            draft = unfinished
        } else if let saved {
            draft.answers = saved
            if saved.firstOpenStep == nil { draft.step = .answers }
        }
    }

    private func close() {
        OnboardingDraft.clear()
        let profile = try? context.fetch(FetchDescriptor<Profile>()).first
        profile?.onboardingDone = true
        try? context.save()
    }

    private func finish() {
        do {
            try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
            loaded = false
            OnboardingDraft.clear()
            Task { await NotificationService.requestAndSchedule() }
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Five short bars, one per chapter; the current one fills as its questions are answered.
private struct ChapterBar: View {
    let chapter: OnboardingStep.Chapter
    let progress: Double

    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingStep.Chapter.allCases, id: \.self) { c in
                ProgressBar(progress: c.rawValue < chapter.rawValue ? 1 : (c == chapter ? progress : 0), height: 3)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Chapter \(chapter.rawValue + 1) of \(OnboardingStep.Chapter.allCases.count), \(chapter.title)")
    }
}

struct QuestionTitle: View {
    let title: LocalizedStringKey
    let helper: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(title).font(.title2.bold()).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(helper).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .padding(.bottom, Space.s2)
    }
}

struct WelcomePage: View {
    let isUpdate: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Text(isUpdate ? String(localized: "A Better Plan for You") : String(localized: "Let's Get to Know You"))
                .font(.largeTitle.bold()).foregroundStyle(Theme.ink)
            Text(
                "A few questions about you, your goal, training, eating and your day. Then you get a plan with the reason behind every number: calories, protein, training days and meals."
            )
            .font(.body).foregroundStyle(Theme.ink2)
            Text(isUpdate
                ? String(localized: "Your history and working weights stay as they are.")
                : String(localized: "Everything can be changed later, and nothing leaves your phone."))
                .font(.subheadline).foregroundStyle(Theme.ink3)
        }
    }
}
