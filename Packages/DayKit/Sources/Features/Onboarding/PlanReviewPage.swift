import DesignSystem
import Domain
import SwiftUI

/// The plan, opening with where it leads. Every number says where it comes from.
struct PlanReviewPage: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        let plan = PlanBuilder.build(answers)
        VStack(alignment: .leading, spacing: Space.s1) {
            Overline("Your Plan")
            Text(headline(plan)).font(.title.bold()).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            Text(subline(plan)).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .padding(.bottom, Space.s2)

        if answers.hasHealthLimit == true {
            Card {
                HStack(spacing: Space.s2) {
                    SignalDot()
                    Overline("Before You Start")
                }
                Text("Show this plan to your doctor first. It starts at the easiest level.").font(.subheadline).foregroundStyle(Theme.ink)
            }
        }

        InsetGroup {
            section("Calories", "\(Int(plan.energy.targetKcal).formatted()) kcal", caloriesReason(plan.energy)) {
                if answers.asksPace { paceControl }
            }
            RowDivider()
            section("Protein", proteinTitle(plan), proteinReason) {}
            RowDivider()
            section("Training", "\(plan.splitName) · \(answers.trainingDays.count) days", trainingReason(plan)) {}
            if !plan.shortMuscles.isEmpty {
                let muscles = plan.shortMuscles.map { $0.title.lowercased() }.formatted()
                Text("This time covers less than the full plan for \(muscles). One more day or 15 more minutes reaches it.")
                    .font(.footnote).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s4).padding(.bottom, Space.s3)
            }
            RowDivider()
            section("Every Day", everyDayTitle(plan.nutrition), everyDayReason(plan.nutrition)) {}
        }

        YourWeekCard(answers: answers)
        mealsCard(plan)
        goalsCard(plan)

        Text("Dayvam gives general guidance, not medical advice.")
            .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
    }

    // MARK: Headline

    private func headline(_ plan: GeneratedPlan) -> String {
        let date = PlanDates.end(short: false)
        guard let weight = answers.weightKg, plan.energy.weeklyChangeKg != 0 else {
            return answers.goal == .getStronger ? "Stronger by \(date)" : "A Steady 12 Weeks"
        }
        return "\(WeightText().whole(plan.energy.weight(after: 12, from: weight))) by \(date)"
    }

    private func subline(_ plan: GeneratedPlan) -> String {
        let weekly = plan.energy.weeklyChangeKg
        if weekly < 0 { return "About \(Measure.weeklyChange(weekly)) a week, keeping your strength." }
        if weekly > 0 { return "About \(Measure.weeklyChange(weekly)) a week, slowly enough to be mostly muscle." }
        return answers.goal == .getStronger ? "Your weight stays, your lifts go up." : "Regular training, enough protein and more steps."
    }

    // MARK: Numbers

    private func section(_ title: String, _ value: String, _ reason: String, @ViewBuilder extra: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Overline(title)
            Text(value).font(.headline).foregroundStyle(Theme.ink)
            Text(reason).font(.footnote).foregroundStyle(Theme.ink2)
            extra()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s3)
    }

    private var paceControl: some View {
        HStack(spacing: 6) {
            ForEach(answers.allowedPaces) { pace in
                let on = answers.effectivePace == pace
                Button { answers.pace = pace } label: {
                    Text(pace.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(on ? Theme.onInk : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(on ? Theme.ink : Theme.fill, in: Capsule())
                        .contentShape(Capsule().inset(by: -4))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.top, 6)
        .sensoryFeedback(.selection, trigger: answers.pace)
    }

    private func caloriesReason(_ energy: EnergyPlan) -> String {
        let burned = "You use about \(Int((energy.maintenanceKcal / 50).rounded() * 50).formatted()) a day."
        let gap = Int(abs(energy.targetKcal - energy.maintenanceKcal) / 50 + 0.5) * 50
        if energy.weeklyChangeKg < 0 {
            let limit = energy.limit == .floor ? " This is the lowest that still feeds you enough." : ""
            return "\(burned) \(gap) less loses about \(Measure.weeklyChange(energy.weeklyChangeKg)) a week.\(limit)"
        }
        if energy.weeklyChangeKg > 0 { return "\(burned) \(gap) more is enough to build muscle." }
        return "\(burned) Eating the same keeps your weight."
    }

    private func proteinTitle(_ plan: GeneratedPlan) -> String {
        let each = Int(((plan.nutrition.proteinG / Double(plan.meals.count)) / 5).rounded() * 5)
        return "\(Int(plan.nutrition.proteinG)) g · \(plan.meals.count) meals of about \(each) g"
    }

    private var proteinReason: String {
        guard let body = answers.body(), let goal = answers.goal else { return "" }
        let perKg = NutritionPlan.proteinPerKg(goal: goal, pace: answers.effectivePace).formatted()
        let counted = body.referenceWeightKg < body.weightKg
            ? "counted on \(WeightText().whole(body.referenceWeightKg)), because body fat needs very little"
            : "of your body weight"
        return "\(perKg) g per kg, \(counted)."
    }

    private func trainingReason(_ plan: GeneratedPlan) -> String {
        let times = plan.trainingTimes.map(Clock.timeText).formatted(.list(type: .or))
        var text = "\(answers.sessionMinutes) min at \(times). \(plan.scheme.weeklySets) hard sets per muscle a week."
        let items = plan.routines.flatMap(\.items)
        if items.contains(where: { $0.startWeightKg == nil && ExerciseLibrary.byKey($0.exerciseKey)?.isWeighted == true }) {
            text += " Your first sessions find the right weights."
        }
        return text
    }

    private func everyDayTitle(_ n: NutritionPlan) -> String {
        "\(n.stepGoal.formatted()) steps · \(Measure.liters(n.waterRestDayMl)) water"
    }

    private func everyDayReason(_ n: NutritionPlan) -> String {
        let water = "Half a liter more water on training days."
        guard let average = answers.averageSteps else { return water }
        let more = n.stepGoal - average
        return more > 0 ? "You walk about \(average.formatted()) now. \(water)" : "Keep the steps you already walk. \(water)"
    }

    // MARK: Meals and goals

    private func mealsCard(_ plan: GeneratedPlan) -> some View {
        Card {
            Overline("Meals")
            ForEach(plan.meals, id: \.name) { meal in
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    Text(Clock.timeText(meal.time)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meal.name).font(.body).foregroundStyle(Theme.ink)
                        Text(meal.detail).font(.footnote).foregroundStyle(Theme.ink2)
                    }
                    Spacer(minLength: 0)
                }
            }
            Text("Ideas change every day, with portions in grams.").font(.footnote).foregroundStyle(Theme.ink2)
        }
    }

    private func goalsCard(_ plan: GeneratedPlan) -> some View {
        Card {
            Overline("Goals for 12 Weeks")
            ForEach(Array(plan.goals.enumerated()), id: \.offset) { i, goal in
                HStack(alignment: .top, spacing: Space.s3) {
                    Text("\(i + 1)").font(.metricSM).foregroundStyle(Theme.ink2).frame(width: 16)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.title).font(.headline).foregroundStyle(Theme.ink)
                        Text(goal.detail).font(.subheadline).foregroundStyle(Theme.ink2)
                    }
                }
            }
        }
    }
}

