import DesignSystem
import Domain
import SwiftUI

/// The plan, opening with where it leads. Every number says where it comes from.
struct PlanReviewPage: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        let plan = PlanBuilder.build(answers)
        VStack(alignment: .leading, spacing: Space.s1) {
            Overline(String(localized: "Your Plan"))
            Text(headline(plan)).font(.title.bold()).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            Text(subline(plan)).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .padding(.bottom, Space.s2)

        if answers.hasHealthLimit == true {
            Card {
                HStack(spacing: Space.s2) {
                    SignalDot()
                    Overline(String(localized: "Before You Start"))
                }
                Text("Show this plan to your doctor first. It starts at the easiest level.").font(.subheadline).foregroundStyle(Theme.ink)
            }
        }

        InsetGroup {
            section(String(localized: "Calories"), "\(Int(plan.energy.targetKcal).formatted()) kcal", caloriesReason(plan.energy)) {
                if answers.asksPace { paceControl }
            }
            RowDivider()
            section(String(localized: "Protein"), proteinTitle(plan), proteinReason) {}
            RowDivider()
            let split = String(localized: "\(Content.text(plan.splitName)) · \(answers.trainingDays.count) days")
            section(String(localized: "Training"), split, trainingReason(plan)) {}
            if !plan.shortMuscles.isEmpty {
                let muscles = plan.shortMuscles.map { $0.localizedTitle.localizedLowercase }.formatted(.list(type: .and))
                Text("This time covers less than the full plan for \(muscles). One more day or 15 more minutes reaches it.")
                    .font(.footnote).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s4).padding(.bottom, Space.s3)
            }
            RowDivider()
            section(String(localized: "Every Day"), everyDayTitle(plan.nutrition), everyDayReason(plan.nutrition)) {}
        }

        YourWeekCard(answers: answers)
        mealsCard(plan)
        goalsCard(plan)

        Text("Dayvam gives general guidance, not medical advice.")
            .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
    }

    // MARK: Headline

    private func headline(_ plan: GeneratedPlan) -> String {
        let by = PlanDates.by(PlanDates.endDate)
        guard let weight = answers.weightKg, plan.energy.weeklyChangeKg != 0 else {
            return answers.goal == .getStronger
                ? String(localized: "Stronger \(by)", comment: "Plan headline: Stronger by 19 March")
                : String(localized: "A Steady 12 Weeks")
        }
        let target = WeightText().whole(plan.energy.weight(after: 12, from: weight))
        return String(localized: "plan.headline.weight", defaultValue: "\(target) \(by)", comment: "Plan headline: 96 kg by 19 March")
    }

    private func subline(_ plan: GeneratedPlan) -> String {
        let weekly = plan.energy.weeklyChangeKg
        if weekly < 0 { return String(localized: "About \(Measure.weeklyChange(weekly)) a week, keeping your strength.") }
        if weekly > 0 { return String(localized: "About \(Measure.weeklyChange(weekly)) a week, slowly enough to be mostly muscle.") }
        return answers.goal == .getStronger
            ? String(localized: "Your weight stays, your lifts go up.")
            : String(localized: "Regular training, enough protein and more steps.")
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
        let burned = String(localized: "You use about \(Int((energy.maintenanceKcal / 50).rounded() * 50).formatted()) a day.")
        let gap = (Int(abs(energy.targetKcal - energy.maintenanceKcal) / 50 + 0.5) * 50).formatted()
        if energy.weeklyChangeKg < 0 {
            let limit = energy.limit == .floor ? " " + String(localized: "This is the lowest that still feeds you enough.") : ""
            return burned + " " + String(localized: "\(gap) less loses about \(Measure.weeklyChange(energy.weeklyChangeKg)) a week.") + limit
        }
        if energy.weeklyChangeKg > 0 { return burned + " " + String(localized: "\(gap) more is enough to build muscle.") }
        return burned + " " + String(localized: "Eating the same keeps your weight.")
    }

    private func proteinTitle(_ plan: GeneratedPlan) -> String {
        let each = Int(((plan.nutrition.proteinG / Double(plan.meals.count)) / 5).rounded() * 5)
        return String(localized: "\(Int(plan.nutrition.proteinG)) g · \(plan.meals.count) meals of about \(each) g")
    }

    private var proteinReason: String {
        guard let body = answers.body(), let goal = answers.goal else { return "" }
        let perKg = NutritionPlan.proteinPerKg(goal: goal, pace: answers.effectivePace).formatted()
        guard body.referenceWeightKg < body.weightKg else { return String(localized: "\(perKg) g per kg of your body weight.") }
        return String(localized: "\(perKg) g per kg, counted on \(WeightText().whole(body.referenceWeightKg)), because body fat needs very little.")
    }

    private func trainingReason(_ plan: GeneratedPlan) -> String {
        let times = plan.trainingTimes.map(Clock.timeText).formatted(.list(type: .or))
        var text = String(localized: "\(answers.sessionMinutes) min at \(times).") + " "
            + String(localized: "\(plan.scheme.weeklySets) hard sets per muscle a week.")
        let items = plan.routines.flatMap(\.items)
        if items.contains(where: { $0.startWeightKg == nil && ExerciseLibrary.byKey($0.exerciseKey)?.isWeighted == true }) {
            text += " " + String(localized: "Your first sessions find the right weights.")
        }
        return text
    }

    private func everyDayTitle(_ n: NutritionPlan) -> String {
        String(localized: "\(n.stepGoal.formatted()) steps · \(Measure.liters(n.waterRestDayMl)) water")
    }

    private func everyDayReason(_ n: NutritionPlan) -> String {
        let water = String(localized: "Half a liter more water on training days.")
        guard let average = answers.averageSteps else { return water }
        let more = n.stepGoal - average
        let now = more > 0 ? String(localized: "You walk about \(average.formatted()) now.") : String(localized: "Keep the steps you already walk.")
        return now + " " + water
    }

    // MARK: Meals and goals

    private func mealsCard(_ plan: GeneratedPlan) -> some View {
        Card {
            Overline(String(localized: "Meals"))
            ForEach(plan.meals, id: \.name) { meal in
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    Text(Clock.timeText(meal.time)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Content.text(meal.name)).font(.body).foregroundStyle(Theme.ink)
                        Text(Content.text(meal.detail)).font(.footnote).foregroundStyle(Theme.ink2)
                    }
                    Spacer(minLength: 0)
                }
            }
            Text("Ideas change every day, with portions in grams.").font(.footnote).foregroundStyle(Theme.ink2)
        }
    }

    private func goalsCard(_ plan: GeneratedPlan) -> some View {
        Card {
            Overline(String(localized: "Goals for 12 Weeks"))
            ForEach(Array(plan.goals.enumerated()), id: \.offset) { i, goal in
                HStack(alignment: .top, spacing: Space.s3) {
                    Text("\(i + 1)").font(.metricSM).foregroundStyle(Theme.ink2).frame(width: 16)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(GoalText.show(goal.title)).font(.headline).foregroundStyle(Theme.ink)
                        Text(GoalText.show(goal.detail)).font(.subheadline).foregroundStyle(Theme.ink2)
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
            Text(step.isAnswered(answers) ? value(step) : String(localized: "Add"))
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
        case .body: String(localized: "Body")
        case .goal: String(localized: "Main Goal")
        case .pace: String(localized: "Pace")
        case .health: String(localized: "Health")
        case .experience: String(localized: "Experience")
        case .days: String(localized: "Training Days")
        case .session: String(localized: "Session")
        case .equipment: String(localized: "Equipment")
        case .joints: String(localized: "Go Easy On")
        case .lifts: String(localized: "Lifts You Know")
        case .eating: String(localized: "Eating")
        case .meals: String(localized: "Meals")
        case .work: String(localized: "Work")
        case .focus: String(localized: "Focus Time")
        case .sleep: String(localized: "Sleep")
        case .welcome, .connections, .plan, .answers: ""
        }
    }

    private func value(_ step: OnboardingStep) -> String {
        func weekdays(_ days: Set<Int>) -> String { PlanBuilder.ordered(days).map(Weekday.short).joined(separator: ", ") }
        return switch step {
        case .body: [answers.heightCm.map(Measure.height), answers.weightKg.map(Measure.weight)].compactMap(\.self).joined(separator: ", ")
        case .goal: answers.goal?.title ?? ""
        case .pace: answers.effectivePace.title
        case .health: answers.hasHealthLimit == true ? String(localized: "Doctor first") : String(localized: "No limits")
        case .experience: answers.experience?.title ?? ""
        case .days: weekdays(answers.trainingDays)
        case .session: answers.sessionMinutes.minutesText
        case .equipment: Equipment.allCases.filter(answers.equipment.contains).map(\.title).formatted(.list(type: .and))
        case .joints:
            answers.carefulJoints.isEmpty
                ? String(localized: "Nothing", comment: "No joint to go easy on")
                : Joint.allCases.filter(answers.carefulJoints.contains).map(\.title).formatted(.list(type: .and))
        case .lifts: answers.knownLifts.isEmpty ? String(localized: "None Yet", comment: "No known lifts") : answers.knownLifts.count.formatted()
        case .eating: answers.eating?.title ?? ""
        case .meals: answers.mealsPerDay.map { String(localized: "\($0) a day") } ?? ""
        case .work: "\(Clock.timeText(answers.workStart))–\(Clock.timeText(answers.workEnd))"
        case .focus: String(localized: "\(answers.focusKinds.reduce(0) { $0 + $1.weeklyHours }) h a week")
        case .sleep: "\(Clock.timeText(answers.sleepTime))–\(Clock.timeText(answers.wakeTime))"
        case .welcome, .connections, .plan, .answers: ""
        }
    }
}
