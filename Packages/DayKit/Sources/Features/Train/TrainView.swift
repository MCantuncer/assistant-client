import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

struct TrainView: View {
    @Query(sort: \Routine.order) private var routines: [Routine]
    @Query private var sessions: [WorkoutSession]
    @Query private var profiles: [Profile]
    @Environment(\.modelContext) private var context
    @Environment(HealthService.self) private var health
    @State private var workoutRoutine: Routine?

    var body: some View {
        let training = TrainingLog(routines: routines, sessions: sessions)
        let todays = training.routine(on: .now)
        let doneToday = sessions.contains { !$0.manual && $0.endedAt != nil && Clock.isSameDay($0.startedAt, .now) }

        Screen(title: String(localized: "Train")) {
            WeekStrip(training: training, sessions: sessions)
                .padding(.top, Space.s2)

            if let profile = profiles.first, let offer = TrainingOffer.current(routines: routines, profile: profile) {
                OfferCard(offer: offer) { accepted in
                    withAnimation(.snappy) { try? offer.answer(accepted, profile: profile, in: context) }
                }
                .padding(.top, Space.s3)
            }

            if let todays {
                Card {
                    HStack {
                        Overline(doneToday ? String(localized: "Done Today") : String(localized: "Today"), color: Theme.train)
                        Spacer()
                        if let p = profiles.first {
                            Text("\(p.sessionMinutes) min · \(Clock.timeText(p.trainingTime))").font(.footnote).foregroundStyle(Theme.ink2)
                        }
                    }
                    Text(Content.text(todays.name)).font(.title2.bold()).foregroundStyle(Theme.ink)
                    Text(Content.text(todays.focus)).font(.subheadline).foregroundStyle(Theme.ink2)
                    if !doneToday, let note = training.rules(on: .now, profile: profiles.first, sleepMinutes: health.sleepLastNightMinutes).note {
                        Text(note).font(.subheadline).foregroundStyle(Theme.ink)
                    }
                    if !doneToday {
                        let inProgress = sessions.contains { $0.endedAt == nil && !$0.manual }
                        Button(inProgress ? String(localized: "Continue Workout") : String(localized: "Start Workout")) {
                            workoutRoutine = todays
                        }
                        .buttonStyle(.filled())
                    }
                }
                .padding(.top, Space.s3)
            } else {
                Card {
                    Overline(String(localized: "Rest Day"), color: Theme.train)
                    Text("Recovery is part of the plan. Rest days count toward your streak.")
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                }
                .padding(.top, Space.s3)
            }

            SectionHeader(String(localized: "Routines"))
            InsetGroup {
                ForEach(routines) { r in
                    NavigationLink { RoutineDetailView(routine: r) } label: {
                        HStack(spacing: Space.s3) {
                            IconTile(icon: RoutineIcon.icon(for: r.name, focus: r.focus), color: Theme.train)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Content.text(r.name)).font(.body).foregroundStyle(Theme.ink)
                                let count = String(localized: "\(r.items.count) exercises")
                                Text([count, training.nextDate(of: r).map(nextText)].compactMap { $0 }.joined(separator: " · "))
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
        .task { await health.refresh() }
        .onAppear { if LaunchOptions.workout != nil { workoutRoutine = routines.first } }
    }

    private func nextText(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return String(localized: "today", comment: "When a routine is next: today") }
        if Calendar.current.isDateInTomorrow(date) { return String(localized: "tomorrow", comment: "When a routine is next: tomorrow") }
        return String(localized: "next \(date.formatted(.dateTime.weekday(.wide)))", comment: "When a routine is next: next Friday")
    }
}

extension SessionRules {
    /// One line on why today differs from the plan.
    var note: String? {
        if fewerSets { return String(localized: "Welcome back. Weights are \(0.2.formatted(.percent)) lighter today, with one set fewer.") }
        if weightFactor < 1 { return String(localized: "Welcome back. Weights are \(0.1.formatted(.percent)) lighter today.") }
        if isLighterWeek { return String(localized: "Lighter week: the same weights, half the sets.") }
        if isShortNight { return String(localized: "Short night: fewer light sets today, and the weights stay.") }
        return nil
    }
}

/// A lighter week or a swap, after lifts stop moving.
private struct OfferCard: View {
    let offer: TrainingOffer
    let answer: (Bool) -> Void

    var body: some View {
        Card {
            Overline(title.overline)
            Text(title.headline).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
            Text(title.reason).font(.subheadline).foregroundStyle(Theme.ink2)
            HStack(spacing: Space.s2) {
                Button(title.accept) { answer(true) }.buttonStyle(.filled())
                Button("Not Now") { answer(false) }.buttonStyle(.gray)
            }
        }
    }

    private var title: (overline: String, headline: String, reason: String, accept: String) {
        switch offer {
        case .lighterWeek:
            (String(localized: "Two Lifts Are Stuck"), String(localized: "Take a Lighter Week?"),
             String(localized: "Seven days with the same weights and half the sets. It gives tired muscles room to recover."), String(localized: "Start Today"))
        case let .swap(item, option):
            (item.exercise.map { String(localized: "\(Content.text($0.name)) Is Stuck") } ?? String(localized: "This Lift Is Stuck"),
             String(localized: "Try \(Content.text(option.name))?"),
             String(localized: "It stalled twice in eight weeks. This one trains the same muscles with a similar movement."), String(localized: "Swap"))
        }
    }
}

/// This week, Monday first: a dot for each training day, filled when done.
struct WeekStrip: View {
    let training: TrainingLog
    let sessions: [WorkoutSession]

    var body: some View {
        let cal = Calendar.current
        let start = Clock.startOfWeek()
        HStack(spacing: Space.s1) {
            ForEach(0..<7, id: \.self) { offset in
                let day = cal.date(byAdding: .day, value: offset, to: start)!
                // A missed day shows nothing: its session waits in the queue.
                let planned = training.routine(on: day) != nil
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
