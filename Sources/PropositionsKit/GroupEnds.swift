import Foundation

/// The ends of all groups of a text, found in one pass from its last character to its first: what
/// `LatexText.group` gives for a group whose end is far away or missing (issue 334).
final class GroupEnds {
    private let text: [Character]
    /// For each closing delimiter and each index, where a group closes whose content is read from that index on.
    private var tables: [Character: [Int]] = [:]
    /// For each index, the first closing brace from it on.
    private var closing: [Int] = []
    private static let none = -1

    private init(_ text: [Character]) { self.text = text }

    private static let key = "PropositionsKit.GroupEnds"

    /// Those of a text. The ones of the last text asked for on this thread are kept. They hold that text, so an array
    /// that is changed meanwhile is copied first, and one with the same storage is the same text.
    static func of(_ text: [Character]) -> GroupEnds {
        func storage(_ text: [Character]) -> UnsafePointer<Character>? { text.withUnsafeBufferPointer(\.baseAddress) }
        let kept = Thread.current.threadDictionary
        if let last = kept[key] as? GroupEnds, last.text.count == text.count, storage(last.text) == storage(text) { return last }
        let ends = GroupEnds(text)
        kept[key] = ends
        return ends
    }

    /// The index of the delimiter that closes a group whose content starts at `start`; nil when none does.
    func end(from start: Int, closing close: Character) -> Int? {
        let end = table(close)[start]
        return end == Self.none ? nil : end
    }

    /// The index of the first closing brace from `start` on, whatever stands before it; nil when none follows.
    func brace(from start: Int) -> Int? {
        if closing.isEmpty {
            closing = [Int](repeating: Self.none, count: text.count + 1)
            for index in text.indices.reversed() { closing[index] = text[index] == "}" ? index : closing[index + 1] }
        }
        return closing[start] == Self.none ? nil : closing[start]
    }

    private func table(_ close: Character) -> [Int] {
        if let table = tables[close] { return table }
        let braces = close == "}" ? nil : table("}")
        // Two more than the text has, for the character after a backslash that is the last one.
        var ends = [Int](repeating: Self.none, count: text.count + 2)
        for index in text.indices.reversed() {
            switch text[index] {
            case "\\": ends[index] = ends[index + 2]
            case close: ends[index] = index
            case "{":
                let inner = braces?[index + 1] ?? ends[index + 1]
                if inner != Self.none { ends[index] = ends[inner + 1] }
            default: ends[index] = ends[index + 1]
            }
        }
        tables[close] = ends
        return ends
    }
}
