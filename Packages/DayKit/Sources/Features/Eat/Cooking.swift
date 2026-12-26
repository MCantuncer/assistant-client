import Foundation
import Observation
import UserNotifications

/// What the user did with today's recipes: dishes swapped, ingredients taken out, steps done and
/// timers running. It lasts for the day, so closing a recipe or the app loses nothing.
@MainActor
@Observable
final class Cooking {
    static let shared = Cooking()

    struct Day: Codable, Equatable {
        var date = ""
        /// Meal name to how many times its dish was swapped.
        var swaps: [String: Int] = [:]
        var gathered: Set<String> = []
        var done: Set<String> = []
        /// Two-sided steps whose first side is finished.
        var flipped: Set<String> = []
        /// Timer id to the moment it ends.
        var ends: [String: Date] = [:]
        /// Timer id to the seconds left while paused.
        var paused: [String: Double] = [:]
    }

    private(set) var day: Day
    private let defaults: UserDefaults
    private static let key = "cooking.day"

    init(defaults: UserDefaults = .standard, now: Date = .now) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Day.self, from: $0) }
        day = saved?.date == Self.stamp(now) ? saved! : Day(date: Self.stamp(now))
    }

    /// The swaps of `date`; a new day starts with the planned dishes.
    func swaps(on date: Date) -> [String: Int] {
        Self.stamp(date) == day.date ? day.swaps : [:]
    }

    func swap(_ meal: String) {
        change {
            $0.swaps[meal, default: 0] += 1
            // The next dish has its own ingredients and steps.
            let old = "\(meal)|"
            $0.gathered = $0.gathered.filter { !$0.hasPrefix(old) }
            $0.done = $0.done.filter { !$0.hasPrefix(old) }
            $0.flipped = $0.flipped.filter { !$0.hasPrefix(old) }
            for id in $0.ends.keys where id.hasPrefix(old) { Self.cancelAlert(id) }
            $0.ends = $0.ends.filter { !$0.key.hasPrefix(old) }
            $0.paused = $0.paused.filter { !$0.key.hasPrefix(old) }
        }
    }

    static func id(_ meal: String, _ part: String) -> String { "\(meal)|\(part)" }

    /// Ends the id of a step that is timed for each side.
    static let twoSides = "|2x"

    func isFlipped(_ id: String) -> Bool { day.flipped.contains(id) }

    func isGathered(_ id: String) -> Bool { day.gathered.contains(id) }

    func toggleGathered(_ id: String) {
        change { if $0.gathered.remove(id) == nil { $0.gathered.insert(id) } }
    }

    func isDone(_ id: String) -> Bool { day.done.contains(id) }

    func toggleDone(_ id: String) {
        change { if $0.done.remove(id) == nil { $0.done.insert(id) } }
        if isDone(id) { stop(id) }
    }

    // MARK: Timers

    enum TimerState: Equatable {
        case idle
        case running(until: Date)
        case paused(left: Double)
    }

    func timer(_ id: String) -> TimerState {
        if let end = day.ends[id] { return .running(until: end) }
        if let left = day.paused[id] { return .paused(left: left) }
        return .idle
    }

    /// Starts, pauses or resumes. The end is a moment in time, so it holds with the screen locked.
    func tapTimer(_ id: String, seconds: Int, title: String, body: String, now: Date = .now) {
        switch timer(id) {
        case .idle:
            run(id, for: Double(seconds), title: title, body: body, now: now)
        case let .paused(left):
            run(id, for: left, title: title, body: body, now: now)
        case let .running(until):
            Self.cancelAlert(id)
            change {
                $0.ends[id] = nil
                $0.paused[id] = max(until.timeIntervalSince(now), 1)
            }
        }
    }

    func stop(_ id: String) {
        Self.cancelAlert(id)
        change {
            $0.ends[id] = nil
            $0.paused[id] = nil
        }
    }

    /// Ticks off the steps whose timers have run out.
    func finishTimers(now: Date = .now) {
        let over = day.ends.filter { $0.value <= now }.map(\.key)
        guard !over.isEmpty else { return }
        change {
            for id in over {
                $0.ends[id] = nil
                // The first side of a two-sided step asks for a turn; the second one finishes it.
                if id.hasSuffix(Self.twoSides), $0.flipped.insert(id).inserted { continue }
                $0.done.insert(id)
            }
        }
    }

    private func run(_ id: String, for seconds: Double, title: String, body: String, now: Date) {
        change {
            $0.paused[id] = nil
            $0.ends[id] = now.addingTimeInterval(seconds)
        }
        Self.alert(id, after: seconds, title: title, body: body)
    }

    private func change(_ edit: (inout Day) -> Void) {
        let today = Self.stamp(.now)
        if day.date != today { day = Day(date: today) }
        edit(&day)
        defaults.set(try? JSONEncoder().encode(day), forKey: Self.key)
    }

    private static func stamp(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    private static func alert(_ id: String, after seconds: Double, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "cook.\(id)", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        )
        Task {
            let center = UNUserNotificationCenter.current()
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            try? await center.add(request)
        }
    }

    private static func cancelAlert(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cook.\(id)"])
    }
}
