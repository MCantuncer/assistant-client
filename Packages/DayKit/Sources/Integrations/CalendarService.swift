import EventKit
import Foundation
import Observation
import Domain
import OSLog

/// Reads meetings through EventKit: every calendar added in iOS Settings,
/// including several Google accounts, with one permission and a switch per calendar.
@Observable
public final class CalendarService {
    private let store = EKEventStore()
    private let log = Logger(subsystem: "com.mcantuncer.dayvam", category: "calendar")
    public private(set) var authorized = EKEventStore.authorizationStatus(for: .event) == .fullAccess
    public private(set) var calendars: [EKCalendar] = []

    private static let disabledKey = "disabledCalendarIDs"
    public var disabledIDs: Set<String> {
        didSet { UserDefaults.standard.set(Array(disabledIDs), forKey: Self.disabledKey) }
    }

    public init() {
        disabledIDs = Set(UserDefaults.standard.stringArray(forKey: Self.disabledKey) ?? [])
        if authorized { reload() }
    }

    public func requestAccess() async {
        do {
            authorized = try await store.requestFullAccessToEvents()
        } catch {
            log.error("Calendar access failed: \(error.localizedDescription, privacy: .public)")
            authorized = false
        }
        if authorized { reload() }
    }

    public func reload() {
        calendars = store.calendars(for: .event).sorted { $0.title < $1.title }
    }

    public func isOn(_ calendar: EKCalendar) -> Bool { !disabledIDs.contains(calendar.calendarIdentifier) }

    public func set(_ calendar: EKCalendar, on: Bool) {
        if on { disabledIDs.remove(calendar.calendarIdentifier) } else { disabledIDs.insert(calendar.calendarIdentifier) }
    }

    public func meetings(on day: Date, calendar cal: Calendar = .current) -> [MeetingInput] {
        guard authorized else { return [] }
        let start = cal.startOfDay(for: day)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        let enabled = calendars.filter(isOn)
        guard !enabled.isEmpty else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: enabled)
        return store.events(matching: predicate)
            .filter { !$0.isAllDay }
            .map { MeetingInput(id: $0.eventIdentifier ?? UUID().uuidString, title: $0.title ?? String(localized: "Meeting"),
                                calendar: $0.calendar.title, start: $0.startDate, end: $0.endDate) }
    }
}
