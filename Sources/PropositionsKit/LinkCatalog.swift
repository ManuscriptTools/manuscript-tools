import Foundation

/// The links between the sentences of an article, and the list `links.csv` that counts them across manuscripts:
/// the port of `_lib/link_catalog.py` (issue 328). `structure links` and `structure catalog` both take the links
/// from here, so that the links of a sentence and the rows of the list have the same kinds and directions.
enum LinkCatalog {
    enum Kind: String, CaseIterable {
        case next, head, also, cites, discharge, paragraph
        /// Its place in the order in which kinds are listed.
        var rank: Int { Kind.allCases.firstIndex(of: self)! }
    }

    /// The smallest unit that holds both ends.
    enum Scope: String, CaseIterable {
        case paragraph, section, article
        var gloss: String { switch self { case .paragraph: "同一段"; case .section: "同一節"; case .article: "他節" } }
    }

    /// An end of a link: a position, the beginning or the end of a paragraph; of a link of the kind
    /// `paragraph`, the place of a paragraph in the list.
    enum End: Equatable {
        case at(Int), start, end

        /// As the list writes it, and as a position is printed.
        var name: String { switch self { case let .at(place): "\(place)"; case .start: "START"; case .end: "END" } }
    }

    /// `next` points forward in reading order; each other kind points from what depends to what it depends on.
    struct Link {
        let kind: Kind
        let source: End
        let target: End
        let relation: String
        let scope: Scope
    }

    static let columns = ["kind", "paragraph_type", "from", "to", "relation", "scope", "label", "count"]

    static let relationGlosses = [
        "continue": "接續", "restatement": "換句話說", "specification": "具體說明", "instance": "舉例說明", "addition": "補充",
        "contrast": "對照", "reason": "說明理由", "consequence": "推出結果", "sequence": "接著下一步", "basis": "用到",
    ]

    /// Whether the bytes of a file begin with the header of a list, whatever ends the line.
    static func isList(_ data: Data) -> Bool {
        let header = Data(columns.joined(separator: ",").utf8)
        return data.starts(with: header) && [nil, UInt8(ascii: "\n"), UInt8(ascii: "\r")].contains(data.dropFirst(header.count).first)
    }

