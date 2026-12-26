import Domain
import Foundation

// Words the plan stores, shown in the app's language.
//
// The plan writes names and goals in English (exercises, cues, routines, meals, foods, focus kinds,
// goal titles) and keeps them that way in every language. Screens show them through these helpers,
// so switching languages changes every word at once and history never mixes two languages.
// Translations live in the app's `Content` string table; anything missing there shows as written.

nonisolated enum Content {
    /// The stored English `text` in the app's language.
    static func text(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        return Bundle.main.localizedString(forKey: text, value: text, table: "Content")
    }

    /// Names joined the way the language lists them: "Bench Press and Back Squat".
    static func list(_ names: [String]) -> String {
        names.map(text).formatted(.list(type: .and))
    }
}

/// Goal titles and details, which can hold numbers and lift names.
nonisolated enum GoalText {
    static func show(_ stored: String) -> String {
        guard let phrase = Phrase.read(stored, formats: GoalWriter.formats) else { return Content.text(stored) }
        let parts = phrase.arguments.map { part -> String in
            let lifts = part.components(separatedBy: GoalWriter.liftSeparator)
            return lifts.count > 1 ? Content.list(lifts) : LocalNumber.reformat(part)
        }
        return String(format: Content.text(phrase.format), locale: .current, arguments: parts)
    }
}

/// Numbers that were written into stored text, shown again in the current format.
nonisolated enum LocalNumber {
    /// "8,000" becomes "8.000" in Turkish, "0.5 kg" becomes "0,5 kg", "5%" becomes "%5".
    /// Text that is not a plain number, or a number with a unit, stays as it is.
    static func reformat(_ text: String) -> String {
        let parts = text.split(separator: " ")
        if parts.count == 2, ["kg", "lb"].contains(parts[1]), let value = number(String(parts[0])) {
            return "\(value.formatted(.number.precision(.fractionLength(0...2)))) \(parts[1])"
        }
        if text.hasSuffix("%"), let value = number(String(text.dropLast())) {
            return (value / 100).formatted(.percent.precision(.fractionLength(0...1)))
        }
        if let value = number(text) { return value.formatted(.number.precision(.fractionLength(0...2))) }
        return text
    }

    /// Reads digits with a thousands separator ("8,000", "8.000") or a decimal one ("0.5", "0,5").
    private static func number(_ text: String) -> Double? {
        guard !text.isEmpty, text.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }) else { return nil }
        if text.range(of: #"^\d{1,3}([.,]\d{3})+$"#, options: .regularExpression) != nil {
            return Double(text.filter(\.isNumber))
        }
        return Double(text.replacingOccurrences(of: ",", with: "."))
    }
}

/// The app's language, for the few places that build words from parts.
nonisolated enum AppLanguage {
    static var isTurkish: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("tr") == true }
}

nonisolated enum Turkish {
    /// The dative ending for a date written as "19 Mart": "'a", or "'e" after a front vowel.
    /// Every Turkish month name ends in a consonant, so the ending is the apostrophe and one vowel.
    static func dative(month: Int) -> String {
        // Eylül and Ekim end on a front vowel syllable; the other ten on a back one.
        month == 9 || month == 10 ? "'e" : "'a"
    }
}
