import DesignSystem
import Domain
import Persistence
import SwiftUI

/// What the Today tab shows under its header.
enum TodayMode: Hashable { case day, week }

/// A later day opened from the Week list.
struct DayAhead: Identifiable {
    let date: Date
    var id: Date { date }
}

// MARK: - Day | Week control

/// Two-part glass capsule in the Today header.
struct DayWeekControl: View {
    @Binding var mode: TodayMode

    var body: some View {
        HStack(spacing: 0) {
            segment("Day", .day)
            segment("Week", .week)
        }
        .padding(3.5)
        .glassEffect(.regular, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show the day or the week")
    }

    private func segment(_ title: LocalizedStringKey, _ value: TodayMode) -> some View {
        let selected = mode == value
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { mode = value }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Theme.ink : Theme.ink2)
                .frame(width: 58, height: 36)
                .background(selected ? Theme.track : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
    }
}

// MARK: - Week

/// Seven days from today: a strip, then one card per day.
struct WeekView: View {
    let days: [DayData]
    let now: Date
    let showsMeetings: Bool
    let open: (Date) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                WeekAheadStrip(days: days, now: now, showsMeetings: showsMeetings) { index in
                    withAnimation(.snappy) { proxy.scrollTo(index, anchor: .top) }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, Space.s5)

                VStack(spacing: Space.s2) {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                        Button { open(day.now) } label: {
                            WeekDayCard(day: day, isToday: index == 0, now: now, showsMeetings: showsMeetings)
                        }
                        .buttonStyle(.plain)
                        .id(index)
                    }
                }
            }
        }
    }
}

extension DayData {
    var workoutBlock: DayBlock? {
        blocks.first { if case .workout = $0.kind { true } else { false } }
    }

    var meetingCount: Int {
        blocks.filter { if case .meeting = $0.kind { true } else { false } }.count
    }

    var hasWorkoutAhead: Bool { routine != nil && !workoutDone }
}

/// "4 h", "1.5 h", "45 min".
private func hoursText(_ minutes: Int) -> String {
    if minutes < 60 { return String(localized: "\(minutes) min") }
    let hours = (Double(minutes) / 60).formatted(.number.precision(.fractionLength(0...1)))
    return String(localized: "\(hours) h", comment: "Hours with one decimal: 1.5 h")
}

/// Words that follow a number shown in its own style ("3" then "meals").
/// String catalogs only allow plural forms when the number is part of the text, so each form is its own key.
enum Words {
    static func meals(_ count: Int) -> String {
        count == 1
            ? String(localized: "meal", comment: "After the number 1, shown separately")
            : String(localized: "meals", comment: "After a number other than 1")
    }

    static func meetings(_ count: Int) -> String {
        count == 1
            ? String(localized: "meeting", comment: "After the number 1, shown separately")
            : String(localized: "meetings", comment: "After a number other than 1")
    }

    static func days(_ count: Int) -> String {
        count == 1
            ? String(localized: "day", comment: "After the number 1, shown separately")
            : String(localized: "days", comment: "After a number other than 1")
    }

    static var focus: String { String(localized: "focus", comment: "After hours of focus: 4 h focus") }
    static var protein: String { String(localized: "protein", comment: "After grams of protein: 140 g protein") }
}

struct WeekAheadStrip: View {
    let days: [DayData]
    let now: Date
    let showsMeetings: Bool
    let select: (Int) -> Void

