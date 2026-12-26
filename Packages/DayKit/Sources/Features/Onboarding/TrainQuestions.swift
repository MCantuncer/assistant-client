import DesignSystem
import Domain
import SwiftUI

struct HealthLimitQuestion: View {
    @Binding var answers: InterviewAnswers
    let chosen: () -> Void

    var body: some View {
        QuestionTitle(title: "Before You Train", helper: "Does any of these apply to you?")
        InsetGroup {
            let items = [
                String(localized: "A heart condition"), String(localized: "Chest pain when you exert yourself"),
                String(localized: "Pregnancy"), String(localized: "A limit set by your doctor")
            ]
            ForEach(items, id: \.self) { item in
                HStack(spacing: Space.s3) {
                    Circle().fill(Theme.glyph).frame(width: 5, height: 5)
                    Text(item).font(.body).foregroundStyle(Theme.ink)
                    Spacer()
                }
                .padding(.horizontal, Space.s4).frame(minHeight: Space.tapMin)
            }
        }
        .padding(.bottom, Space.s1)
        ChoiceRow(title: String(localized: "None of These"), selected: answers.hasHealthLimit == false) {
            answers.hasHealthLimit = false
            chosen()
        }
        ChoiceRow(
            title: String(localized: "One or More Apply"),
            subtitle: String(localized: "You start easy. Clear the plan with your doctor first."),
            selected: answers.hasHealthLimit == true
        ) {
            answers.hasHealthLimit = true
            chosen()
        }
        Text("Dayvam gives general guidance, not medical advice.")
            .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
    }
}

struct ExperienceQuestion: View {
    @Binding var answers: InterviewAnswers
    let chosen: () -> Void

    var body: some View {
        QuestionTitle(title: "How Long Have You Been Lifting?", helper: "Count the time you trained most weeks, not the first time you tried.")
        ForEach(Experience.allCases) { level in
            ChoiceRow(title: level.title, subtitle: level.detail, selected: answers.experience == level) {
                answers.experience = level
                chosen()
            }
        }
    }
}

struct DaysQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "Which Days Can You Train?", helper: "Pick the days you can keep on a busy week. Rest days count toward your streak.")
        WeekdayPicker(days: $answers.trainingDays)
        if (2...6).contains(answers.trainingDays.count) {
            if answers.trainingLevel == .new, answers.trainingDays.count > 4 { newLifterCard }
            YourWeekCard(answers: answers)
        } else {
            Text(answers.trainingDays.count < 2
                ? String(localized: "Choose at least two days.")
                : String(localized: "Keep one day free, so your body can recover."))
                .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
        }
    }

    private var newLifterCard: some View {
        Card {
            HStack(spacing: Space.s2) {
                SignalDot()
                Overline(String(localized: "Four Is Enough to Start"))
            }
            Text("In the first months you grow as much on four days as on \(answers.trainingDays.count), and joints get time to adapt. Walk on the other days.")
                .font(.subheadline).foregroundStyle(Theme.ink2)
            Button("Use 4 Days") {
                withAnimation(.snappy) { answers.trainingDays = PlanBuilder.spread(answers.trainingDays, to: 4) }
            }
            .buttonStyle(.gray)
            Text("Or keep your days and press Next.").font(.footnote).foregroundStyle(Theme.ink2)
        }
    }
}

/// Seven toggles, starting on the first day of the user's week.
struct WeekdayPicker: View {
    @Binding var days: Set<Int>

