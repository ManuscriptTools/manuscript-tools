import Foundation

/// What the entries of BibTeX files print, as far as the files say it: each entry with the names of `@string`
/// replaced by what they stand for, followed by the entries it inherits from (`crossref`, and `xdata` of
/// biblatex) and by the members of an `@set`. A judgment of an entry was made for this text (issue 50): the same words in the entry can print
/// another journal or another year.
///
/// Strings that use one another can double at each step, and so can what entries take in. The length of a text is
/// therefore counted before the text is built, and one over a limit is not built at all (issue 330): a part of it would
/// pass for the whole.
struct BibPrinted {
    /// The most bytes, in UTF-8, that are built. No bibliography of an article comes near them.
    struct Limits {
        /// The value of one string.
        var string = 100_000
        /// One entry with the entries it takes in.
        var entry = 1_000_000
        /// The values of all strings and what all entries print, each once, with the keys of the entries they take in.
        var all = 100_000_000
    }

    let limits: Limits

    init(limits: Limits = Limits()) { self.limits = limits }

    /// The value of a string as it is written, delimiters included, the names in it replaced; or the string that is
    /// too long, this one or one that this one uses, with its place.
    private enum Value {
        case text(String)
        case tooLong(Message)
    }

    private struct Entry {
        let key: String
        let place: Message
        /// Nil when it is not built, for the reason in `tooLong`.
        var text: String?
        var tooLong: Message = ""
        /// The fields that name other entries, as the file has them: for a text that cannot be read as an entry again.
        var inherited: [String] = []
    }

    private var strings: [String: Value] = [:]
    /// The names that the file being read defines somewhere, for one that is used before its definition.
    private var later: [String: Value] = [:]
    private var entries: [Entry] = []
    private var files: [String] = []
    /// The strings that are too long themselves, with their places, in order.
    private var longStrings: [Message] = []
    private var isNamed: Set<[Int]> = []
    /// The bytes counted for `limits.all` so far. Over the limit nothing more is built, and no entry has a text.
    private var built = 0

    private var isFull: Bool { built > limits.all }

    /// Takes the next file: its entries, and the bodies of its `@string`, each with the number of entries before it.
    /// `line` gives the line of an offset of the file.
    mutating func take(_ text: [Character], file: String, _ found: [(key: String, offset: Int)], strings bodies: [(body: Range<Int>, before: Int)], line: (Int) -> Int) {
        files.append(file)
        var left = bodies[...]
        // An entry is read with the names that are defined before it; one defined later is better than none.
        let before = strings, counted = built
        for item in bodies { define(text, item.body, line) }
        (later, strings) = (strings, before)
        // The same strings are defined again below, each where it stands, and count there.
        if !isFull { built = counted }
        defer { later = [:] }
        for (index, item) in zip(found, BibFile.records(text)).enumerated() {
            while let next = left.first, next.before <= index { define(text, next.body, line); left.removeFirst() }
            var entry = Entry(key: item.0.key, place: "\(at: file, line(item.0.offset))")
            defer { entries.append(entry) }
            guard !isFull else { continue }
            let open = text[item.0.offset...].firstIndex { $0 == "{" || $0 == "(" }!
            let end = AuditCitations.record(text, at: open)?.end ?? text.count
            let pieces = pieces(text, item.0.offset..<end, from: open + 1)
            if let string = pieces.lazy.compactMap(\.tooLong).first { entry.tooLong = "which uses the string \(string)"; continue }
            guard count(pieces, upTo: limits.entry) else { entry.tooLong = tooLong; continue }
            entry.text = Self.built(pieces)
            entry.inherited = Self.inherited(item.1.fields)
        }
        for item in left { define(text, item.body, line) }
    }

    private static func inherited(_ fields: [String: String]) -> [String] { ["crossref", "xdata", "entryset"].compactMap { fields[$0] } }

    private var tooLong: Message { "which prints more than \(limits.entry) bytes with what it takes in" }

    private mutating func define(_ text: [Character], _ body: Range<Int>, _ line: (Int) -> Int) {
        guard !isFull, let equals = text[body].firstIndex(of: "=") else { return }
        let name = String(text[body.lowerBound..<equals]).trimmingCharacters(in: .whitespacesAndNewlines)
        let pieces = pieces(text, (equals + 1)..<body.upperBound, from: equals + 1, isValue: true)
        if let string = pieces.lazy.compactMap(\.tooLong).first {
            strings[name.lowercased()] = .tooLong(string)
        } else if count(pieces, upTo: limits.string) {
            let value = Self.built(pieces)
            // Mostly the value found before, which is not kept twice. Byte for byte: to Swift two encodings of é are equal.
            if case let .text(known)? = later[name.lowercased()], known.utf8.elementsEqual(value.utf8) { strings[name.lowercased()] = .text(known) } else { strings[name.lowercased()] = .text(value) }
        } else if !isFull {
            let string: Message = "\(shared: name) at \(at: files.last!, line(body.lowerBound))"
            strings[name.lowercased()] = .tooLong(string)
            if isNamed.insert([files.count, body.lowerBound]).inserted { longStrings.append(string) }
        }
    }

