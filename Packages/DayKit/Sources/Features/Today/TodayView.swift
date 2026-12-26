import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

/// Today: streak strip, what is next, three stats and the rest of the day on a time rail.
struct TodayView: View {
    @Binding var tab: AppTab
    @Environment(\.modelContext) private var context
    @Environment(CalendarService.self) private var calendars
    @Environment(HealthService.self) private var health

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
    @Query(sort: \WeighIn.date) private var weighIns: [WeighIn]

    @State private var postponeArea: Area?
    @State private var workoutRoutine: Routine?
    @State private var showClose = false
    @State private var weighingIn = false
    @State private var route: Route? = LaunchOptions.opensProgress ? .progress : LaunchOptions.opensSettings ? .settings : nil
    /// Day or Week. Kept while the app runs; a cold start opens on Day.
    @State private var mode: TodayMode = LaunchOptions.startsOnWeek ? .week : .day
    @State private var dayAhead: DayAhead?

    enum Route: Hashable { case progress, settings }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            if let profile = profiles.first {
                content(data(profile: profile, now: timeline.date))
            }
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .progress: StreaksView()
            case .settings: SettingsView()
            }
        }
        .sheet(item: $postponeArea) { area in
            PostponeSheet(area: area).presentationDetents([.height(360)])
        }
        .fullScreenCover(item: $workoutRoutine) { ActiveWorkoutView(routine: $0) }
        .sheet(isPresented: $weighingIn) { WeighInSheet(last: weighIns.last?.weightKg) }
        .task {
            try? PlanKeeper.settle(in: context)
            try? PlanKeeper.add(fromHealth: await health.weights(), in: context)
        }
        .sheet(isPresented: $showClose) {
            if let profile = profiles.first {
                CloseDaySheet(data: data(profile: profile, now: .now)).presentationDetents([.medium, .large])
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

    private func content(_ d: DayData) -> some View {
        TabScreen(
            title: mode == .day ? String(localized: "Today") : String(localized: "Week"),
            overline: mode == .day ? Clock.headerDate(d.now) : Clock.weekRange(from: d.now)
        ) {
            HStack(alignment: .bottom, spacing: Space.s2) {
                DayWeekControl(mode: $mode)
                Menu {
                    Button("Progress", systemImage: "chart.bar") { route = .progress }
                    Button("Settings", systemImage: "gearshape") { route = .settings }
                } label: {
                    HeaderButtonLabel()
                }
                .accessibilityLabel("More")
            }
        } content: {
            Group {
                switch mode {
                case .day: dayContent(d)
                case .week: weekContent(d)
                }
            }
            .transition(.opacity)
        }
        .sheet(item: $dayAhead) { ahead in
            if let profile = profiles.first {
                DayAheadSheet(
                    data: data(profile: profile, now: Calendar.current.startOfDay(for: ahead.date)),
                    today: d.now,
                    meals: meals,
                    showsMeetings: calendars.authorized,
                    openRoutine: { tab = .train }
                )
                .presentationDetents([.large])
            }
        }
    }

    private func weekContent(_ d: DayData) -> some View {
        let days: [DayData] = (0..<7).map { offset in
            if offset == 0 { return d }
            let date = Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: d.now)) ?? d.now
            return data(profile: d.profile, now: date)
        }
        return WeekView(days: days, now: d.now, showsMeetings: calendars.authorized) { day in
            if Calendar.current.isDate(day, inSameDayAs: d.now) {
                withAnimation(.easeInOut(duration: 0.2)) { mode = .day }
            } else {
                dayAhead = DayAhead(date: day)
            }
        }
    }

    @ViewBuilder
    private func dayContent(_ d: DayData) -> some View {
        if !d.profile.hasBodyNumbers {
            NewQuestionsCard { d.profile.onboardingDone = false }
                .padding(.bottom, Space.s5)
        }
        planCheck(d)
        Button { route = .progress } label: {
            StreakStrip(streak: d.streak, closedToday: d.closedToday, now: d.now)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .padding(.bottom, Space.s5)

        upNext(d)
            .padding(.bottom, 10)

        StatStrip(data: d, open: { tab = $0 })

        let rest = d.blocks.filter { $0.status == .planned && $0.end > d.now }
        if !rest.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text("Rest of Today").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                let open = DayPlanner.openMinutes(d.blocks, now: d.now, bedtime: d.bedtime)
                Text("\(Clock.duration(open)) open").font(.subheadline).foregroundStyle(Theme.ink2)
            }
            .padding(.horizontal, 4)
            .padding(.top, 22)
            .padding(.bottom, 10)
            TimeRail(blocks: rest, now: d.now)
                .padding(.horizontal, 4)
        }
    }

    // MARK: Weight and the two-week check

    @ViewBuilder
    private func planCheck(_ d: DayData) -> some View {
        if let proposal = PlanKeeper.proposal(profile: d.profile, weighIns: weighIns, mealLogs: mealLogs, now: d.now) {
            PlanCheckCard(
                proposal: proposal, targetKcal: d.profile.calorieTarget,
                answer: { accepted in
                    withAnimation(.snappy) { try? PlanKeeper.answer(proposal, accepted: accepted, profile: d.profile, in: context) }
                },
                startGoal: { goal in
                    guard case let .goalReached(weight) = proposal else { return }
                    withAnimation(.snappy) { try? PlanKeeper.start(goal, at: weight, in: context) }
                },
                weighIn: { weighingIn = true }
            )
            .padding(.bottom, Space.s5)
        } else if PlanKeeper.asksForWeighIn(profile: d.profile, weighIns: weighIns, now: d.now) {
            WeighInCard(last: weighIns.last?.weightKg) { weighingIn = true }
                .padding(.bottom, Space.s5)
        }
    }

    // MARK: Up Next

    @ViewBuilder
    private func upNext(_ d: DayData) -> some View {
        if let running = d.runningFocus {
            UpNextCard(
                overline: String(localized: "Now"), title: Content.text(running.kind), subtitle: String(localized: "Focus block"),
                primary: (String(localized: "Continue"), { tab = .work })
            ) {
                Text(running.start, style: .timer)
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.ink2)
            }
        } else if let session = d.activeSession, let routine = d.routine {
            UpNextCard(
                overline: String(localized: "Now"), title: Content.text(routine.name),
                subtitle: String(localized: "\(d.setsLogged) of \(d.setsPlanned) sets"),
                primary: (String(localized: "Continue"), { workoutRoutine = routine })
            ) {
                Text(session.startedAt, style: .timer)
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.ink2)
            }
        } else if let block = DayPlanner.upFirst(d.blocks, now: d.now) {
            let used = d.postponed[block.area]
            UpNextCard(
                overline: block.start <= d.now ? String(localized: "Now") : String(localized: "Up Next"),
                title: block.displayTitle,
                subtitle: "\(Clock.range(block.start, block.end)) · \(block.displaySubtitle)",
                primary: primaryAction(for: block, data: d),
                secondary: block.canPostpone && used == nil ? (String(localized: "Postpone"), { postponeArea = block.area }) : nil,
                note: used.map { String(localized: "Postponed \(Clock.duration($0))") }
            ) {
                Text(block.start <= d.now ? String(localized: "until \(Clock.time(block.end))") : Clock.countdown(to: block.start, now: d.now))
                    .font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.ink2)
            }
        } else if d.closedToday {
            Card {
                Label("Day Closed", systemImage: "checkmark").font(.headline).foregroundStyle(Theme.ink)
                Text("Nothing left today. See you tomorrow.").font(.subheadline).foregroundStyle(Theme.ink2)
            }
        } else {
            UpNextCard(
                overline: String(localized: "Evening"), title: String(localized: "Close Today"),
                subtitle: String(localized: "Thirty seconds to keep your streak."),
                primary: (String(localized: "Close Today"), { showClose = true })
            ) { EmptyView() }
        }
    }

    private func primaryAction(for block: DayBlock, data d: DayData) -> (title: String, action: () -> Void)? {
        switch block.kind {
        case .workout:
            return (String(localized: "Start Workout"), { workoutRoutine = d.routine })
        case .meal(let name):
            return (String(localized: "Log Meal"), {
                guard let meal = meals.first(where: { $0.name == name }) else { return }
                context.insert(MealLog(day: .now, mealName: meal.name, proteinG: meal.proteinG, kcal: meal.kcal, asPlanned: true))
            })
        case .focus(let kind):
            return (String(localized: "Start Focus"), {
                context.insert(FocusSession(kind: kind))
                tab = .work
            })
        case .meeting:
            return nil
        }
    }
}

