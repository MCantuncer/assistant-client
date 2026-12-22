import SwiftData
import SwiftUI

/// Phase 1 onboarding: guided fixed questions, one per screen, then a plan
/// the app writes from templates on the device (decided by Can, 21 Dec).
struct OnboardingFlow: View {
    @Environment(\.modelContext) private var context
    @State private var answers = InterviewAnswers()
    @State private var step = 0
    @State private var saveError: String?

    private let questionCount = 8
    // 0 welcome, 1...8 questions, 9 connections, 10 plan review
    private var lastStep: Int { questionCount + 2 }

    var body: some View {
        VStack(spacing: 0) {
            if step > 0 && step <= questionCount {
                header
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s4) { page }
                    .padding(.horizontal, Space.s4)
                    .padding(.top, step == 0 ? 80 : Space.s4)
                    .padding(.bottom, Space.s6)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
            footer
        }
        .background(Theme.bg)
        .animation(.snappy, value: step)
        .alert("Could Not Save the Plan", isPresented: .constant(saveError != nil)) {
            Button("OK") { saveError = nil }
        } message: { Text(saveError ?? "") }
    }

    private var header: some View {
        HStack(spacing: Space.s3) {
            Button { step -= 1 } label: {
                Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: Space.tapMin, height: Space.tapMin)
            }
            .accessibilityLabel("Back")
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.accent).frame(width: geo.size.width * Double(step) / Double(questionCount))
                }
            }
            .frame(height: 4)
            Text("\(step) of \(questionCount)").font(.footnote.monospacedDigit()).foregroundStyle(Theme.ink2)
        }
        .padding(.horizontal, Space.s4)
        .padding(.top, Space.s2)
    }

    @ViewBuilder private var page: some View {
        switch step {
        case 0: WelcomePage()
        case 1: GoalQuestion(answers: $answers)
        case 2: DaysQuestion(answers: $answers)
        case 3: EquipmentQuestion(answers: $answers)
        case 4: SessionQuestion(answers: $answers)
        case 5: EatingQuestion(answers: $answers)
        case 6: WorkHoursQuestion(answers: $answers)
        case 7: FocusQuestion(answers: $answers)
        case 8: SleepQuestion(answers: $answers)
        case 9: ConnectionsPage()
        default: PlanReviewPage(plan: PlanBuilder.build(answers), answers: answers)
        }
    }

    private var footer: some View {
        VStack(spacing: Space.s2) {
            Button(primaryTitle) { advance() }
                .buttonStyle(.filled(Theme.accent, large: true))
                .sensoryFeedback(.selection, trigger: step)
            if step == lastStep {
                Button("Change Answers") { step = 1 }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: Space.tapMin)
            }
        }
        .padding(.horizontal, Space.s4)
        .padding(.bottom, Space.s2)
    }

    private var primaryTitle: String {
        switch step {
        case 0: "Let's Begin"
        case questionCount: "Write My Plan"
        case lastStep - 1: "Continue"
        case lastStep: "Start My Plan"
        default: "Next"
        }
    }

    private func advance() {
        guard step == lastStep else { step += 1; return }
        do {
            try PlanStore.apply(PlanBuilder.build(answers), answers: answers, to: context)
            Task { await NotificationService.requestAndSchedule() }
        } catch {
            saveError = error.localizedDescription
        }
    }
}

// MARK: - Shared pieces

struct QuestionTitle: View {
    let title: String
    let helper: String
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(title).font(.title2.bold()).foregroundStyle(Theme.ink)
            Text(helper).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .padding(.bottom, Space.s2)
    }
}

struct ChoiceRow: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s3) {
                if let symbol { IconTile(symbol: symbol, color: selected ? Theme.accent : Theme.ink2, size: 36) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(Theme.ink)
                    if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Theme.ink2) }
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.accent : Theme.glyph)
            }
            .padding(.horizontal, Space.s4)
            .frame(minHeight: subtitle == nil ? Space.row : Space.row2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.6) : .clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Binds a minutes-from-midnight Int to a Date for DatePicker.
extension Binding where Value == Int {
    var asTime: Binding<Date> {
        Binding<Date>(
            get: { DayPlanner.at(wrappedValue, on: .now, calendar: .current) },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}

struct TimeRow: View {
    let title: String
    @Binding var minutes: Int
    var body: some View {
        DatePicker(title, selection: $minutes.asTime, displayedComponents: .hourAndMinute)
            .font(.body)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Space.s4)
            .frame(minHeight: Space.row)
    }
}

struct InsetGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }
}

struct RowDivider: View {
    var inset: CGFloat = Space.s4
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, inset)
    }
}

// MARK: - Pages

struct WelcomePage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("Let's Get to Know You").font(.largeTitle.bold()).foregroundStyle(Theme.ink)
            Text("Eight short questions about training, eating, work and sleep. Then the app writes your first plan: a training split, meal and protein targets, focus time and three goals for the next 12 weeks.")
                .font(.body).foregroundStyle(Theme.ink2)
            Text("Everything stays editable, and nothing leaves your phone.")
                .font(.subheadline).foregroundStyle(Theme.ink3)
        }
    }
}