    /// A part of a text: characters of the file, or the value of a name.
    private enum Piece {
        case written(ArraySlice<Character>)
        case value(Value)

        var text: String {
            switch self {
            case let .written(characters): String(characters)
            case let .value(.text(text)): text
            case .value(.tooLong): ""
            }
        }
        var tooLong: Message? { if case let .value(.tooLong(string)) = self { string } else { nil } }
        var size: Int {
            switch self {
            case let .written(characters): characters.reduce(0) { $0 + $1.utf8.count }
            case let .value(.text(text)): text.utf8.count
            case .value(.tooLong): 0
            }
        }
    }

    /// Whether the parts together are within a limit, and within what is left for all. What is counted is built.
    private mutating func count(_ pieces: [Piece], upTo limit: Int) -> Bool {
        let size = pieces.reduce(0) { $0 + $1.size }
        guard size <= limit else { return false }
        built += size
        return !isFull
    }

    private static func built(_ pieces: [Piece]) -> String { AuditCitations.collapsed(pieces.reduce(into: "") { $0 += $1.text }) }

    /// A stretch of a file in parts, each name of `@string` in a value one of its own. Values are read from `from` on.
    private func pieces(_ text: [Character], _ range: Range<Int>, from: Int, isValue startsInValue: Bool = false) -> [Piece] {
        var out: [Piece] = [], copied = range.lowerBound
        var index = from, depth = 0, isQuoted = false, isValue = startsInValue
        while index < range.upperBound {
            let ch = text[index]
            if depth == 0, !isQuoted {
                if ch == "=" || ch == "#" { isValue = true } else if ch == "," { isValue = false }
                if isValue, !ch.isWhitespace, !ch.isNumber, !"{}()\",#=".contains(ch) {
                    let start = index
                    while index < range.upperBound, !text[index].isWhitespace, !"{}()\",#=".contains(text[index]) { index += 1 }
                    let name = String(text[start..<index]).lowercased()
                    guard let value = strings[name] ?? later[name] else { continue }
                    out += [.written(text[copied..<start]), .value(value)]
                    copied = index
                    continue
                }
            }
            if ch == "{" { depth += 1 } else if ch == "}" { depth = max(0, depth - 1) } else if ch == "\"", depth == 0 { isQuoted.toggle() }
            index += 1
        }
        return out + [.written(text[copied..<range.upperBound])]
    }

    /// What each entry prints, in the order in which they were taken, nil for one that is not built; and what is not
    /// built, with its place.
    func texts() -> (printed: [String?], notRead: [Message]) {
        var exact: [JSONKey: Int] = [:], folded: [String: Int] = [:]
        for (index, entry) in entries.enumerated() {
            if exact[JSONKey(entry.key)] == nil { exact[JSONKey(entry.key)] = index }
            // BibTeX does not tell capitals in a `crossref` apart, biber does.
            if folded[entry.key.lowercased()] == nil { folded[entry.key.lowercased()] = index }
        }
        var notRead = NotRead(), built = built
        for string in longStrings { notRead.add("string", "strings", string, "which is longer than \(limits.string) bytes") }
        // The entries each one takes in, read from the text with the names of strings replaced, so that
        // `crossref = name` is followed too. An entry that is named twice, or that is not there, is not kept.
        var parents = [[Int32]](repeating: [], count: entries.count)
        for (index, entry) in entries.enumerated() {
            guard built <= limits.all, let text = entry.text else { continue }
            var seen: Set<Int> = [index]
            for value in BibFile.records(Array(text)).first.map({ Self.inherited($0.fields) }) ?? entry.inherited {
                for name in value.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !name.isEmpty {
                    guard let parent = exact[JSONKey(name)] ?? folded[name.lowercased()], seen.insert(parent).inserted else { continue }
                    parents[index].append(Int32(parent))
                    built += entries[parent].key.utf8.count
                }
            }
        }
        var printed: [String?] = []
        for index in entries.indices {
            guard built <= limits.all else { break }
            var order = [index], seen: Set<Int> = [index], next = 0, size = 0, reason: Message?
            while next < order.count, reason == nil {
                let entry = entries[order[next]]
                if let text = entry.text {
                    size += text.utf8.count
                    if size > limits.entry { reason = tooLong }
                    order += parents[order[next]].map(Int.init).filter { seen.insert($0).inserted }
                } else {
                    reason = next == 0 ? entry.tooLong : "which takes in the entry \(shared: entry.key) at \(entry.place)"
                }
                next += 1
            }
            // Its own text is counted already.
            if order.count > 1 { built += size - entries[index].text!.utf8.count }
            if let reason { notRead.addEntry("\(name: entries[index].key) at \(entries[index].place)", reason) }
            printed.append(reason == nil ? order.map { entries[$0].text! }.joined(separator: " ") : nil)
        }
        guard built <= limits.all else {
            return (entries.map { _ in nil }, ["the bibliography \(files.joined(separator: ", ")), whose strings and entries come to more than \(limits.all) bytes together, each with what it takes in"])
        }
        return (printed, notRead.lines)
    }
}
