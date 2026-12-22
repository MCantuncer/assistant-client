import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

struct TrainView: View {
    @Query(sort: \Routine.order) private var routines: [Routine]
    @Query private var sessions: [WorkoutSession]
    @Query private var profiles: [Profile]
    @State private var workoutRoutine: Routine?

    var body: some View {
        let today = Clock.weekday()
        let todays = routines.first { $0.weekdays.contains(today) }
        let doneToday = sessions.contains { !$0.manual && $0.endedAt != nil && Clock.isSameDay($0.startedAt, .now) }

        Screen(title: "Train") {
            WeekStrip(routines: routines, sessions: sessions)
                .padding(.top, Space.s2)

            if let todays {
                Card {
                    HStack {
                        Overline(doneToday ? "Done Today" : "Today", color: Theme.train)
                        Spacer()
                        if let p = profiles.first {
                            Text("\(p.sessionMinutes) min · \(Clock.timeText(p.trainingTime))").font(.footnote).foregroundStyle(Theme.ink2)
                        }
                    }
                    Text(todays.name).font(.title2.bold()).foregroundStyle(Theme.ink)
                    Text(todays.focus).font(.subheadline).foregroundStyle(Theme.ink2)
                    if !doneToday {
                        Button(sessions.contains { $0.endedAt == nil && !$0.manual } ? "Continue Workout" : "Start Workout") {
                            workoutRoutine = todays
                        }
                        .buttonStyle(.filled())
                    }
                }
                .padding(.top, Space.s3)
            } else {
                Card {
                    Overline("Rest Day", color: Theme.train)
                    Text("Recovery is part of the plan. Rest days count toward your streak.")
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                }
                .padding(.top, Space.s3)
            }

            SectionHeader("Routines")
            InsetGroup {
                ForEach(routines) { r in
                    NavigationLink { RoutineDetailView(routine: r) } label: {
                        HStack(spacing: Space.s3) {
                            IconTile(symbol: RoutineIcon.symbol(for: r.name, focus: r.focus), color: Theme.train)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.name).font(.body).foregroundStyle(Theme.ink)
                                Text("\(r.items.count) exercises · \(r.weekdays.sorted().map(PlanReviewPage.weekdayShort).joined(separator: ", "))")
                                    .font(.subheadline).foregroundStyle(Theme.ink2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.glyph)
                        }
                        .padding(.horizontal, Space.s4)
                        .frame(minHeight: Space.row2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if r.id != routines.last?.id { RowDivider(inset: 58) }
                }
            }
        }
        .fullScreenCover(item: $workoutRoutine) { ActiveWorkoutView(routine: $0) }
    }
}

/// This week, Monday first: a dot for each training day, filled when done.
struct WeekStrip: View {
    let routines: [Routine]
    let sessions: [WorkoutSession]

    var body: some View {
        let cal = Calendar.current
        let start = Clock.startOfWeek()
        HStack(spacing: Space.s1) {
            ForEach(0..<7, id: \.self) { offset in
                let day = cal.date(byAdding: .day, value: offset, to: start)!
                let weekday = cal.component(.weekday, from: day)
                let planned = routines.contains { $0.weekdays.contains(weekday) }
                let done = sessions.contains { $0.endedAt != nil && cal.isDate($0.startedAt, inSameDayAs: day) }
                let isToday = cal.isDateInToday(day)
                VStack(spacing: 6) {
                    Text(day.formatted(.dateTime.weekday(.narrow))).font(.footnote.weight(.semibold))
                        .foregroundStyle(isToday ? Theme.ink : Theme.ink3)
                    Text(day.formatted(.dateTime.day())).font(.metricSM)
                        .foregroundStyle(isToday ? Theme.onTint : Theme.ink)
                        .frame(width: 36, height: 36)
                        .background(isToday ? Theme.ink : .clear, in: Circle())
                    Circle()
                        .fill(done ? Theme.train : planned ? Theme.train.opacity(0.3) : .clear)
                        .frame(width: 6, height: 6)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