struct GoalQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "What's Your Main Goal?", helper: "This sets your rep ranges, protein and how the plan progresses.")
        ForEach(TrainingGoal.allCases) { goal in
            ChoiceRow(title: goal.title, symbol: goal.symbol, selected: answers.goal == goal) { answers.goal = goal }
        }
    }
}

struct DaysQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "How Many Days a Week Can You Train?", helper: "Pick what you can keep up on a busy week. Rest days count toward your streak.")
        HStack(spacing: Space.s2) {
            ForEach(2...6, id: \.self) { n in
                Button { answers.daysPerWeek = n } label: {
                    Text("\(n)")
                        .font(.metricMD)
                        .foregroundStyle(answers.daysPerWeek == n ? Theme.onTint : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(answers.daysPerWeek == n ? Theme.accent : Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(n) days")
            }
        }
        .sensoryFeedback(.selection, trigger: answers.daysPerWeek)
        ListLabel(text: "When Do You Like to Train?")
        ForEach(InterviewAnswers.TrainingTime.allCases) { t in
            ChoiceRow(title: t.title, selected: answers.trainingTime == t) { answers.trainingTime = t }
        }
    }
}

struct EquipmentQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "Where Do You Train?", helper: "The app picks exercises you can do with what you have.")
        ForEach(Equipment.allCases) { e in
            ChoiceRow(title: e.title, symbol: e.symbol, selected: answers.equipment == e) { answers.equipment = e }
        }
    }
}

struct SessionQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "How Long Is a Session?", helper: "Including warm-up and rest between sets.")
        ForEach([30, 45, 60, 75], id: \.self) { m in
            ChoiceRow(title: m.minutesText, subtitle: "\(PlanBuilder.exerciseCount(for: m)) exercises", selected: answers.sessionMinutes == m) {
                answers.sessionMinutes = m
            }
        }
    }
}

struct EatingQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "How Do You Eat?", helper: "Your weight sets protein and water targets. Calories are optional.")
        InsetGroup {
            HStack {
                Text("Body Weight").foregroundStyle(Theme.ink)
                Spacer()
                Text("\(answers.bodyWeightKg, specifier: "%.0f") kg").font(.metricSM).foregroundStyle(Theme.ink)
                Stepper("Body Weight", value: $answers.bodyWeightKg, in: 35...200, step: 1).labelsHidden()
            }
            .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
            RowDivider()
            HStack {
                Text("Meals a Day").foregroundStyle(Theme.ink)
                Spacer()
                Picker("Meals a Day", selection: $answers.mealsPerDay) {
                    Text("3").tag(3)
                    Text("4").tag(4)
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
            }
            .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
            RowDivider()
            Toggle("Track Protein", isOn: $answers.tracksProtein)
                .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
            RowDivider()
            Toggle("Track Calories", isOn: $answers.tracksCalories)
                .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
        }
        .tint(Theme.accent)
        .foregroundStyle(Theme.ink)
    }
}

struct WorkHoursQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "When Do You Work?", helper: "Focus blocks are placed in the open time inside these hours.")
        InsetGroup {
            TimeRow(title: "Start", minutes: $answers.workStart)
            RowDivider()
            TimeRow(title: "End", minutes: $answers.workEnd)
        }
    }
}

struct FocusQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "What Kinds of Work Need Focus?", helper: "Work is planned as time, not tasks. Set the hours a week for each kind.")
        InsetGroup {
            ForEach($answers.focusKinds) { $kind in
                HStack(spacing: Space.s3) {
                    TextField("Kind of Work", text: $kind.name)
                        .foregroundStyle(Theme.ink)
                    Text("\(kind.weeklyHours) h").font(.metricSM).foregroundStyle(Theme.work)
                    Stepper("Hours", value: $kind.weeklyHours, in: 0...40).labelsHidden()
                }
                .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
                if kind.id != answers.focusKinds.last?.id { RowDivider() }
            }
        }
        Button {
            answers.focusKinds.append(.init(name: "", weeklyHours: 2))
        } label: {
            Label("Add Kind of Work", systemImage: "plus.circle.fill")
                .font(.body).frame(minHeight: Space.tapMin)
        }
        .disabled(answers.focusKinds.count >= 6)
    }
}

struct SleepQuestion: View {
    @Binding var answers: InterviewAnswers
    var body: some View {
        QuestionTitle(title: "When Do You Wake and Sleep?", helper: "Sets meal times, the morning plan and the evening review.")
        InsetGroup {
            TimeRow(title: "Wake Up", minutes: $answers.wakeTime)
            RowDivider()
            TimeRow(title: "Go to Sleep", minutes: $answers.sleepTime)
        }
    }
}