    /// `[a-z0-9][a-z0-9-]*`
    static func isLabel(_ text: String) -> Bool {
        text.utf8.first != UInt8(ascii: "-") && !text.utf8.isEmpty
            && text.utf8.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == UInt8(ascii: "-") }
    }

    /// Whether `a` comes before `b` by code points.
    static func precedes(_ a: String, _ b: String) -> Bool { a.unicodeScalars.lexicographicallyPrecedes(b.unicodeScalars) }

    // MARK: - The links of an article

    static func links(_ tree: StructureTree) -> [Link] { reading(tree) + dependencies(tree) + discharges(tree) + paragraphs(tree) }

    private static func scope(_ tree: StructureTree, _ a: Int, _ b: Int) -> Scope {
        tree.paragraph(a) == tree.paragraph(b) ? .paragraph : tree.section(a) == tree.section(b) ? .section : .article
    }

    private static func reading(_ tree: StructureTree) -> [Link] {
        tree.firsts.indices.flatMap { paragraph in
            var previous = End.start
            var links: [Link] = []
            for position in tree.positions(paragraph) {
                links.append(Link(kind: .next, source: previous, target: .at(position), relation: tree.relation(position), scope: .paragraph))
                previous = .at(position)
            }
            return links + [Link(kind: .next, source: previous, target: .end, relation: "", scope: .paragraph)]
        }
    }

    private static func dependencies(_ tree: StructureTree) -> [Link] {
        let all = 1...tree.total, positions = tree.check.ledger.positions
        let heads = all.compactMap { position in
            tree.head(position).map { Link(kind: .head, source: .at(position), target: .at($0), relation: tree.relation(position), scope: .paragraph) }
        }
        return heads + all.flatMap { position -> [Link] in
            let also = (tree.record(position)["also"]?.array ?? []).compactMap { entry -> Link? in
                guard let target = entry["to"]?.string.flatMap({ positions[JSONKey($0)] }) else { return nil }
                return Link(kind: .also, source: .at(position), target: .at(target), relation: entry["relation"]?.string ?? "", scope: scope(tree, position, target))
            }
            let cited = (tree.check.ledger.cites[JSONKey(tree.id(position))]?.ids ?? []).sorted { $0.scalars.lexicographicallyPrecedes($1.scalars) }
            return also + cited.compactMap { id in
                positions[id].map { Link(kind: .cites, source: .at(position), target: .at($0), relation: "", scope: scope(tree, position, $0)) }
            }
        }
    }

    private static func discharges(_ tree: StructureTree) -> [Link] {
        tree.check.commitments.flatMap { commitment in
            commitment.dischargedBy.compactMap { record in
                guard let opened = commitment.opened.position, let kept = record.position else { return nil }
                return Link(kind: .discharge, source: .at(kept), target: .at(opened), relation: commitment.kind, scope: scope(tree, kept, opened))
            }
        }
    }

    private static func paragraphs(_ tree: StructureTree) -> [Link] {
        tree.check.paragraphs.enumerated().compactMap { index, paragraph in
            paragraph.head.map { Link(kind: .paragraph, source: .at(index), target: .at($0), relation: paragraph.relation ?? "", scope: .section) }
        }
    }

    // MARK: - The list

    /// A row: its links, all of one kind between two values.
    struct Row: Hashable {
        let kind: Kind
        let paragraphType: String
        let from: String
        let to: String
        let relation: String
        let scope: Scope
        let label: String

        fileprivate var fields: [String] { [kind.rawValue, paragraphType, from, to, relation, scope.rawValue, label] }
    }

    /// The text of the list: the header, and a line for each row, in order. The values are ids of the vocabulary,
    /// names of this format and labels, so that none needs quotes.
    static func render(_ counts: [Row: Int]) -> String {
        let rows = counts.sorted { a, b in
            if a.key.kind != b.key.kind { return a.key.kind.rank < b.key.kind.rank }
            guard let (x, y) = zip(a.key.fields, b.key.fields).first(where: { $0 != $1 }) else { return false }
            return precedes(x, y)
        }
        return ([columns] + rows.map { $0.key.fields + ["\($0.value)"] }).map { $0.joined(separator: ",") + "\n" }.joined()
    }

    /// The rows of a list with their counts; the first line that is not as it has to be is refused.
    static func read(_ text: String, name: String) throws -> [(row: Row, count: Int)] {
        func fail(_ message: String) -> StructureCheck.Failure { StructureCheck.Failure(message: "\(name)\(message)") }
        let records = PythonCSV.rows(text)
        guard records.first == columns else { throw fail(": the header is not \(columns.joined(separator: ","))") }
        return try records.dropFirst().enumerated().map { index, fields in
            func bad(_ message: String) -> StructureCheck.Failure { fail(" line \(index + 2): \(message)") }
            func quoted(_ text: String) -> String { PythonText.repr(.string(text)) }
            guard fields.count == columns.count else { throw bad("\(fields.count) fields, expected \(columns.count)") }
            guard let kind = Kind(rawValue: fields[0]) else {
                throw bad("kind \(quoted(fields[0])) is not one of \(Kind.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            guard let scope = Scope(rawValue: fields[5]) else {
                throw bad("scope \(quoted(fields[5])) is not one of \(Scope.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            guard isLabel(fields[6]) else { throw bad("label \(quoted(fields[6])) is not lowercase letters, digits and hyphens") }
            if fields[7].count > 1, PythonText.whole(fields[7]) == nil, fields[7].unicodeScalars.allSatisfy({ $0.properties.numericType == .decimal }) {
                throw bad("count \(quoted(fields[7])) is larger than \(Int.max)")
            }
            guard let count = PythonText.whole(fields[7]), count > 0 else { throw bad("count \(quoted(fields[7])) is not a positive integer") }
            return (Row(kind: kind, paragraphType: fields[1], from: fields[2], to: fields[3], relation: fields[4], scope: scope, label: fields[6]), count)
        }
    }
}

/// Comma-separated values as Python's `csv.reader` reads them.
enum PythonCSV {
    /// The fields of each row; an empty line is a row without fields. A field in quotes may hold commas and line
    /// ends, and a quote written twice; a quote inside a field that does not begin with one is a letter like any other.
    static func rows(_ text: String) -> [[String]] {
        enum State { case rowStart, fieldStart, plain, quoted, afterQuote }
        var rows: [[String]] = [], row: [String] = [], field = String.UnicodeScalarView(), state = State.rowStart
        func save() { row.append(String(field)); field = String.UnicodeScalarView() }
        func endRow() { rows.append(row); row = []; state = .rowStart }
        var afterReturn = false
        for scalar in text.unicodeScalars {
            let isLineEnd = scalar == "\n" || scalar == "\r"
            if scalar == "\n", afterReturn {
                // The second half of a line end that has been seen; inside quotes it is part of the field.
                afterReturn = false
                if state == .quoted { field.append(scalar) }
                continue
            }
            afterReturn = scalar == "\r"
            switch state {
            case .quoted:
                if scalar == "\"" { state = .afterQuote } else { field.append(scalar) }
            case .afterQuote where scalar == "\"":
                field.append(scalar)
                state = .quoted
            case .rowStart where isLineEnd:
                endRow()
            case _ where isLineEnd:
                save()
                endRow()
            case _ where scalar == ",":
                save()
                state = .fieldStart
            case .rowStart where scalar == "\"", .fieldStart where scalar == "\"":
                state = .quoted
            default:
                field.append(scalar)
                state = .plain
            }
        }
        if state != .rowStart { save(); endRow() }
        return rows
    }
}

extension PythonText {
    /// `int(text)` for a text that `str.isdigit()` takes, in the digits of any script; nil for a digit that is no
    /// decimal one, as `²`, and for a number too large for 64 bits.
    static func whole(_ text: String) -> Int? {
        guard !text.unicodeScalars.isEmpty else { return nil }
        return text.unicodeScalars.reduce(0) { (value: Int?, scalar) -> Int? in
            guard let value, scalar.properties.numericType == .decimal, let digit = scalar.properties.numericValue else { return nil }
            let (times, tooLarge) = value.multipliedReportingOverflow(by: 10)
            let (sum, alsoTooLarge) = times.addingReportingOverflow(Int(digit))
            return tooLarge || alsoTooLarge ? nil : sum
        }
    }
}
