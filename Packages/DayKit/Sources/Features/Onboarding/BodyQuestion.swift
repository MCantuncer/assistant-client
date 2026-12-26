import DesignSystem
import Domain
import Integrations
import SwiftUI

/// Sex, birth year, height, weight and daily movement: typed, or filled from Apple Health.
struct BodyQuestion: View {
    @Binding var draft: OnboardingDraft
    @Environment(HealthService.self) private var health
    @State private var sheet: Sheet? = LaunchOptions.opensNumberPad ? .weight : nil
    @State private var reading = false
    @State private var note: String?
    @State private var showsWhy = false

    private enum Sheet: String, Identifiable {
        case birthYear, height, weight, movement
        var id: String { rawValue }
    }

    private var answers: InterviewAnswers { draft.answers }

    var body: some View {
        QuestionTitle(title: "Let's Start With You", helper: "Your body numbers set calories, protein and water.")

        if health.isAvailable, draft.fromHealth.isEmpty {
            Button(reading ? String(localized: "Reading…") : String(localized: "Fill From Apple Health"), action: fill)
                .buttonStyle(.gray)
                .disabled(reading)
        }
        if let note { Text(note).font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1) }

        InsetGroup {
            Menu {
                ForEach(Sex.allCases) { sex in
                    Button(sex.title) { set(.sex) { $0.sex = sex } }
                }
            } label: {
                row(String(localized: "Sex"), value: answers.sex?.title, field: .sex)
            }
            .buttonStyle(.plain)
            RowDivider()
            button(.birthYear) { row(String(localized: "Birth Year"), value: answers.birthYear.map { String($0) }, field: .birthYear) }
            RowDivider()
            button(.height) { row(String(localized: "Height"), value: answers.heightCm.map(Measure.height), field: .height) }
            RowDivider()
            button(.weight) { row(String(localized: "Weight"), value: answers.weightKg.map(Measure.weight), field: .weight) }
            RowDivider()
            button(.movement) {
                let steps = answers.averageSteps.map { String(localized: "\($0.formatted()) steps") }
                row(String(localized: "Daily Movement"), value: steps ?? answers.movement?.title, field: .movement)
            }
        }
        .sheet(item: $sheet) { sheetContent($0) }

        Button { withAnimation(.snappy) { showsWhy.toggle() } } label: {
            HStack(spacing: Space.s1) {
                Text("Why we ask for sex and age")
                Image(systemName: showsWhy ? "chevron.up" : "chevron.right").imageScale(.small)
            }
            .font(.footnote).foregroundStyle(Theme.ink2).frame(minHeight: Space.tapMin)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.s1)
        if showsWhy {
            Text("Bodies use different amounts of energy at rest. The formula behind your calories needs sex and age as well as height and weight.")
                .font(.footnote).foregroundStyle(Theme.ink2).padding(.horizontal, Space.s1)
        }
    }

    private func row(_ title: String, value: String?, field: OnboardingDraft.HealthField) -> some View {
        HStack(spacing: Space.s2) {
            Text(title).font(.body).foregroundStyle(Theme.ink)
            if draft.fromHealth.contains(field) { Text("from Health").font(.caption).foregroundStyle(Theme.ink2) }
            Spacer()
            Text(value ?? String(localized: "Add")).font(.body.weight(.semibold)).foregroundStyle(value == nil ? Theme.ink2 : Theme.ink)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row)
        .contentShape(Rectangle())
    }

    private func button(_ target: Sheet, @ViewBuilder label: () -> some View) -> some View {
        Button { sheet = target } label: { label() }.buttonStyle(.plain)
    }

    @ViewBuilder private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .birthYear:
            BirthYearSheet(year: answers.birthYear) { year in set(.birthYear) { $0.birthYear = year } }
        case .height:
            NumberPadSheet(title: String(localized: "Height"), value: answers.heightCm, units: NumberEntry.Unit.height, range: 120...230) { value in
                set(.height) { $0.heightCm = value }
            }
        case .weight:
            NumberPadSheet(title: String(localized: "Weight"), value: answers.weightKg, units: NumberEntry.Unit.weight, range: 30...300) { value in
                set(.weight) { $0.weightKg = value }
            }
        case .movement:
            MovementSheet(selected: answers.movement) { movement in
                set(.movement) {
                    $0.movement = movement
                    $0.averageSteps = nil
                }
            }
        }
    }

    /// A value the user changes is no longer from Health.
    private func set(_ field: OnboardingDraft.HealthField, _ change: (inout InterviewAnswers) -> Void) {
        change(&draft.answers)
        draft.fromHealth.remove(field)
    }

    private func fill() {
        reading = true
        Task {
            let numbers = await health.readBody()
            apply(numbers)
            reading = false
            note = draft.fromHealth.isEmpty ? String(localized: "Apple Health has none of these yet. Add them below.") : nil
        }
    }

    private func apply(_ n: BodyReading) {
        if let sex = n.sex { draft.answers.sex = sex; draft.fromHealth.insert(.sex) }
        if let year = n.birthYear { draft.answers.birthYear = year; draft.fromHealth.insert(.birthYear) }
        if let height = n.heightCm { draft.answers.heightCm = height; draft.fromHealth.insert(.height) }
        if let weight = n.weightKg { draft.answers.weightKg = weight; draft.fromHealth.insert(.weight) }
        if let steps = n.averageSteps {
            draft.answers.averageSteps = steps
            draft.answers.movement = Movement(averageSteps: steps)
            draft.fromHealth.insert(.movement)
        }
        if let sleep = n.sleep {
            draft.answers.sleepTime = sleep.sleepTime
            draft.answers.wakeTime = sleep.wakeTime
            draft.fromHealth.insert(.sleep)
        }
    }
}

private struct BirthYearSheet: View {
    let done: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int
    private let thisYear = Calendar.current.component(.year, from: .now)

    init(year: Int?, done: @escaping (Int) -> Void) {
        self.done = done
        _year = State(initialValue: year ?? 1995)
    }

    var body: some View {
        NavigationStack {
            Picker("Birth Year", selection: $year) {
                ForEach((thisYear - 90)...(thisYear - 13), id: \.self) { Text(String($0)).tag($0) }
            }
            .pickerStyle(.wheel)
            .navigationTitle("Birth Year")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        done(year)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.height(320)])
    }
}

private struct MovementSheet: View {
    let selected: Movement?
    let done: (Movement) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s2) {
                QuestionTitle(title: "Daily Movement", helper: "A normal day, without your training.")
                ForEach(Movement.allCases) { movement in
                    ChoiceRow(title: movement.title, subtitle: movement.detail, selected: selected == movement) {
                        done(movement)
                        dismiss()
                    }
                }
            }
            .padding(Space.s4)
            .padding(.top, Space.s3)
        }
        .background(Theme.bg)
        .presentationDetents([.height(520)])
        .presentationDragIndicator(.visible)
    }
}
