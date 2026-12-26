import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Offers 10, 20 and 30 minutes and a stepper in 5 minute steps.
/// The stepper stops at the hard limit, which is never written on screen.
struct PostponeSheet: View {
    let area: Area
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 10

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                Text("Once a day for each area.").font(.subheadline).foregroundStyle(Theme.ink2)
            }
            HStack(spacing: Space.s2) {
                ForEach(PostponePolicy.quickOptions, id: \.self) { option in
                    Button { minutes = option } label: {
                        Text("\(option) min")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(minutes == option ? Theme.onTint : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: Space.controlMD)
                            .background(minutes == option ? area.color : Theme.fill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Text(minutes.minutesText).font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText())
                Spacer()
                HStack(spacing: 0) {
                    stepButton("minus", enabled: minutes > PostponePolicy.minimum) { minutes = PostponePolicy.decrement(minutes) }
                    Rectangle().fill(Theme.line).frame(width: 0.5, height: 20)
                    stepButton("plus", enabled: minutes < PostponePolicy.hardLimit) { minutes = PostponePolicy.increment(minutes) }
                }
                .background(Theme.fill, in: Capsule())
            }
            Spacer(minLength: 0)
            Button("Postpone \(minutes.minutesText)") { save() }
                .buttonStyle(.filled(large: true))
        }
        .padding(Space.s4)
        .padding(.top, Space.s2)
        .background(Theme.surface)
        .sensoryFeedback(.selection, trigger: minutes)
        .animation(.snappy, value: minutes)
    }

    private var title: String {
        switch area {
        case .train: String(localized: "Postpone Training")
        case .eat: String(localized: "Postpone the Meal")
        case .work: String(localized: "Postpone Focus")
        }
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.semibold))
                .frame(width: 52, height: Space.controlMD)
        }
        .disabled(!enabled)
        .accessibilityLabel(symbol == "plus" ? String(localized: "Five minutes more") : String(localized: "Five minutes less"))
    }

    private func save() {
        context.insert(Postponement(day: .now, area: area, minutes: PostponePolicy.clamp(minutes)))
        dismiss()
    }
}

/// The 30 second evening review that closes the day.
struct CloseDaySheet: View {
    let data: DayData
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var closed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Text("Here's how today went.").font(.subheadline).foregroundStyle(Theme.ink2)
                    InsetGroup {
                        row(.train, trainSummary, data.routine == nil || data.workoutDone)
                        RowDivider(inset: 58)
                        row(.eat, eatSummary, data.eatProgress >= 0.8)
                        RowDivider(inset: 58)
                        row(.work,
                            data.focusPlannedToday == 0 ? String(localized: "Day off") : String(localized: "\(data.focusDoneToday.minutesText) of focus"),
                            data.workProgress >= 0.8)
                    }
                    Card {
                        Overline(String(localized: "Streak"), color: Theme.streak)
                        HStack(alignment: .firstTextBaseline) {
                            let days = closed ? data.streak.current + (data.closedToday ? 0 : 1) : data.streak.current
                            Text("\(days)")
                                .font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText())
                            Text("days after \(days)", comment: "Only the word for days after a number shown separately. Do not show the number.")
                                .font(.subheadline).foregroundStyle(Theme.ink2)
                        }
                        Text("Moved or missed blocks still count. Closing the day is what keeps the streak.")
                            .font(.footnote).foregroundStyle(Theme.ink3)
                    }
                }
                .padding(Space.s4)
            }
            .background(Theme.bg)
            .navigationTitle("Close Today")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button(closed ? String(localized: "Done") : String(localized: "Close Day")) {
                    if closed { dismiss() } else { close() }
                }
                .buttonStyle(.filled(large: true))
                .padding(Space.s4)
            }
            .sensoryFeedback(.success, trigger: closed)
        }
    }

    private var trainSummary: String {
        guard let routine = data.routine else { return String(localized: "Rest day") }
        return data.workoutDone ? String(localized: "\(Content.text(routine.name)) done") : String(localized: "Not done today")
    }

    private var eatSummary: String {
        data.profile.tracksProtein
            ? String(localized: "\(Int(data.proteinToday)) of \(Int(data.profile.proteinTargetG)) g protein")
            : String(localized: "\(data.mealsLogged.count) of \(data.mealCount) meals")
    }

    private func row(_ area: Area, _ text: String, _ done: Bool) -> some View {
        HStack(spacing: Space.s3) {
            IconTile(symbol: area.symbol, color: area.color)
            Text(text).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? area.color : Theme.glyph)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row)
    }

    private func close() {
        guard !data.closedToday else { closed = true; return }
        context.insert(DayClose(
            day: Calendar.current.startOfDay(for: .now),
            trainDone: data.routine == nil || data.workoutDone,
            eatDone: data.eatProgress >= 0.8,
            workDone: data.workProgress >= 0.8,
            restDay: data.routine == nil
        ))
        withAnimation { closed = true }
    }
}
