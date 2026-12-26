import DesignSystem
import Domain
import SwiftUI

struct GoalQuestion: View {
    @Binding var answers: InterviewAnswers
    let chosen: () -> Void

    private var recommendation: GoalRecommendation? {
        answers.body().flatMap { GoalRecommendation.make(body: $0, experience: answers.experience) }
    }
    private var allowsDeficit: Bool { answers.body()?.allowsDeficit ?? true }

    var body: some View {
        QuestionTitle(title: "What Is Your Main Goal?", helper: "One goal leads the plan. It sets calories, rep ranges and your 12-week goals.")

        if let recommendation {
            Card {
                HStack(spacing: Space.s2) {
                    SignalDot()
                    Overline(String(localized: "Recommended for You"))
                }
                Text(recommendation.goal == .loseFat ? String(localized: "Lose Fat, Keep Muscle") : recommendation.goal.title)
                    .font(.title3.bold()).foregroundStyle(Theme.ink)
                Text(reason(recommendation.goal)).font(.subheadline).foregroundStyle(Theme.ink2)
                Button(answers.goal == recommendation.goal ? String(localized: "Selected") : String(localized: "Use This")) {
                    answers.pace = recommendation.pace
                    choose(recommendation.goal)
                }
                .buttonStyle(.filled())
            }
            .padding(.bottom, Space.s1)
        }

        ForEach(TrainingGoal.allCases.filter { $0 != recommendation?.goal && ($0 != .loseFat || allowsDeficit) }) { goal in
            ChoiceRow(title: goal.title, subtitle: goal.detail, selected: answers.goal == goal) { choose(goal) }
        }

        if !allowsDeficit {
            Text("Losing fat is not offered under 18 or at a low body weight. Build Muscle and Stay Fit give you enough to eat.")
                .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
        }
    }

    private func choose(_ goal: TrainingGoal) {
        answers.goal = goal
        chosen()
    }

    private func reason(_ goal: TrainingGoal) -> String {
        if goal == .buildMuscle { return String(localized: "At your height and weight, eating a little more and lifting gives the biggest change.") }
        let base = String(localized: "At your height and weight this gives the biggest change. You keep lifting heavy, so strength stays.")
        guard let bmi = answers.body()?.bmi, bmi < 30 else { return base }
        return base + " " + String(localized: "If much of your weight is muscle, pick another goal.")
    }
}

struct PaceQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(
            title: "How Fast?",
            helper: answers.goal == .loseFat
                ? "Slower is easier to keep up and protects muscle. You can change this any time."
                : "Slower gains hold less fat. You can change this any time."
        )
        ForEach(answers.allowedPaces) { pace in
            let energy = PlanBuilder.build(answers.with(pace)).energy
            ChoiceRow(
                title: pace.title,
                subtitle: String(localized: "\(Measure.weeklyChange(energy.weeklyChangeKg)) a week · about \(Int(energy.targetKcal).formatted()) kcal"),
                trailing: answers.weightKg.map { (WeightText().whole(energy.weight(after: 12, from: $0)), PlanDates.by(PlanDates.endDate, short: true)) },
                selected: answers.effectivePace == pace
            ) { answers.pace = pace }
        }
        if let limited = limitNote {
            Text(limited).font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
        }
    }

    /// Shown when the calorie floor makes a pace slower than its name promises.
    private var limitNote: String? {
        let limited = answers.allowedPaces.first { PlanBuilder.build(answers.with($0)).energy.limit == .floor }
        guard let limited else { return nil }
        let weekly = PlanBuilder.build(answers.with(limited)).energy.weeklyChangeKg
        return String(localized: "\(limited.title) is limited to \(Measure.weeklyChange(weekly)) a week for you, so you always eat enough.")
    }
}

extension InterviewAnswers {
    func with(_ pace: Pace) -> InterviewAnswers {
        var copy = self
        copy.pace = pace
        return copy
    }
}