// MARK: - Streak strip

/// "12-day streak" and the last seven days, edge to edge, with no card.
struct StreakStrip: View {
    let streak: StreakSummary
    let closedToday: Bool
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "flame").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.accent)
                Text(streak.current > 0 ? String(localized: "\(streak.current)-day streak") : String(localized: "Start a streak today"))
                    .font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                Text(milestoneText).font(.footnote).foregroundStyle(Theme.ink2)
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let day = Calendar.current.date(byAdding: .day, value: i - 6, to: now) ?? now
                    let isToday = i == 6
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isToday ? Theme.ink : Theme.ink2)
                        DayCircle(state: state(i), number: Calendar.current.component(.day, from: day))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(streak.current > 0 ? String(localized: "\(streak.current)-day streak") + ". " + milestoneText : String(localized: "No streak yet"))
        .accessibilityHint("Opens Progress")
    }

    private var milestoneText: String {
        let left = streak.nextMilestone - streak.current
        return String(localized: "\(left) days to the next milestone")
    }

    private func state(_ index: Int) -> DayCircle.State {
        let closed = streak.lastSeven.indices.contains(index) && streak.lastSeven[index]
        if index == 6 { return closed ? .closed : .today }
        return closed ? .closed : .missed
    }
}

struct DayCircle: View {
    enum State { case closed, today, missed }
    let state: State
    let number: Int

