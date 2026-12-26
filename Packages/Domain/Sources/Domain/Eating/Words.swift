import Foundation

/// The languages the app speaks.
public enum Language: String, CaseIterable, Sendable {
    case en, tr

    /// The app's language for this device: Turkish when it is the first choice, English otherwise.
    public static func preferred(_ identifiers: [String] = Locale.preferredLanguages) -> Language {
        identifiers.first?.lowercased().hasPrefix("tr") == true ? .tr : .en
    }

    var locale: Locale { Locale(identifier: self == .tr ? "tr_TR" : "en_US") }
}

/// One text in every language of the app.
public struct Words: Equatable, Sendable {
    public let en: String
    public let tr: String

    public init(_ en: String, _ tr: String) {
        self.en = en
        self.tr = tr
    }

    public func callAsFunction(_ language: Language) -> String {
        language == .tr ? tr : en
    }
}