/// Every answer on one screen; a row opens its question and comes straight back.
struct AnswersPage: View {
    let answers: InterviewAnswers
    let open: (OnboardingStep) -> Void

    var body: some View {
        QuestionTitle(title: "Your Answers", helper: "Tap one to change it. The plan follows.")
        ForEach(OnboardingStep.Chapter.allCases, id: \.self) { chapter in
            let steps = OnboardingStep.sequence(for: answers).filter { $0.chapter == chapter }
            InsetGroup {
                ForEach(steps, id: \.self) { step in
                    Button { open(step) } label: { row(step) }.buttonStyle(.plain)
                    if step != steps.last { RowDivider() }
                }
            }
        }
    }

    private func row(_ step: OnboardingStep) -> some View {
        HStack(spacing: Space.s3) {
            Text(title(step)).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            Text(step.isAnswered(answers) ? value(step) : "Add")
                .font(.subheadline).foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.trailing).lineLimit(2)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.glyph)
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s2)
        .frame(minHeight: Space.row)
        .contentShape(Rectangle())
    }

    private func title(_ step: OnboardingStep) -> String {
        switch step {
        case .body: "Body"
        case .goal: "Main Goal"
        case .pace: "Pace"
        case .health: "Health"
        case .experience: "Experience"
        case .days: "Training Days"
        case .session: "Session"
        case .equipment: "Equipment"
        case .joints: "Go Easy On"
        case .lifts: "Lifts You Know"
        case .eating: "Eating"
        case .meals: "Meals"
        case .work: "Work"
        case .focus: "Focus Time"
        case .sleep: "Sleep"
        case .welcome, .connections, .plan, .answers: ""
        }
    }

    private func value(_ step: OnboardingStep) -> String {
        func weekdays(_ days: Set<Int>) -> String { PlanBuilder.ordered(days).map(Weekday.short).joined(separator: ", ") }
        return switch step {
        case .body: [answers.heightCm.map(Measure.height), answers.weightKg.map(Measure.weight)].compactMap(\.self).joined(separator: ", ")
        case .goal: answers.goal?.title ?? ""
        case .pace: answers.effectivePace.title
        case .health: answers.hasHealthLimit == true ? "Doctor first" : "No limits"
        case .experience: answers.experience?.title ?? ""
        case .days: weekdays(answers.trainingDays)
        case .session: answers.sessionMinutes.minutesText
        case .equipment: Equipment.allCases.filter(answers.equipment.contains).map(\.title).joined(separator: ", ")
        case .joints: answers.carefulJoints.isEmpty ? "Nothing" : Joint.allCases.filter(answers.carefulJoints.contains).map(\.title).joined(separator: ", ")
        case .lifts: answers.knownLifts.isEmpty ? "None" : "\(answers.knownLifts.count)"
        case .eating: answers.eating?.title ?? ""
        case .meals: answers.mealsPerDay.map { "\($0) a day" } ?? ""
        case .work: "\(Clock.timeText(answers.workStart)) to \(Clock.timeText(answers.workEnd))"
        case .focus: "\(answers.focusKinds.reduce(0) { $0 + $1.weeklyHours }) h a week"
        case .sleep: "\(Clock.timeText(answers.sleepTime)) to \(Clock.timeText(answers.wakeTime))"
        case .welcome, .connections, .plan, .answers: ""
        }
    }
}