    var body: some View {
        let workouts = days.filter(\.hasWorkoutAhead).count
        let focus = days.reduce(0) { $0 + $1.focusPlannedToday }
        let meetings = days.reduce(0) { $0 + $1.meetingCount }
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "dumbbell").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(workouts == 0 ? String(localized: "No workouts planned") : String(localized: "\(workouts) workouts ahead"))
                    .font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                Text(summary(focus: focus, meetings: meetings)).font(.footnote).foregroundStyle(Theme.ink2)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    Button { select(index) } label: {
                        VStack(spacing: 6) {
                            Text(day.now.formatted(.dateTime.weekday(.narrow)))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(index == 0 ? Theme.ink : Theme.ink2)
                            mark(index: index, day: day)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        day.now.formatted(.dateTime.weekday(.wide).day()) + ", "
                            + (day.routine.map { Content.text($0.name) } ?? String(localized: "rest day"))
                    )
                }
            }
        }
    }

    private func summary(focus: Int, meetings: Int) -> String {
        var parts = [String(localized: "\(hoursText(focus)) focus")]
        if showsMeetings { parts.append(String(localized: "\(meetings) meetings")) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func mark(index: Int, day: DayData) -> some View {
        let number = Text("\(Calendar.current.component(.day, from: day.now))")
        ZStack {
            if index == 0 {
                Circle().strokeBorder(Theme.accent, lineWidth: 2)
                number.font(.metric(15, weight: .semibold)).foregroundStyle(Theme.ink)
            } else if day.routine != nil {
                Circle().fill(Theme.fill)
                number.font(.metric(15, weight: .semibold)).foregroundStyle(Theme.ink)
            } else {
                number.font(.metric(15, weight: .regular)).foregroundStyle(Theme.ink2)
            }
        }
        .frame(width: 34, height: 34)
    }
}

// MARK: - Day card

struct WeekDayCard: View {
    let day: DayData
    let isToday: Bool
    let now: Date
    let showsMeetings: Bool

    var body: some View {
        HStack(alignment: .top, spacing: Space.s3) {
            dateColumn.frame(width: 40)
            VStack(alignment: .leading, spacing: 0) {
                titleLine
                DayRibbon(blocks: day.blocks, now: isToday ? now : nil)
                    .padding(.vertical, 9)
                counts
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 14)
        .padding(.leading, 10)
        .padding(.trailing, Space.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Theme.cardEdge, lineWidth: 0.5) }
        .contentShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(isToday ? String(localized: "Shows today") : String(localized: "Opens the plan for this day"))
    }

    private var dateColumn: some View {
        VStack(spacing: 2) {
            Text((isToday ? String(localized: "Today") : day.now.formatted(.dateTime.weekday(.abbreviated))).localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isToday ? Theme.ink : Theme.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            let number = Text("\(Calendar.current.component(.day, from: day.now))").font(.metric(22, weight: .semibold)).foregroundStyle(Theme.ink)
            if isToday {
                number.font(.metric(15, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .overlay { Circle().strokeBorder(Theme.accent, lineWidth: 2) }
            } else {
                number
            }
        }
    }

    @ViewBuilder
    private var titleLine: some View {
        if let routine = day.routine {
            HStack(alignment: .firstTextBaseline) {
                Text(Content.text(routine.name)).font(.headline).foregroundStyle(Theme.ink).lineLimit(1)
                Spacer(minLength: Space.s2)
                if let block = day.workoutBlock {
                    Text("\(Clock.time(block.start)) · \(Clock.duration(Int(block.end.timeIntervalSince(block.start) / 60)))")
                        .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                }
            }
        } else {
            Text("Rest Day").font(.headline).foregroundStyle(Theme.ink2)
        }
    }

    private var counts: some View {
        HStack(spacing: 14) {
            if day.mealCount > 0 { count("fork.knife", day.mealCount, Words.meals(day.mealCount)) }
            if day.focusPlannedToday > 0 { count("scope", nil, Words.focus, lead: hoursText(day.focusPlannedToday)) }
            if showsMeetings, day.meetingCount > 0 { count("calendar", day.meetingCount, Words.meetings(day.meetingCount)) }
            if day.focusPlannedToday == 0, !(showsMeetings && day.meetingCount > 0) {
                Text("Nothing from work").font(.footnote).foregroundStyle(Theme.ink2)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }

    private func count(_ symbol: String, _ number: Int?, _ word: String, lead: String? = nil) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink2)
            Text(lead ?? "\(number ?? 0)").font(.footnote.monospacedDigit()).foregroundStyle(Theme.ink)
            Text(word).font(.footnote).foregroundStyle(Theme.ink2)
        }
    }

    private var accessibilityText: String {
        var parts = [day.now.formatted(.dateTime.weekday(.wide).day())]
        if let routine = day.routine, let block = day.workoutBlock {
            let minutes = Int(block.end.timeIntervalSince(block.start) / 60)
            parts.append(String(localized: "\(Content.text(routine.name)) at \(Clock.time(block.start)), \(minutes) minutes"))
        } else {
            parts.append(String(localized: "Rest Day"))
        }
        if day.mealCount > 0 { parts.append(String(localized: "\(day.mealCount) meals")) }
        if day.focusPlannedToday > 0 { parts.append(String(localized: "\(hoursText(day.focusPlannedToday)) of focus")) }
        if showsMeetings, day.meetingCount > 0 { parts.append(String(localized: "\(day.meetingCount) meetings")) }
        return parts.joined(separator: ", ")
    }
}

/// The shape of a day on a shared 07:00 to 23:00 scale. Decorative.
struct DayRibbon: View {
    let blocks: [DayBlock]
    /// Set for today: ended blocks fade and a line marks the time.
    let now: Date?

    private let startMinute = 7 * 60
    private let span = 16.0 * 60

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.fill).frame(height: 2)
                ForEach(blocks, id: \.id) { block in
                    let x = position(block.start) * w
                    let width = max(6, min(position(block.end) * w, w) - x)
                    let ended = now.map { block.end <= $0 } ?? false
                    Capsule()
                        .fill(ended ? Theme.ink3.opacity(0.5) : Theme.ink.opacity(0.9))
                        .frame(width: width, height: 8)
                        .offset(x: min(max(x, 0), max(w - width, 0)))
                }
                if let now {
                    Capsule().fill(Theme.accent).frame(width: 2, height: 18)
                        .offset(x: min(max(position(now) * w - 1, 0), w - 2))
                }
            }
            .frame(height: 18)
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }

    private func position(_ date: Date) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return min(max(Double(minute - startMinute) / span, 0), 1)
    }
}

