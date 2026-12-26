import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

struct RoutineDetailView: View {
    let routine: Routine
    @Query private var sets: [SetLog]

    var body: some View {
        Screen(title: Content.text(routine.name)) {
            Text(Content.text(routine.focus)).font(.subheadline).foregroundStyle(Theme.ink2)
            SectionHeader(String(localized: "Exercises"), trailing: "\(routine.items.count)")
            InsetGroup {
                let items = routine.orderedItems
                ForEach(items) { item in
                    if let exercise = item.exercise {
                        NavigationLink { ExerciseDetailView(exercise: exercise, item: item) } label: {
                            ExerciseRow(item: item, exercise: exercise, history: sets.filter { $0.exerciseKey == exercise.key })
                        }
                        .buttonStyle(.plain)
                        if item.id != items.last?.id { RowDivider(inset: 70) }
                    }
                }
            }
        }
    }
}

/// A row with movement: a ring of sets from the last session, the working weight,
/// and the change since the session before.
struct ExerciseRow: View {
    let item: RoutineExercise
    let exercise: Exercise
    let history: [SetLog]

    var body: some View {
        let bySession = Dictionary(grouping: history) { Calendar.current.startOfDay(for: $0.loggedAt) }
        let days = bySession.keys.sorted(by: >)
        let last = days.first.flatMap { bySession[$0] } ?? []
        let previous = days.dropFirst().first.flatMap { bySession[$0] } ?? []
        let change = (last.map(\.weightKg).max() ?? 0) - (previous.map(\.weightKg).max() ?? 0)

        HStack(spacing: Space.s3) {
            ZStack {
                ProgressRing(progress: Double(last.count) / Double(max(item.sets, 1)), start: Theme.train, end: Theme.eat, lineWidth: 4)
                Text("\(item.sets)").font(.metric(13, weight: .semibold)).foregroundStyle(Theme.ink2)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(Content.text(exercise.name)).font(.body).foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    Text(item.repText).font(.subheadline).foregroundStyle(Theme.ink2)
                    if !previous.isEmpty && change != 0 {
                        Text(verbatim: "\(change > 0 ? "+" : "")\(change.formatted()) kg")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(change > 0 ? Theme.ink : Theme.ink3)
                    }
                }
            }
            Spacer()
            if let w = exercise.workingWeightKg {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(w.formatted()).font(.metricMD).foregroundStyle(Theme.ink)
                    Text("kg").font(.footnote).foregroundStyle(Theme.ink2)
                }
            } else if exercise.needsWeight {
                Text("Find It").font(.subheadline).foregroundStyle(Theme.ink2)
            } else {
                Text("Body").font(.subheadline).foregroundStyle(Theme.ink2)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.glyph)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }
}
