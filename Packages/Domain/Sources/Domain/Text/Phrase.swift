import Foundation

/// A sentence the plan stores in English, written from a format with `%@` for the parts that change.
///
/// Stored text stays English in every language, so a change of language never leaves old words
/// behind. The app reads a stored sentence back into its format and parts with `read(_:formats:)`
/// and shows it in the user's language.
public struct Phrase: Equatable, Sendable {
    public let format: String
    public let arguments: [String]

    public init(_ format: String, _ arguments: String...) {
        self.init(format: format, arguments: arguments)
    }

    public init(format: String, arguments: [String]) {
        self.format = format
        self.arguments = arguments
    }

    /// The format with each `%@` filled in order.
    public var english: String {
        var result = ""
        var rest = arguments.makeIterator()
        var remaining = Substring(format)
        while let range = remaining.range(of: "%@") {
            result += remaining[..<range.lowerBound]
            result += rest.next() ?? ""
            remaining = remaining[range.upperBound...]
        }
        return result + remaining
    }

    /// The first of `formats` that wrote `text`, with the parts it filled in.
    /// Formats are tried in order, so put the more specific ones first.
    public static func read(_ text: String, formats: [String]) -> Phrase? {
        for format in formats where format.contains("%@") {
            let pattern = "^" + format.components(separatedBy: "%@").map(NSRegularExpression.escapedPattern(for:)).joined(separator: "(.+?)") + "$"
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { continue }
            let parts = (1..<match.numberOfRanges).compactMap { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
            return Phrase(format: format, arguments: parts)
        }
        return nil
    }
}