// MARK: - One day ahead

/// A later day on the same rail as Rest of Today. Read only.
struct DayAheadSheet: View {
    let data: DayData
    let today: Date
    let meals: [PlannedMeal]
    let showsMeetings: Bool
    let openRoutine: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(overline).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
                        Text(data.now.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                            .font(.title2.bold()).foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                            .frame(width: Space.tapMin, height: Space.tapMin)
                            .background(Theme.fill, in: Circle())
                    }
                    .accessibilityLabel("Close")
                }
                .padding(.top, Space.s5)

                HStack(spacing: 14) {
                    if data.profile.tracksProtein { stat("fork.knife", "\(Int(data.profile.proteinTargetG)) g", Words.protein) }
                    if data.focusPlannedToday > 0 { stat("scope", hoursText(data.focusPlannedToday), Words.focus) }
                    if showsMeetings, data.meetingCount > 0 {
                        stat("calendar", "\(data.meetingCount)", Words.meetings(data.meetingCount))
                    }
                }
                .padding(.top, Space.s2)
                .padding(.bottom, Space.s5)

                RailList(items: items, quietNode: Theme.line)

                if showsMeetings {
                    Text("Meetings come from your calendars and can still change.")
                        .font(.footnote).foregroundStyle(Theme.ink2)
                        .padding(.top, Space.s4)
                }
            }
            .padding(.horizontal, Space.s4)
            .padding(.bottom, Space.s6)
        }
        .background(Theme.surface)
        .presentationDragIndicator(.visible)
    }

    private var overline: String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: today), to: data.now).day ?? 0
        return (days == 1 ? String(localized: "Tomorrow") : String(localized: "In \(days) days")).localizedUppercase
    }

    private var items: [RailItem] {
        let protein = Dictionary(meals.map { ($0.name, $0.proteinG) }, uniquingKeysWith: { a, _ in a })
        var list: [RailItem] = data.blocks.map { block in
            switch block.kind {
            case .meal(let name):
                let grams = protein[name].map { " · \(Int($0)) g" } ?? ""
                return RailItem(block: block, detail: block.displaySubtitle + grams)
            case .workout:
                return RailItem(block: block, detail: workoutDetail)
            default:
                return RailItem(block: block)
            }
        }
        let review = DayPlanner.at(max(data.profile.sleepTime - 90, 0), on: data.now, calendar: .current)
        list.append(RailItem(id: "review", start: review, symbol: "moon", title: String(localized: "Evening Review"),
                             detail: String(localized: "Close the day in 30 seconds"), minutes: nil))
        return list
    }

    private var workoutDetail: String {
        guard let routine = data.routine else { return "" }
        var muscles: [String] = []
        for item in routine.orderedItems {
            for muscle in item.exercise?.muscles ?? [] where !muscles.contains(muscle) && muscles.count < 2 {
                muscles.append(muscle)
            }
        }
        let tail = muscles.isEmpty ? Content.text(routine.focus) : muscles.map(Content.text).joined(separator: ", ")
        return String(localized: "\(routine.items.count) exercises") + (tail.isEmpty ? "" : " · \(tail)")
    }

    private func stat(_ symbol: String, _ value: String, _ word: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink2)
            Text(value).font(.footnote.monospacedDigit()).foregroundStyle(Theme.ink)
            Text(word).font(.footnote).foregroundStyle(Theme.ink2)
        }
    }
}