    private var order: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(order, id: \.self) { day in
                let on = days.contains(day)
                Button {
                    if on { days.remove(day) } else { days.insert(day) }
                } label: {
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? Theme.onInk : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(on ? Theme.ink : Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.standaloneWeekdaySymbols[day - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: days)
    }
}

/// The split the chosen days turn into.
struct YourWeekCard: View {
    let answers: InterviewAnswers

    var body: some View {
        let plan = PlanBuilder.build(answers)
        Card {
            Overline(String(localized: "Your Week"))
            Text(Content.text(plan.splitName)).font(.title3.bold()).foregroundStyle(Theme.ink)
            Text(Split.reason(plan.routines.map(\.name))).font(.subheadline).foregroundStyle(Theme.ink2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: min(answers.trainingDays.count, 4)), spacing: 6) {
                ForEach(PlanBuilder.ordered(answers.trainingDays), id: \.self) { day in
                    VStack(spacing: 2) {
                        Text(Weekday.short(day)).font(.caption2).foregroundStyle(Theme.ink2)
                        Text(Content.text(plan.routines.first { $0.weekdays.contains(day) }?.name ?? ""))
                            .font(.caption.weight(.semibold)).foregroundStyle(Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }
}

struct SessionQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "How Long, and When?", helper: "Length includes the warm-up and rest between sets.")
        HStack(spacing: 6) {
            ForEach([30, 45, 60, 75, 90], id: \.self) { minutes in
                let on = answers.sessionMinutes == minutes
                Button { answers.sessionMinutes = minutes } label: {
                    VStack(spacing: 0) {
                        Text("\(minutes)").font(.metricMD)
                        Text("min").font(.caption2)
                    }
                    .foregroundStyle(on ? Theme.onInk : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(on ? Theme.ink : Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(minutes) minutes")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: answers.sessionMinutes)
        ListLabel(String(localized: "When Can You Train? Choose All That Work."))
        ForEach(InterviewAnswers.TrainingTime.allCases) { time in
            ChoiceRow(title: time.title, selected: answers.trainingTimes.contains(time)) { answers.trainingTimes.toggle(time) }
        }
    }
}

struct EquipmentQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "What Can You Train With?", helper: "Choose all that apply. The app picks the best exercises from what you have.")
        ForEach(Equipment.allCases) { item in
            ChoiceRow(title: item.title, symbol: item.symbol, selected: answers.equipment.contains(item)) { answers.equipment.toggle(item) }
        }
    }
}

struct JointsQuestion: View {
    @Binding var answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "Anything to Go Easy On?", helper: "Exercises that load it are swapped for ones that do not.")
        ForEach(Joint.allCases) { joint in
            ChoiceRow(title: joint.title, selected: answers.carefulJoints.contains(joint)) {
                if answers.carefulJoints.remove(joint) == nil { answers.carefulJoints.insert(joint) }
            }
        }
        ChoiceRow(title: String(localized: "Nothing", comment: "No joint to go easy on"), selected: answers.carefulJoints.isEmpty) {
            answers.carefulJoints = []
        }
    }
}

/// Weight and reps for lifts the user already does. Every row is optional.
struct KnownLiftsQuestion: View {
    @Binding var answers: InterviewAnswers
    @State private var editing: ExerciseTemplate?

    var body: some View {
        let lifts = StartWeight.lifts(for: answers)
        QuestionTitle(
            title: "Which Lifts Do You Know?",
            helper: "A weight you lifted lately and the most reps you got. Leave the rest empty: your first session finds them."
        )
        InsetGroup {
            ForEach(lifts, id: \.key) { lift in
                row(lift)
                if lift.key != lifts.last?.key { RowDivider() }
            }
        }
        .sheet(item: $editing) { lift in
            NumberPadSheet(
                title: Content.text(lift.name), value: answers.knownLifts[lift.key]?.weightKg, units: NumberEntry.Unit.weight, range: 5...400
            ) { weight in
                answers.knownLifts[lift.key] = .init(weightKg: weight, reps: answers.knownLifts[lift.key]?.reps ?? 5)
            }
        }
    }

    private func row(_ lift: ExerciseTemplate) -> some View {
        HStack(spacing: Space.s2) {
            Text(Content.text(lift.name)).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            if let known = answers.knownLifts[lift.key] {
                Button(Measure.weight(known.weightKg)) { editing = lift }
                    .font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                Picker("Reps", selection: Binding(get: { known.reps }, set: { answers.knownLifts[lift.key]?.reps = $0 })) {
                    ForEach(1...12, id: \.self) { Text("× \($0)").tag($0) }
                }
                .labelsHidden().tint(Theme.ink)
                Button { answers.knownLifts[lift.key] = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.glyph).frame(width: 32, height: Space.tapMin)
                }
                .accessibilityLabel("Clear \(Content.text(lift.name))")
            } else {
                Button("Add") { editing = lift }
                    .font(.body.weight(.semibold)).foregroundStyle(Theme.ink2)
                    .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, Space.s4).padding(.trailing, Space.s2)
        .frame(minHeight: Space.row)
    }
}

extension Set {
    /// Adds or removes an answer, but never removes the last one.
    mutating func toggle(_ element: Element) {
        if contains(element) {
            if count > 1 { remove(element) }
        } else {
            insert(element)
        }
    }
}
