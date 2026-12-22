import DesignSystem
import Domain
import Integrations
import SwiftUI

/// Each permission is asked with one line on what is read and why. The app only reads.
struct ConnectionsPage: View {
    @Environment(HealthService.self) private var health
    @Environment(CalendarService.self) private var calendars

    var body: some View {
        QuestionTitle(title: "Connect Your Day", helper: "Optional. You can change these later in Settings.")
        ConnectionCard(
            symbol: "applewatch", color: Theme.train,
            title: "Apple Watch and Health",
            detail: "Reads workouts, heart rate, sleep, steps and active energy to confirm training and go easier after a short night.",
            connected: health.requested,
            action: { Task { await health.requestAccess() } }
        )
        ConnectionCard(
            symbol: "calendar", color: Theme.work,
            title: "Calendars",
            detail: "Reads every calendar on your iPhone, including Google accounts added in Settings, to show meetings and find open time.",
            connected: calendars.authorized,
            action: { Task { await calendars.requestAccess() } }
        )
    }
}

struct ConnectionCard: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String
    let connected: Bool
    let action: () -> Void

    var body: some View {
        Card {
            HStack(spacing: Space.s3) {
                IconTile(symbol: symbol, color: color, size: 40)
                Text(title).font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                if connected {
                    Label("Connected", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color)
                }
            }
            Text(detail).font(.subheadline).foregroundStyle(Theme.ink2)
            if !connected {
                Button("Connect", action: action).buttonStyle(.gray)
            }
        }
    }
}

struct PlanReviewPage: View {
    let plan: GeneratedPlan
    let answers: InterviewAnswers

    var body: some View {
        QuestionTitle(title: "Your First Plan", helper: "Written from your answers. Change anything now or later.")

        Card {
            Overline("Training · \(plan.splitName)", color: Theme.train)
            ForEach(plan.routines, id: \.name) { r in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(r.name).font(.headline).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(r.weekdays.map(Self.weekdayShort).joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(Theme.ink2)
                    }
                    Text(r.items.compactMap { ExerciseLibrary.byKey($0.exerciseKey)?.name }.joined(separator: ", "))
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                }
            }
            Text("At \(plan.trainingTimes.map(Clock.timeText).formatted(.list(type: .or))), \(answers.sessionMinutes) min")
                .font(.footnote).foregroundStyle(Theme.ink3)
        }

        Card {
            Overline("Nutrition", color: Theme.eat)
            HStack(spacing: Space.s6) {
                stat("\(Int(plan.proteinTargetG)) g", "Protein")
                stat(String(format: "%.1f L", plan.waterTargetMl / 1000), "Water")
                if plan.calorieTarget > 0 { stat("\(Int(plan.calorieTarget))", "kcal") }
            }
            ForEach(plan.meals, id: \.name) { m in
                HStack {
                    Text(m.name).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(Clock.timeText(m.time)).font(.metricSM).foregroundStyle(Theme.ink2)
                }
                .font(.body)
            }
        }

        if !plan.allocations.isEmpty {
            Card {
                Overline("Work · Focus Time", color: Theme.work)
                ForEach(plan.allocations, id: \.kind) { a in
                    HStack {
                        Text(a.kind).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(a.weeklyMinutes / 60) h a week").font(.metricSM).foregroundStyle(Theme.ink2)
                    }
                }
            }
        }

        Card {
            Overline("Approach", color: Theme.ink2)
            Text(plan.approach).font(.subheadline).foregroundStyle(Theme.ink)
        }

        Card {
            Overline("Goals for 12 Weeks", color: Theme.accent)
            ForEach(Array(plan.goals.enumerated()), id: \.offset) { i, g in
                HStack(alignment: .top, spacing: Space.s3) {
                    Text("\(i + 1)").font(.metricSM).foregroundStyle(Theme.ink).frame(width: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.title).font(.headline).foregroundStyle(Theme.ink)
                        Text(g.detail).font(.subheadline).foregroundStyle(Theme.ink2)
                    }
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.metricMD).foregroundStyle(Theme.ink)
            Text(label).font(.footnote).foregroundStyle(Theme.ink2)
        }
    }

    static func weekdayShort(_ weekday: Int) -> String {
        Calendar.current.shortWeekdaySymbols[(weekday - 1) % 7]
    }
}
