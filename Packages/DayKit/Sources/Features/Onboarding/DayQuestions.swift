import DesignSystem
import Domain
import SwiftUI

struct EatingQuestion: View {
    @Binding var answers: InterviewAnswers
    let chosen: () -> Void

    var body: some View {
        QuestionTitle(title: "How Do You Eat?", helper: "Meal ideas follow this, with portions that fit your calories and protein.")
        ForEach(EatingPattern.allCases) { pattern in
            ChoiceRow(title: pattern.title, selected: answers.eating == pattern) {
                answers.eating = pattern
                chosen()
            }
        }
    }
}

struct MealsQuestion: View {
    @Binding var answers: InterviewAnswers
    let chosen: () -> Void

    var body: some View {
        QuestionTitle(title: "How Many Meals a Day?", helper: "Count snacks. Protein is split evenly, so three or four meals keep each one a normal size.")
        ForEach(2...5, id: \.self) { count in
            ChoiceRow(title: String(localized: "\(count) Meals"), subtitle: subtitle(count), selected: answers.mealsPerDay == count) {
                answers.mealsPerDay = count
                chosen()
            }
        }
    }

    private func subtitle(_ count: Int) -> String {
        let nutrition = PlanBuilder.build(answers).nutrition
        return String(localized: "About \(Int((nutrition.proteinG / Double(count)).rounded())) g protein each")
    }
}

struct WorkHoursQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "When Do You Work?", helper: "Focus blocks go into the open time inside these hours.")
        WeekdayPicker(days: $answers.workDays)
        InsetGroup {
            TimeRow(title: String(localized: "Start", comment: "Work start time"), minutes: $answers.workStart)
            RowDivider()
            TimeRow(title: String(localized: "End", comment: "Work end time"), minutes: $answers.workEnd)
        }
        if answers.workDays.isEmpty {
            Text("Choose at least one day.").font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
        } else if answers.workEnd <= answers.workStart {
            Text("The end has to be after the start.").font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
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
                    TextField("Kind of Work", text: Binding(get: { Content.text($kind.wrappedValue.name) }, set: { $kind.wrappedValue.name = $0 }))
                        .foregroundStyle(Theme.ink)
                    Picker("Hours a Week", selection: $kind.weeklyHours) {
                        ForEach(0...40, id: \.self) { Text("\($0) h").tag($0) }
                    }
                    .labelsHidden()
                    .tint(Theme.ink)
                }
                .padding(.leading, Space.s4).padding(.trailing, Space.s1).frame(minHeight: Space.row)
                if kind.id != answers.focusKinds.last?.id { RowDivider() }
            }
        }
        Button {
            answers.focusKinds.append(.init(name: "", weeklyHours: 2))
        } label: {
            Label("Add Kind of Work", systemImage: "plus.circle.fill")
                .font(.body).foregroundStyle(Theme.ink).frame(minHeight: Space.tapMin)
        }
        .disabled(answers.focusKinds.count >= 6)
    }
}

struct SleepQuestion: View {
    @Binding var draft: OnboardingDraft

    var body: some View {
        QuestionTitle(
            title: "When Do You Wake and Sleep?",
            helper: draft.fromHealth.contains(.sleep)
                ? "From your last weeks in Apple Health. Meals and training are placed around it."
                : "Meals and training are placed around your sleep."
        )
        InsetGroup {
            TimeRow(title: String(localized: "Wake Up"), minutes: $draft.answers.wakeTime)
            RowDivider()
            TimeRow(title: String(localized: "Go to Sleep"), minutes: $draft.answers.sleepTime)
        }
        if draft.answers.sleepWindowMinutes < 7 * 60 {
            Card {
                HStack(spacing: Space.s2) {
                    SignalDot()
                    Overline(String(localized: "Only \(draft.answers.sleepWindowMinutes.minutesText) in Bed"))
                }
                Text("Under seven hours makes it harder to recover and to lose fat. If you can, move one of these times.")
                    .font(.subheadline).foregroundStyle(Theme.ink2)
            }
        }
    }
}