    var body: some View {
        ZStack {
            switch state {
            case .closed:
                Circle().fill(Theme.emberWash)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.accent)
            case .today:
                Circle().strokeBorder(Theme.accent, lineWidth: 2)
                Text("\(number)").font(.metric(15, weight: .semibold)).foregroundStyle(Theme.ink)
            case .missed:
                Circle().fill(Theme.fill)
            }
        }
        .frame(width: 34, height: 34)
    }
}

/// For plans written before the body numbers were asked.
private struct NewQuestionsCard: View {
    let open: () -> Void

    var body: some View {
        Card {
            HStack(spacing: 6) {
                SignalDot()
                Overline(String(localized: "Your Plan Can Fit You Better"))
            }
            Text("Calories, protein, water and meals now follow your body and your goal. A few questions, and your history stays.")
                .font(.subheadline).foregroundStyle(Theme.ink2)
            Button("Update My Plan", action: open).buttonStyle(.filled())
        }
    }
}

// MARK: - Stat strip

/// One card, three columns: Train, Protein, Focus. A column opens its tab.
struct StatStrip: View {
    let data: DayData
    let open: (AppTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            column(
                String(localized: "Train"), symbol: "dumbbell", tab: .train,
                value: trainValue, unit: trainUnit, progress: data.routine == nil ? nil : data.trainProgress
            )
            divider
            if data.profile.tracksProtein {
                column(String(localized: "Protein"), symbol: "fork.knife", tab: .eat,
                       value: "\(Int(data.proteinToday))/\(Int(data.profile.proteinTargetG))", unit: "g", progress: data.eatProgress)
            } else {
                column(String(localized: "Meals"), symbol: "fork.knife", tab: .eat,
                       value: "\(data.mealsLogged.count)/\(data.mealCount)", unit: "", progress: data.eatProgress)
            }
            divider
            column(String(localized: "Focus"), symbol: "scope", tab: .work, value: focusValue,
                   unit: data.focusPlannedToday == 0 ? "" : String(localized: "h", comment: "Unit after hours of focus: 1.5/4 h"),
                   progress: data.focusPlannedToday == 0 ? nil : data.workProgress)
        }
        .padding(.top, 14)
        .padding(.bottom, Space.s4)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Theme.cardEdge, lineWidth: 0.5) }
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(width: 0.5).padding(.vertical, 2)
    }

    private var trainValue: String {
        data.routine == nil ? String(localized: "Rest") : "\(data.setsLogged)/\(data.setsPlanned)"
    }
    private var trainUnit: String { data.routine == nil ? "" : String(localized: "sets", comment: "Unit after done/planned sets: 3/12 sets") }

    private var focusValue: String {
        guard data.focusPlannedToday > 0 else { return String(localized: "Off", comment: "No focus planned today") }
        let fmt: (Int) -> String = { m in
            let h = Double(m) / 60
            return h.formatted(.number.precision(.fractionLength(0...1)))
        }
        return "\(fmt(data.focusDoneToday))/\(fmt(data.focusPlannedToday))"
    }

    private func column(_ name: String, symbol: String, tab: AppTab, value: String, unit: String, progress: Double?) -> some View {
        Button { open(tab) } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label {
                    Text(name)
                } icon: {
                    Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                }
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.8) // "Antrenman" is wider than "Train"
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(.metric(17, weight: .semibold)).foregroundStyle(Theme.ink)
                    if !unit.isEmpty { Text(unit).font(.footnote).foregroundStyle(Theme.ink2) }
                }
                if let progress {
                    ProgressBar(progress: progress)
                } else {
                    Color.clear.frame(height: 4)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Opens \((tab == .train ? Area.train : tab == .eat ? Area.eat : Area.work).title)", comment: "The name of a tab"))
    }
}

