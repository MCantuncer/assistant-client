import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

struct TodayView: View {
    @Binding var tab: AppTab
    @Environment(\.modelContext) private var context
    @Environment(CalendarService.self) private var calendars

    @Query private var profiles: [Profile]
    @Query(sort: \Routine.order) private var routines: [Routine]
    @Query private var sessions: [WorkoutSession]
    @Query(sort: \PlannedMeal.time) private var meals: [PlannedMeal]
    @Query private var mealLogs: [MealLog]
    @Query private var waterLogs: [WaterLog]
    @Query(sort: \Allocation.order) private var allocations: [Allocation]
    @Query private var focusSessions: [FocusSession]
    @Query private var postponements: [Postponement]
    @Query private var closes: [DayClose]

    @State private var postponeArea: Area?
    @State private var workoutRoutine: Routine?
    @State private var showAllLater = false
    @State private var showClose = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            if let profile = profiles.first {
                content(data(profile: profile, now: timeline.date))
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { SettingsView() } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Settings")
            }
        }
        .sheet(item: $postponeArea) { area in
            PostponeSheet(area: area)
                .presentationDetents([.height(360)])
        }
        .fullScreenCover(item: $workoutRoutine) { routine in
            ActiveWorkoutView(routine: routine)
        }
        .sheet(isPresented: $showClose) {
            if let profile = profiles.first {
                CloseDaySheet(data: data(profile: profile, now: .now))
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private func data(profile: Profile, now: Date) -> DayData {
        let records = DayData.Records(
            routines: routines, sessions: sessions, meals: meals, mealLogs: mealLogs, waterLogs: waterLogs,
            allocations: allocations, focusSessions: focusSessions, postponements: postponements, closes: closes
        )
        return DayData.make(now: now, profile: profile, records: records, meetings: calendars.meetings(on: now))
    }

    @ViewBuilder
    private func content(_ d: DayData) -> some View {
        Screen(title: "Today", overline: d.now.formatted(.dateTime.weekday(.wide).day().month(.wide))) {
            NavigationLink { StreaksView() } label: { StreakCard(streak: d.streak, closedToday: d.closedToday) }
                .buttonStyle(.plain)
                .padding(.top, Space.s2)

            RingsCard(data: d)
                .padding(.top, Space.s3)

            DayRibbon(data: d)
                .padding(.top, Space.s3)

            if let first = DayPlanner.upFirst(d.blocks, now: d.now) {
                UpFirstCard(
                    block: first,
                    now: d.now,
                    canPostpone: first.canPostpone && d.postponed[first.area] == nil,
                    primary: { primaryAction(for: first, data: d) },
                    postpone: { postponeArea = first.area }
                )
                .padding(.top, Space.s3)

                let later = d.blocks.filter { $0.status == .planned && $0.end > d.now && $0.id != first.id }
                if !later.isEmpty {
                    SectionHeader("Later", trailing: "\(later.count) more")
                    InsetGroup {
                        let shown = showAllLater ? later : Array(later.prefix(3))
                        ForEach(shown) { block in
                            BlockRow(block: block)
                            if block.id != shown.last?.id { RowDivider(inset: 58) }
                        }
                        if later.count > 3 {
                            RowDivider(inset: 0)
                            Button(showAllLater ? "Show Less" : "Show \(later.count - 3) More") {
                                withAnimation(.snappy) { showAllLater.toggle() }
                            }
                            .font(.body)
                            .frame(maxWidth: .infinity, minHeight: Space.row)
                        }
                    }
                }
            } else {
                Card {
                    Overline("All Done", color: Theme.accent)
                    Text("Nothing left on the plan today.").font(.headline).foregroundStyle(Theme.ink)
                }
                .padding(.top, Space.s3)
            }

            closeSection(d)
        }
    }

    @ViewBuilder
    private func closeSection(_ d: DayData) -> some View {
        SectionHeader("Evening")
        Card {
            if d.closedToday {
                Label("Day Closed", systemImage: "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(Theme.accent)
                Text("Your streak is \(d.streak.current) \(d.streak.current == 1 ? "day" : "days"). See you tomorrow.")
                    .font(.subheadline).foregroundStyle(Theme.ink2)
            } else {
                Text("Close the day in 30 seconds to keep your streak.")
                    .font(.subheadline).foregroundStyle(Theme.ink2)
                Button("Close Today") { showClose = true }
                    .buttonStyle(.filled(Theme.accent))
            }
        }
    }

    private func primaryAction(for block: DayBlock, data d: DayData) {
        switch block.kind {
        case .workout:
            workoutRoutine = d.routine
        case .meal(let name):
            guard let meal = meals.first(where: { $0.name == name }) else { return }
            context.insert(MealLog(day: .now, mealName: meal.name, proteinG: meal.proteinG, kcal: meal.kcal, asPlanned: true))
        case .focus(let kind):
            if !focusSessions.contains(where: { $0.end == nil }) {
                context.insert(FocusSession(kind: kind))
            }
            tab = .work
        case .meeting:
            break
        }
    }
}

// MARK: - Streak card (the first thing on Today)

struct StreakCard: View {
    let streak: StreakSummary
    let closedToday: Bool

    var body: some View {
        Card {
            HStack(alignment: .center, spacing: Space.s4) {
                VStack(alignment: .leading, spacing: 0) {
                    Overline(streak.current == 0 && streak.best > 0 ? "Start Again Today" : "Day Streak", color: Theme.streak)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(streak.current)").font(.metricXL).foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                        Image(systemName: "flame.fill").font(.title2).foregroundStyle(streak.current > 0 ? Theme.streak : Theme.glyph)
                            .symbolEffect(.bounce, value: streak.current)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: Space.s2) {
                    StreakDots(days: streak.lastSeven)
                    Text("Next: \(streak.nextMilestone) days").font(.footnote).foregroundStyle(Theme.ink2)
                    if streak.best > streak.current {
                        Text("Best: \(streak.best)").font(.footnote).foregroundStyle(Theme.ink3)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Rings

struct RingsCard: View {
    let data: DayData
    var body: some View {
        Card {
            HStack(spacing: 0) {
                ring(.train, data.trainProgress, data.routine == nil ? "Rest" : data.workoutDone ? "Done" : "\(data.setsLogged)/\(data.setsPlanned)")
                ring(.eat, data.eatProgress, data.profile.tracksProtein ? "\(Int(data.proteinToday)) g" : "\(data.mealsLogged.count)/\(data.mealCount)")
                ring(.work, data.workProgress, data.focusPlannedToday == 0 ? "Off" : data.focusDoneToday.minutesText)
            }
        }
    }

    private func ring(_ area: Area, _ progress: Double, _ value: String) -> some View {
        VStack(spacing: Space.s2) {
            ZStack {
                ProgressRing(progress: progress, start: area.color, end: area.colorEnd, lineWidth: 9)
                Image(systemName: area.symbol).font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(progress > 0 ? area.color : Theme.ink3)
            }
            .frame(width: 70, height: 70)
            Text(value).font(.metricSM).foregroundStyle(Theme.ink)
            Text(area.title).font(.footnote).foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Day ribbon (live now marker, how much time is open)

struct DayRibbon: View {
    let data: DayData

    var body: some View {
        let start = data.wake, end = data.bedtime
        let span = max(end.timeIntervalSince(start), 1)
        let open = DayPlanner.openMinutes(data.blocks, now: max(data.now, start), bedtime: end)
        Card {
            HStack {
                Overline("Your Day")
                Spacer()
                Text("\(open.minutesText) open").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            }
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track).frame(height: 14)
                    ForEach(data.blocks) { b in
                        let x = max(0, b.start.timeIntervalSince(start) / span) * w
                        let bw = max(4, b.end.timeIntervalSince(b.start) / span * w)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(b.area.color.opacity(b.status == .done ? 1 : 0.45))
                            .frame(width: min(bw, max(w - x, 0)), height: 14)
                            .offset(x: min(x, w))
                    }
                    let nx = min(max(data.now.timeIntervalSince(start) / span, 0), 1) * w
                    Capsule().fill(Theme.ink).frame(width: 3, height: 24).offset(x: nx - 1.5)
                }
                .frame(height: 24)
            }
            .frame(height: 24)
            HStack {
                Text(start.formatted(date: .omitted, time: .shortened))
                Spacer()
                Text(end.formatted(date: .omitted, time: .shortened))
            }
            .font(.caption.monospacedDigit()).foregroundStyle(Theme.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(open.minutesText) open today")
    }
}

// MARK: - Up First

struct UpFirstCard: View {
    let block: DayBlock
    let now: Date
    let canPostpone: Bool
    let primary: () -> Void
    let postpone: () -> Void

    var body: some View {
        Card {
            HStack {
                Overline(block.start <= now ? "Now" : "Up First", color: block.area.color)
                Spacer()
                Text(Clock.relative(block.start, end: block.end, now: now))
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.ink2)
            }
            HStack(spacing: Space.s3) {
                IconTile(symbol: symbol, color: block.area.color, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(block.title).font(.headline).foregroundStyle(Theme.ink)
                    Text("\(block.start.formatted(date: .omitted, time: .shortened)) – \(block.end.formatted(date: .omitted, time: .shortened)) · \(block.subtitle)")
                        .font(.subheadline).foregroundStyle(Theme.ink2).lineLimit(1)
                }
            }
            if block.postponedMinutes > 0 {
                Text("Postponed \(block.postponedMinutes.minutesText)").font(.footnote).foregroundStyle(Theme.ink3)
            }
            if let title = primaryTitle {
                HStack(spacing: Space.s2) {
                    Button(title, action: primary).buttonStyle(.filled(block.area.color))
                    if canPostpone {
                        Button("Postpone", action: postpone).buttonStyle(.gray)
                    }
                }
            }
        }
    }

    private var symbol: String {
        if case .meeting = block.kind { return "person.2.fill" }
        return block.area.symbol
    }

    private var primaryTitle: String? {
        switch block.kind {
        case .workout: "Start Workout"
        case .meal: "Ate as Planned"
        case .focus: "Start Focus"
        case .meeting: nil
        }
    }
}

struct BlockRow: View {
    let block: DayBlock
    var body: some View {
        HStack(spacing: Space.s3) {
            IconTile(symbol: blockSymbol, color: block.area.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(block.title).font(.body).foregroundStyle(Theme.ink)
                Text(block.postponedMinutes > 0 ? "\(block.subtitle) · Postponed \(block.postponedMinutes.minutesText)" : block.subtitle)
                    .font(.subheadline).foregroundStyle(Theme.ink2).lineLimit(1)
            }
            Spacer()
            Text(block.start.formatted(date: .omitted, time: .shortened)).font(.metricSM).foregroundStyle(Theme.ink2)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row2)
    }

    private var blockSymbol: String {
        if case .meeting = block.kind { return "person.2.fill" }
        return block.area.symbol
    }
}
