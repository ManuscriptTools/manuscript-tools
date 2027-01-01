import Foundation

/// What a check says, in two forms. On the screen a name of the author's files is cut, because one message can stand
/// for each of many places and a name can be as long as a file. In a report it is whole: a verification record that
/// judges a finding is matched with it by its message, so two findings must not read the same.
struct Message: ExpressibleByStringInterpolation, Equatable {
    fileprivate enum Part {
        case text(String)
        /// A key, an optional argument, or the name of a command, a string or a file.
        case name(String)
        /// The same between quotation marks.
        case quoted(String)
        case line(Int)
    }

    private var parts: [Part]

    init(_ text: String) { parts = [.text(text)] }
    init(stringLiteral text: String) { self.init(text) }
    init(stringInterpolation: StringInterpolation) { parts = stringInterpolation.parts }

    struct StringInterpolation: StringInterpolationProtocol {
        fileprivate var parts: [Part] = []

        init(literalCapacity: Int, interpolationCount: Int) { parts.reserveCapacity(2 * interpolationCount + 1) }
        mutating func appendLiteral(_ text: String) { if !text.isEmpty { parts.append(.text(text)) } }
        mutating func appendInterpolation(_ text: String) { parts.append(.text(text)) }
        mutating func appendInterpolation(_ number: Int) { parts.append(.text(String(number))) }
        mutating func appendInterpolation(_ message: Message) { parts += message.parts }
        mutating func appendInterpolation(name: String) { parts.append(.name(name)) }
        mutating func appendInterpolation(quoted name: String) { parts += [.quoted(name)] }
        /// A name in a reason that many messages have: one of more than 1000 bytes is told by its digest.
        mutating func appendInterpolation(shared name: String) {
            parts.append(.name(name.utf8.count <= 1000 ? name : "\(CiteOrder.short(name)) (SHA-256 \(CheckReport.digest(Data(name.utf8))))"))
        }
        mutating func appendInterpolation(at file: String, _ line: Int) { parts += [.text(file), .line(line)] }
    }

    /// A message made elsewhere, in which a line stands after the name of its file and a colon.
    init(placed text: String) {
        parts = []
        var from = text.startIndex
        for place in text.matches(of: #/:([0-9]+)(?=$|[,; )])/#) {
            guard let line = Int(place.output.1) else { continue }
            parts += [.text(String(text[from..<place.range.lowerBound])), .line(line)]
            from = place.range.upperBound
        }
        parts.append(.text(String(text[from...])))
    }

    static func == (a: Message, b: Message) -> Bool { a.whole.utf8.elementsEqual(b.whole.utf8) }

    static func + (a: Message, b: Message) -> Message { "\(a)\(b)" }

    private func written(lines: Bool, name: (String) -> String) -> String {
        parts.map { part in
            switch part {
            case let .text(text): text
            case let .name(text): name(text)
            case let .quoted(text): JSONValue.quoted(name(text))
            case let .line(line): lines ? ":\(line)" : ""
            }
        }.joined()
    }

    /// As it is printed: each name cut, and control characters visible.
    var screen: String { CiteOrder.visible(written(lines: true, name: CiteOrder.short)) }
    /// The same without the lines of files.
    var screenWithoutLines: String { CiteOrder.visible(written(lines: false, name: CiteOrder.short)) }
    /// As a report has it: each name whole.
    var whole: String { written(lines: true) { $0 } }
    /// The same without the lines of files, so that a judgment of it stands when lines move.
    var wholeWithoutLines: String { written(lines: false) { $0 } }
}

extension [Message] {
    func joined(separator: String) -> Message { dropFirst().reduce(first ?? "") { "\($0)\(separator)\($1)" } }

    var counted: [Message] { map { ("", $0) }.counted.map(\.message) }
}

extension [(severity: String, message: Message)] {
    /// Messages that read the same without the lines are one with their number, so that a judgment of it ends when
    /// there is one more or one less.
    var counted: Self {
        func key(_ item: Element) -> JSONKey { JSONKey("\(item.severity) \(item.message.wholeWithoutLines)") }
        var counts: [JSONKey: Int] = [:]
        for item in self { counts[key(item), default: 0] += 1 }
        return compactMap { item in
            guard let count = counts.removeValue(forKey: key(item)) else { return nil }
            return count == 1 ? item : (item.severity, "\(item.message) (\(count) places)")
        }
    }
}
