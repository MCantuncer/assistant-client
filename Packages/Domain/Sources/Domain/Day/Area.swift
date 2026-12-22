import Foundation

/// The three areas of a day. Each can be postponed once a day.
public enum Area: String, Codable, CaseIterable, Identifiable, Sendable {
    case train, eat, work
    public var id: String { rawValue }
}
