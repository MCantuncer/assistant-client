import Charts
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

struct ExerciseDetailView: View {
    @Bindable var exercise: Exercise
    /// Its place in a routine, when opened from there.
    var item: RoutineExercise?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var profiles: [Profile]
    @Query private var allSets: [SetLog]
    @State private var addingPast = false

    private var history: [SetLog] { allSets.filter { $0.exerciseKey == exercise.key }.sorted { $0.loggedAt < $1.loggedAt } }

    var body: some View {
        let points = sessionPoints
        Screen(title: Content.text(exercise.name)) {
            Text(exercise.muscles.map(Content.text).joined(separator: " · ")).font(.subheadline).foregroundStyle(Theme.ink2)

            Card {
                Overline(String(localized: "Working Weight"), color: Theme.train)
                HStack {
                    if let w = exercise.workingWeightKg {
                        Text(w.formatted()).font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText())
                        Text("kg").font(.subheadline).foregroundStyle(Theme.ink2)
                    } else {
                        Text("Bodyweight").font(.headline).foregroundStyle(Theme.ink)
                    }
                    Spacer()
                    Stepper("Working weight", onIncrement: {
                        exercise.workingWeightKg = (exercise.workingWeightKg ?? 0) + max(exercise.incrementKg, 0.5)
                    }, onDecrement: {
                        let next = (exercise.workingWeightKg ?? 0) - max(exercise.incrementKg, 0.5)
                        exercise.workingWeightKg = next > 0 ? next : nil
                    })
                    .labelsHidden()
                }
                .sensoryFeedback(.selection, trigger: exercise.workingWeightKg)
                .animation(.snappy, value: exercise.workingWeightKg)
            }
            .padding(.top, Space.s3)

            if points.count >= 2 {
                SectionHeader(String(localized: "Weight History"))
                Card {
                    Chart(points) { p in
                        AreaMark(x: .value("Day", p.day), y: .value("kg", p.top))
                            .foregroundStyle(LinearGradient(colors: [Theme.train.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.monotone)
                        LineMark(x: .value("Day", p.day), y: .value("kg", p.top))
                            .foregroundStyle(Theme.train)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Day", p.day), y: .value("kg", p.top))
                            .foregroundStyle(Theme.train)
                            .symbolSize(30)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
                    .frame(height: 160)
                }
            }

            ListLabel(String(localized: "Form Cues"))
            VStack(alignment: .leading, spacing: Space.s2) {
                ForEach(exercise.cues, id: \.self) { cue in
                    Label(Content.text(cue), systemImage: "checkmark").font(.subheadline).foregroundStyle(Theme.ink2)
                }
            }
            ListLabel(String(localized: "Steps"))
            VStack(alignment: .leading, spacing: Space.s2) {
                ForEach(Array(exercise.steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .top, spacing: Space.s2) {
                        Text("\(i + 1)").font(.metric(15, weight: .semibold)).foregroundStyle(Theme.ink3).frame(width: 18)
                        Text(Content.text(step)).font(.subheadline).foregroundStyle(Theme.ink2)
                    }
                }
            }

            SectionHeader(String(localized: "Recent Sessions"))
            InsetGroup {
                let recent = Array(points.reversed().prefix(6))
                if recent.isEmpty {
                    Text("No sessions yet.").font(.subheadline).foregroundStyle(Theme.ink3)
                        .frame(maxWidth: .infinity, minHeight: Space.row)
                }
                ForEach(recent) { p in
                    HStack {
                        Text(p.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))).font(.body).foregroundStyle(Theme.ink)
                        Spacer()
                        RepBars(reps: p.reps)
                        Text(verbatim: "\(p.top.formatted()) kg").font(.metricSM).foregroundStyle(Theme.ink).frame(minWidth: 64, alignment: .trailing)
                    }
                    .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
                    if p.day != recent.last?.day { RowDivider() }
                }
            }
            Button {
                addingPast = true
            } label: {
                Label("Add Past Session", systemImage: "plus.circle.fill").font(.body).frame(minHeight: Space.tapMin)
            }
            .padding(.top, Space.s2)

            if let item, let profile = profiles.first {
                SwapSection(options: Swap.options(for: item, profile: profile)) { option in
                    try? Swap.apply(option, to: item, profile: profile, in: context)
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $addingPast) {
            AddPastSessionSheet(exercise: exercise).presentationDetents([.medium])
        }
    }

    private var sessionPoints: [SessionPoint] {
        let grouped = Dictionary(grouping: history) { Calendar.current.startOfDay(for: $0.loggedAt) }
        return grouped.keys.sorted().map { day in
            let logs = grouped[day]!.sorted { $0.loggedAt < $1.loggedAt }
            return SessionPoint(day: day, top: logs.map(\.weightKg).max() ?? 0, reps: logs.map(\.reps))
        }
    }
}

/// Other exercises for the same place in the routine.
private struct SwapSection: View {
    let options: [ExerciseTemplate]
    let choose: (ExerciseTemplate) -> Void

    var body: some View {
        if !options.isEmpty {
            SectionHeader(String(localized: "Swap For"))
            InsetGroup {
                ForEach(options) { option in
                    Button { choose(option) } label: {
                        HStack {
                            Text(Content.text(option.name)).font(.body).foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "arrow.left.arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.glyph)
                        }
                        .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if option.key != options.last?.key { RowDivider() }
                }
            }
            Text("The same movement. Your history with each exercise stays.").font(.footnote).foregroundStyle(Theme.ink3)
                .padding(.horizontal, 4)
        }
    }
}

struct SessionPoint: Identifiable {
    let day: Date
    let top: Double
    let reps: [Int]
    var id: Date { day }
}

/// Small bars, one per set, height by reps.
struct RepBars: View {
    let reps: [Int]
    var body: some View {
        let top = max(reps.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(reps.prefix(6).enumerated()), id: \.offset) { _, r in
                Capsule().fill(Theme.train.opacity(0.75)).frame(width: 4, height: 6 + 14 * Double(r) / Double(top))
            }
        }
        .frame(height: 20)
        .accessibilityLabel(String(localized: "\(reps.map(String.init).joined(separator: ", ")) reps"))
    }
}

/// Used weights from past sessions, added by hand.
struct AddPastSessionSheet: View {
    let exercise: Exercise
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date = Calendar.current.date(byAdding: .day, value: -2, to: .now) ?? .now
    @State private var weight: Double = 20
    @State private var reps = 8
    @State private var setCount = 3

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                Stepper("Weight \(weight, specifier: "%g") kg", value: $weight, in: 0...400, step: max(exercise.incrementKg, 0.5))
                Stepper("Reps \(reps)", value: $reps, in: 1...50)
                Stepper("Sets \(setCount)", value: $setCount, in: 1...10)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Past Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add") { save() }.fontWeight(.semibold) }
            }
            .onAppear { weight = exercise.workingWeightKg ?? 0 }
        }
    }

    private func save() {
        let session = WorkoutSession(routineName: exercise.name, startedAt: date, manual: true)
        session.endedAt = date
        context.insert(session)
        for i in 0..<setCount {
            let log = SetLog(exerciseKey: exercise.key, weightKg: weight, reps: reps, loggedAt: date.addingTimeInterval(Double(i) * 120))
            context.insert(log)
            log.session = session
        }
        dismiss()
    }
}
