import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Progress, built around streaks: hero count, next milestone, a streak per area,
/// the weekly recap, records and goals.
struct StreaksView: View {
    @Query private var closes: [DayClose]
    @Query private var sessions: [WorkoutSession]
    @Query private var sets: [SetLog]
    @Query private var exercises: [Exercise]
    @Query private var mealLogs: [MealLog]
    @Query private var focusSessions: [FocusSession]
    @Query(sort: \Goal.order) private var goals: [Goal]

    var body: some View {
        let summary = StreakCalculator.summary(closedDays: closes.map(\.day))
        Screen(title: String(localized: "Progress")) {
            Card {
                Overline(String(localized: "Day Streak"), color: Theme.streak)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(summary.current)").font(.metricXL).foregroundStyle(Theme.ink)
                    Image(systemName: "flame.fill").font(.title).foregroundStyle(summary.current > 0 ? Theme.streak : Theme.glyph)
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("\(summary.best)").font(.metricMD).foregroundStyle(Theme.ink)
                        Text("Longest").font(.footnote).foregroundStyle(Theme.ink2)
                    }
                }
                let previous = StreakSummary.milestones.last { $0 <= summary.current } ?? 0
                let progress = Double(summary.current - previous) / Double(max(summary.nextMilestone - previous, 1))
                VStack(alignment: .leading, spacing: Space.s2) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.track)
                            Capsule().fill(Theme.accent)
                                .frame(width: max(geo.size.width * progress, progress > 0 ? 8 : 0))
                        }
                    }
                    .frame(height: 8)
                    Text("\(summary.nextMilestone - summary.current) days to \(summary.nextMilestone)")
                        .font(.footnote).foregroundStyle(Theme.ink2)
                }
                StreakDots(days: summary.lastSeven)
            }
            .padding(.top, Space.s2)

            SectionHeader(String(localized: "By Area"))
            HStack(spacing: Space.s3) {
                areaStreak(.train, StreakCalculator.areaStreak(closes.map { ($0.day, $0.trainDone) }), String(localized: "Workouts on plan"))
                areaStreak(.eat, StreakCalculator.areaStreak(closes.map { ($0.day, $0.eatDone) }), String(localized: "Days on target"))
                areaStreak(.work, StreakCalculator.areaStreak(closes.map { ($0.day, $0.workDone) }), String(localized: "Days of focus"))
            }

            WeightSection()

            SectionHeader(String(localized: "This Week"))
            Card { recap }

            if !records.isEmpty {
                SectionHeader(String(localized: "Records"))
                InsetGroup {
                    ForEach(records, id: \.name) { r in
                        HStack(spacing: Space.s3) {
                            IconTile(symbol: "trophy.fill", color: Theme.record)
                            Text(Content.text(r.name)).font(.body).foregroundStyle(Theme.ink)
                            Spacer()
                            Text(verbatim: "\(r.weight.formatted()) kg × \(r.reps)").font(.metricSM).foregroundStyle(Theme.ink)
                        }
                        .padding(.horizontal, Space.s4).frame(minHeight: Space.row)
                        if r.name != records.last?.name { RowDivider(inset: 58) }
                    }
                }
            }

            if !goals.isEmpty {
                SectionHeader(String(localized: "Goals"))
                InsetGroup {
                    ForEach(goals) { g in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(GoalText.show(g.title)).font(.body).foregroundStyle(Theme.ink)
                            Text(verbatim: "\(GoalText.show(g.detail)) \(String(localized: "By \(PlanDates.dated(g.targetDate)).", comment: "Goal deadline"))")
                                .font(.subheadline).foregroundStyle(Theme.ink2)
                        }
                        .frame(maxWidth: .infinity, minHeight: Space.row2, alignment: .leading)
                        .padding(.horizontal, Space.s4)
                        if g.id != goals.last?.id { RowDivider() }
                    }
                }
            }
        }
    }

    private func areaStreak(_ area: Area, _ count: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            IconTile(symbol: area.symbol, color: area.color)
            Text("\(count)").font(.metricMD).foregroundStyle(Theme.ink)
            Text(label).font(.footnote).foregroundStyle(Theme.ink2).lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.s3)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var recap: some View {
        let weekStart = Clock.startOfWeek()
        let workouts = sessions.filter { $0.startedAt >= weekStart && $0.endedAt != nil }.count
        let meals = mealLogs.filter { $0.day >= weekStart }.count
        let focus = focusSessions.filter { $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
        HStack(spacing: 0) {
            stat("\(workouts)", String(localized: "Workouts"), Theme.train)
            stat("\(meals)", String(localized: "Meals Logged"), Theme.eat)
            stat(focus.minutesText, String(localized: "Focus"), Theme.work)
        }
    }

    private func stat(_ value: String, _ label: String, _: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.metricMD).foregroundStyle(Theme.ink)
            Text(label).font(.footnote).foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var records: [(name: String, weight: Double, reps: Int)] {
        let byKey = Dictionary(grouping: sets.filter { $0.weightKg > 0 }, by: \.exerciseKey)
        return byKey.compactMap { key, logs -> (name: String, weight: Double, reps: Int)? in
            guard let best = logs.max(by: { ($0.weightKg, $0.reps) < ($1.weightKg, $1.reps) }) else { return nil }
            let name = exercises.first { $0.key == key }?.name ?? key
            return (name, best.weightKg, best.reps)
        }
        .sorted { $0.name < $1.name }
    }
}
