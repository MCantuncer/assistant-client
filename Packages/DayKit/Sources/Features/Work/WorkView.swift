import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

/// Work is time, not tasks: meetings from the calendars, weekly focus allocations and a focus timer.
struct WorkView: View {
    @Environment(\.modelContext) private var context
    @Environment(CalendarService.self) private var calendars
    @Query(sort: \Allocation.order) private var allocations: [Allocation]
    @Query(sort: \FocusSession.start, order: .reverse) private var focusSessions: [FocusSession]
    @State private var selectedKind: String?

    var body: some View {
        let meetings = calendars.meetings(on: .now)
        let running = focusSessions.first { $0.end == nil }
        let weekStart = Clock.startOfWeek()

        Screen(title: String(localized: "Work")) {
            focusCard(running: running)
                .padding(.top, Space.s2)

            if let next = meetings.first(where: { $0.end > .now }) {
                Card {
                    HStack {
                        Overline(next.start <= .now ? String(localized: "In a Meeting") : String(localized: "Next Meeting"), color: Theme.work)
                        Spacer()
                        Text(Clock.relative(next.start, end: next.end)).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
                    }
                    Text(next.title).font(.headline).foregroundStyle(Theme.ink)
                    let times = "\(next.start.formatted(date: .omitted, time: .shortened)) – \(next.end.formatted(date: .omitted, time: .shortened))"
                    Text(verbatim: "\(times) · \(next.calendar)")
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                }
                .padding(.top, Space.s3)
            }

            SectionHeader(String(localized: "Focus This Week"))
            InsetGroup {
                if allocations.isEmpty {
                    Text("No focus allocations yet.").font(.subheadline).foregroundStyle(Theme.ink3)
                        .frame(maxWidth: .infinity, minHeight: Space.row)
                }
                ForEach(allocations) { a in
                    let spent = focusSessions.filter { $0.kind == a.kind && $0.start >= weekStart }.reduce(0) { $0 + $1.minutes }
                    AllocationRow(allocation: a, spent: spent)
                    if a.id != allocations.last?.id { RowDivider() }
                }
            }

            SectionHeader(String(localized: "Meetings Today"), trailing: meetings.isEmpty ? nil : "\(meetings.count)")
            if !calendars.authorized {
                Card {
                    Text("Connect your calendars to see meetings and the open time between them.")
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                    Button("Connect Calendars") { Task { await calendars.requestAccess() } }.buttonStyle(.gray)
                }
            } else if meetings.isEmpty {
                Text("No meetings today.").font(.subheadline).foregroundStyle(Theme.ink3)
            } else {
                InsetGroup {
                    ForEach(meetings, id: \.id) { m in
                        HStack(spacing: Space.s3) {
                            Capsule().fill(m.end < .now ? Theme.track : Theme.work).frame(width: 4, height: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.title).font(.body).foregroundStyle(m.end < .now ? Theme.ink3 : Theme.ink)
                                Text(m.calendar).font(.subheadline).foregroundStyle(Theme.ink2)
                            }
                            Spacer()
                            Text(m.start.formatted(date: .omitted, time: .shortened)).font(.metricSM).foregroundStyle(Theme.ink2)
                        }
                        .padding(.horizontal, Space.s4).frame(minHeight: Space.row2)
                        if m.id != meetings.last?.id { RowDivider(inset: 32) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func focusCard(running: FocusSession?) -> some View {
        Card {
            if let running {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let seconds = Int(ctx.date.timeIntervalSince(running.start))
                    VStack(alignment: .leading, spacing: Space.s2) {
                        Overline(String(localized: "Focusing · \(Content.text(running.kind))"), color: Theme.work)
                        Text(String(format: "%d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60))
                            .font(.metricXL).foregroundStyle(Theme.ink).contentTransition(.numericText())
                    }
                }
                Button("Stop Focus") { running.end = .now }
                    .buttonStyle(.filled())
                    .sensoryFeedback(.success, trigger: running.end)
            } else {
                Overline(String(localized: "Focus Timer"), color: Theme.work)
                Picker("Kind of Work", selection: Binding(get: { selectedKind ?? allocations.first?.kind ?? "" }, set: { selectedKind = $0 })) {
                    ForEach(allocations) { Text(Content.text($0.kind)).tag($0.kind) }
                }
                .pickerStyle(.segmented)
                Button("Start Focus") {
                    let kind = selectedKind ?? allocations.first?.kind ?? "Focus"
                    context.insert(FocusSession(kind: kind))
                }
                .buttonStyle(.filled())
            }
        }
    }
}

struct AllocationRow: View {
    let allocation: Allocation
    let spent: Int

    var body: some View {
        let p = allocation.weeklyMinutes > 0 ? min(Double(spent) / Double(allocation.weeklyMinutes), 1) : 0
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack {
                Text(Content.text(allocation.kind)).font(.body).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(spent.minutesText) of \(allocation.weeklyMinutes / 60) h").font(.metricSM).foregroundStyle(Theme.ink2)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(LinearGradient(colors: [Theme.work.opacity(0.5), Theme.work.opacity(0.5 + 0.5 * p)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(geo.size.width * p, p > 0 ? 6 : 0))
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s3)
        .frame(minHeight: Space.row2)
    }
}
