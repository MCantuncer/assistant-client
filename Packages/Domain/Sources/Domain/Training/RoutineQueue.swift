import Foundation

/// Which routine comes on which day. Routines wait in a queue across the training days,
/// so a missed session is simply the next one.
public struct RoutineQueue: Sendable {
    public struct Routine: Equatable, Sendable {
        public let name: String
        /// Calendar weekdays from the plan.
        public let weekdays: [Int]

        public init(name: String, weekdays: [Int]) {
            self.name = name
            self.weekdays = weekdays
        }
    }

    public struct Completed: Equatable, Sendable {
        public let name: String
        public let date: Date

        public init(name: String, date: Date) {
            self.name = name
            self.date = date
        }
    }

    private let routines: [Routine]
    private let completed: [Completed]
    private let today: Date
    private let calendar: Calendar
    private let trainingWeekdays: Set<Int>

    /// Routines come in plan order.
    public init(_ routines: [Routine], completed: [Completed], now: Date, calendar: Calendar = .current) {
        self.routines = routines
        self.completed = completed.filter { $0.date <= now }.sorted { $0.date < $1.date }
        self.today = calendar.startOfDay(for: now)
        self.calendar = calendar
        trainingWeekdays = Set(routines.flatMap(\.weekdays))
    }

    /// A full-body day beside an upper and a lower day keeps its weekday: it covers what was missed,
    /// and moving it would train the same muscles two days in a row.
    private var keepsWeekdays: Bool { routines.count > 1 && routines.contains { $0.name == SplitPlanner.single.name } }

    /// The index of the routine on a day: the finished one, or the planned one from today on.
    public func index(on date: Date) -> Int? {
        let day = calendar.startOfDay(for: date)
        if let done = completed.last(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
            return routines.firstIndex { $0.name == done.name } ?? scheduled(day)
        }
        guard day >= today, isTrainingDay(day) else { return nil }
        if keepsWeekdays { return scheduled(day) }

        // Training days from today up to this one, without today when it is done.
        let doneToday = completed.last.map { calendar.isDate($0.date, inSameDayAs: today) } ?? false
        let open = days(from: today, to: day).filter { isTrainingDay($0) && !(doneToday && $0 == today) }
        guard let first = open.first else { return nil }
        let start = completed.last.flatMap { last in routines.firstIndex { $0.name == last.name }.map { $0 + 1 } } ?? scheduled(first) ?? 0
        return (start + open.count - 1) % routines.count
    }

    /// The next day of a routine, today included while it is open.
    public func nextDate(of index: Int) -> Date? {
        (0..<21).lazy.compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.first { day in
            self.index(on: day) == index && !completed.contains { calendar.isDate($0.date, inSameDayAs: day) }
        }
    }

    public func isTrainingDay(_ date: Date) -> Bool { trainingWeekdays.contains(calendar.component(.weekday, from: date)) }

    private func scheduled(_ day: Date) -> Int? {
        routines.firstIndex { $0.weekdays.contains(calendar.component(.weekday, from: day)) }
    }

    private func days(from start: Date, to end: Date) -> [Date] {
        let count = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        return (0...max(count, 0)).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}