// MARK: - Time rail

/// What is still ahead, on a line of nodes. The next block is emphasized.
struct TimeRail: View {
    let blocks: [DayBlock]
    let now: Date

    var body: some View {
        RailList(items: blocks.enumerated().map { index, block in
            RailItem(block: block, emphasized: index == 0)
        })
    }
}

/// One row on a time rail: start time, a node with an icon, title and detail, length.
struct RailItem: Identifiable {
    var id: String
    var start: Date
    var symbol: String
    var title: String
    var detail: String
    var minutes: Int?
    /// The next block: accent node and semibold text.
    var emphasized = false
}

extension RailItem {
    init(block: DayBlock, emphasized: Bool = false, detail: String? = nil) {
        self.init(
            id: block.id,
            start: block.start,
            symbol: block.symbol,
            title: block.displayTitle,
            detail: detail ?? block.railDetail,
            minutes: Int(block.end.timeIntervalSince(block.start) / 60),
            emphasized: emphasized
        )
    }
}

struct RailList: View {
    let items: [RailItem]
    var quietNode: Color = Theme.fill

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item, last: index == items.count - 1)
            }
        }
    }

    private func row(_ item: RailItem, last: Bool) -> some View {
        let strong = item.emphasized
        return HStack(alignment: .top, spacing: Space.s3) {
            Text(Clock.time(item.start))
                .font(strong ? .subheadline.weight(.semibold).monospacedDigit() : .subheadline.monospacedDigit())
                .foregroundStyle(strong ? Theme.ink : Theme.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 42, alignment: .trailing)
                .padding(.top, 4)
            ZStack(alignment: .top) {
                if !last {
                    Rectangle().fill(Theme.line).frame(width: 1.5).padding(.top, 28)
                }
                ZStack {
                    Circle().fill(strong ? Theme.accent : quietNode)
                    Image(systemName: item.symbol).font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(strong ? Theme.onEmber : Theme.ink2)
                }
                .frame(width: 28, height: 28)
            }
            .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(strong ? .body.weight(.semibold) : .body).foregroundStyle(Theme.ink)
                Text(item.detail).font(.footnote).foregroundStyle(Theme.ink2).lineLimit(1)
            }
            .padding(.top, 2)
            Spacer(minLength: Space.s2)
            if let minutes = item.minutes {
                Text(Clock.duration(minutes))
                    .font(.footnote.monospacedDigit()).foregroundStyle(Theme.ink2)
                    .padding(.top, 5)
            }
        }
        .frame(minHeight: 58, alignment: .top)
        .accessibilityElement(children: .combine)
    }
}

extension DayBlock {
    var symbol: String {
        switch kind {
        case .focus: "scope"
        case .meeting: "calendar"
        case .workout: "dumbbell"
        case .meal: "fork.knife"
        }
    }

    /// The title in the app's language. Meeting titles come from the calendar as written.
    var displayTitle: String {
        if case .meeting = kind { return title }
        return Content.text(title)
    }

    /// The routine's focus or the meal idea in the app's language, or the calendar's name.
    var displaySubtitle: String {
        switch kind {
        case .meeting: subtitle
        case .focus: String(localized: "Focus block")
        case .workout, .meal: Content.text(subtitle)
        }
    }

    var railDetail: String {
        let base: String = switch kind {
        case .meeting: String(localized: "Meeting")
        default: displaySubtitle
        }
        return postponedMinutes > 0 ? "\(base) · \(String(localized: "Postponed \(Clock.duration(postponedMinutes))"))" : base
    }
}
