import ArgumentParser
import Foundation

/// Every link of one sentence: the port of `structure-links.py sentence` (issue 328).
struct SentenceLinks {
    /// A sentence as the answer describes it; the beginning or the end of a paragraph has a name only.
    struct Described {
        let end: LinkCatalog.End
        let move: JSONValue?
        let moveLabel: String?
        /// Nil when the text was not asked for.
        let text: String?

        var members: [JSONMember] {
            let position: JSONValue = if case let .at(place) = end { .whole(place) } else { .string(end.name) }
            return [JSONMember(key: "position", value: position), JSONMember(key: "move", value: move ?? .null), JSONMember(key: "move_zh", value: .text(moveLabel))]
                + (text.map { [JSONMember(key: "text", value: .string($0))] } ?? [])
        }
    }

    struct Found {
        let link: LinkCatalog.Link
        /// Whether the sentence is the end that the link points from.
        let isOut: Bool
        let other: Described
    }

    let sentence: Described
    let id: String
    let paragraph: String
    let type: JSONValue?
    let typeLabel: String?
    let section: String?
    let links: [Found]

    /// `at` is a position or the id of a proposition that is not retired.
    init(_ tree: StructureTree, at: String, withText: Bool, vocabulary load: () throws -> MoveVocabulary) throws {
        guard let position = tree.check.ledger.positions[JSONKey(at)] ?? PythonText.whole(at).flatMap({ (1...tree.total).contains($0) ? $0 : nil }) else {
            throw StructureCheck.Failure(message: "--at \(at) is neither a position nor a non-retired proposition id")
        }
        let vocabulary = tree.isLabelled ? try load() : nil
        let texts = withText ? tree.field("text") : nil
        func described(_ end: LinkCatalog.End) -> Described {
            guard case let .at(place) = end else { return Described(end: end, move: nil, moveLabel: nil, text: withText ? "" : nil) }
            let move = tree.record(place)["move"]
            return Described(end: end, move: move, moveLabel: vocabulary?.moves.label(move), text: texts.map { $0[JSONKey(tree.id(place))]?.pythonText ?? "" })
        }
        let found = LinkCatalog.links(tree).compactMap { link -> Found? in
            guard link.kind != .paragraph, [link.source, link.target].contains(.at(position)) else { return nil }
            let isOut = link.source == .at(position)
            return Found(link: link, isOut: isOut, other: described(isOut ? link.target : link.source))
        }
        // By kind, those that point away first, and then by the place of the other end as it is printed: 10 before 2.
        links = found.enumerated().sorted { a, b in
            let (x, y) = (a.element, b.element)
            if x.link.kind != y.link.kind { return x.link.kind.rank < y.link.kind.rank }
            if x.isOut != y.isOut { return x.isOut }
            if x.other.end != y.other.end { return LinkCatalog.precedes(x.other.end.name, y.other.end.name) }
            return a.offset < b.offset
        }.map(\.element)
        let home = tree.paragraph(position)
        sentence = described(.at(position))
        id = tree.id(position)
        paragraph = tree.check.paragraphs[home].id
        type = tree.entry(home)["type"]
        typeLabel = vocabulary?.paragraphTypes.label(type)
        section = tree.check.paragraphs[home].section.map { tree.check.plan[$0].id }
    }

    // MARK: - What is printed

    func json() -> [String] {
        func member(_ key: String, _ value: JSONValue) -> JSONMember { JSONMember(key: key, value: value) }
        return StructureRun.json(.object(sentence.members + [
            member("prop_id", .string(id)), member("paragraph", .string(paragraph)), member("paragraph_type", type ?? .null),
            member("paragraph_type_zh", .text(typeLabel)), member("section", .text(section)),
            member("links", .array(links.map { found in
                .object([member("kind", .string(found.link.kind.rawValue)), member("direction", .string(found.isOut ? "out" : "in"))] + found.other.members
                    + [member("relation", .string(found.link.relation)), member("scope", .string(found.link.scope.rawValue))])
            })),
        ]))
    }

    private static func words(_ kind: LinkCatalog.Kind, isOut: Bool) -> String {
        switch kind {
        case .next: isOut ? "下一句" : "上一句"
        case .head: isOut ? "本句掛在" : "掛在本句"
        case .also: isOut ? "本句另有關係" : "另有關係指向本句"
        case .cites: isOut ? "本句引用" : "引用本句"
        case .discharge: isOut ? "本句兌現" : "兌現本句開的承諾"
        case .paragraph: ""
        }
    }

    private static func relation(_ found: Found) -> String {
        let relation = found.link.relation
        let words = LinkCatalog.relationGlosses[relation].map { "\($0)（\(relation)）" } ?? relation
        switch found.link.kind {
        case .cites: return ""
        case .discharge: return "承諾種類 \(relation)"
        case .next where found.other.end == .end: return ""
        case .next:
            let who = found.isOut ? "它" : "本句"
            return relation == "ROOT" ? "\(who)是段根" : "\(who)以\(words)相接"
        default: return words
        }
    }

    private static func label(_ zh: String?, _ raw: JSONValue?) -> String {
        zh.map { "\($0)（\(raw?.pythonText ?? "")）" } ?? raw.flatMap { $0.isTrue ? $0.pythonText : nil } ?? "未標"
    }

    func text() -> [String] {
        func line(_ text: String?) -> String? { text.flatMap { $0.unicodeScalars.isEmpty ? nil : PythonText.oneLine($0) } }
        var out = ["#\(sentence.end.name)  \(Self.label(sentence.moveLabel, sentence.move))  \(paragraph) \(Self.label(typeLabel, type))  \(section ?? "None")"]
        if let text = line(sentence.text) { out.append("    " + text) }
        for (isOut, title) in [(true, "連出（下一句，以及本句依賴的）："), (false, "連入（上一句，以及依賴本句的）：")] {
            let rows = links.filter { $0.isOut == isOut }
            out.append(rows.isEmpty ? title + " 無" : title)
            for found in rows {
                let kind = found.link.kind.rawValue, end: [String]
                switch found.other.end {
                case let .at(position): end = ["#\(position)", Self.label(found.other.moveLabel, found.other.move)]
                case .start: end = ["段落開頭"]
                case .end: end = ["段落結束"]
                }
                let fields = ["  " + kind + String(repeating: " ", count: 9 - kind.count) + " " + Self.words(found.link.kind, isOut: isOut)] + end
                    + [Self.relation(found), found.link.scope.gloss]
                out.append((fields.filter { !$0.isEmpty } + (line(found.other.text).map { [$0] } ?? [])).joined(separator: "  "))
            }
        }
        return out
    }
}

/// The observed links of one value, and the values never observed at the other end: the port of
/// `structure-links.py catalog`.
struct CatalogQuery {
    struct Seen {
        let kind: LinkCatalog.Kind
        let other: String
        let relation: String
        let scope: LinkCatalog.Scope
        var counts: [String: Int] = [:]
        var total = 0
    }

    struct Question {
        /// Whether the value is the end that the links point from.
        let isFrom: Bool
        let value: String
        let kind: LinkCatalog.Kind?
        let type: String?
        let label: String?
        let unseen: Bool

        var end: String { isFrom ? "from" : "to" }
        var other: String { isFrom ? "to" : "from" }

        /// The values that the vocabulary allows at an end.
        func allowed(from isFrom: Bool, _ vocabulary: MoveVocabulary) -> [String] {
            switch kind {
            case .paragraph: vocabulary.paragraphTypes.ids
            case .next: vocabulary.moves.ids + [isFrom ? "START" : "END"]
            case nil: vocabulary.moves.ids + vocabulary.paragraphTypes.ids + ["START", "END"]
            default: vocabulary.moves.ids
            }
        }

        func check(_ vocabulary: MoveVocabulary) throws {
            func fail(_ message: String) -> StructureCheck.Failure { StructureCheck.Failure(message: message) }
            func quoted(_ text: String) -> String { PythonText.repr(.string(text)) }
            guard allowed(from: isFrom, vocabulary).contains(where: { JSONKey($0) == JSONKey(value) }) else {
                throw fail("--\(end) \(quoted(value)) is not a value the vocabulary allows for kind \(kind?.rawValue ?? "any")")
            }
            if let type, !vocabulary.paragraphTypes.contains(JSONKey(type)) { throw fail("--type \(quoted(type)) is not a paragraph type in the vocabulary") }
            if let label, !LinkCatalog.isLabel(label) { throw fail("--label \(quoted(label)) is not lowercase letters, digits and hyphens") }
            if unseen, kind == nil { throw fail("--unseen needs --kind: the values allowed at the other end depend on the kind") }
        }
    }

    let question: Question
    let seen: [Seen]
    /// Nil when it was not asked for.
    let unseen: [String]?

    /// `rows` is asked for the list once the question has been checked.
    init(_ question: Question, _ vocabulary: MoveVocabulary, rows: () throws -> [(row: LinkCatalog.Row, count: Int)]) throws {
        try question.check(vocabulary)
        self.question = question
        var places: [[JSONKey]: Int] = [:], seen: [Seen] = []
        for (row, count) in try rows() {
            let (value, other) = question.isFrom ? (row.from, row.to) : (row.to, row.from)
            guard value == question.value, question.kind.map({ $0 == row.kind }) ?? true, question.type.map({ $0 == row.paragraphType }) ?? true,
                  question.label.map({ $0 == row.label }) ?? true else { continue }
            let key = [row.kind.rawValue, other, row.relation, row.scope.rawValue].map { JSONKey($0) }
            let place = places[key] ?? seen.count
            if place == seen.count {
                places[key] = place
                seen.append(Seen(kind: row.kind, other: other, relation: row.relation, scope: row.scope))
            }
            let (total, isTooLarge) = seen[place].total.addingReportingOverflow(count)
            if isTooLarge { throw StructureCheck.Failure(message: "the counts add up to more than \(Int.max)") }
            seen[place].total = total
            seen[place].counts[row.label, default: 0] += count
        }
        self.seen = seen.sorted { a, b in
            if a.total != b.total { return a.total > b.total }
            if a.kind != b.kind { return a.kind.rank < b.kind.rank }
            for (x, y) in [(a.other, b.other), (a.relation, b.relation), (a.scope.rawValue, b.scope.rawValue)] where JSONKey(x) != JSONKey(y) {
                return LinkCatalog.precedes(x, y)
            }
            return false
        }
        let met = Set(seen.map { JSONKey($0.other) })
        unseen = question.unseen ? question.allowed(from: !question.isFrom, vocabulary).filter { !met.contains(JSONKey($0)) }.sorted(by: LinkCatalog.precedes) : nil
    }

    // MARK: - What is printed

    func json() -> [String] {
        func member(_ key: String, _ value: JSONValue) -> JSONMember { JSONMember(key: key, value: value) }
        let query: JSONValue = .object([member(question.end, .string(question.value)), member("kind", .text(question.kind?.rawValue)),
                                        member("type", .text(question.type)), member("label", .text(question.label))])
        let rows: [JSONValue] = seen.map { item in
            .object([member("kind", .string(item.kind.rawValue)), member(question.other, .string(item.other)), member("relation", .string(item.relation)),
                     member("scope", .string(item.scope.rawValue)),
                     member("counts", .object(item.counts.keys.sorted(by: LinkCatalog.precedes).map { member($0, .whole(item.counts[$0])) })),
                     member("total", .whole(item.total))])
        }
        return StructureRun.json(.object([member("query", query), member("seen", .array(rows))]
            + (unseen.map { [member("unseen", .array($0.map(JSONValue.string)))] } ?? [])))
    }

    func text() -> [String] {
        let labels = Set(seen.flatMap(\.counts.keys)).sorted(by: LinkCatalog.precedes)
        let all = "全部"
        var out = ["\(question.kind?.rawValue ?? "all kinds") \(question.end) \(question.value)（類型：\(question.type ?? all)；標籤：\(question.label ?? all)）："
            + "\(seen.reduce(0) { $0 &+ $1.total }) 次觀察"]
        out.append("  " + (["total"] + labels + ["kind", question.other, "relation", "scope"]).joined(separator: "  "))
        for item in seen {
            out.append("  " + (["\(item.total)"] + labels.map { "\(item.counts[$0] ?? 0)" }
                + [item.kind.rawValue, item.other, item.relation.isEmpty ? "-" : item.relation, item.scope.rawValue]).joined(separator: "  "))
        }
        if let unseen { out.append("沒看過（\(unseen.count)）：" + (unseen.isEmpty ? "無" : unseen.joined(separator: ", "))) }
        return out
    }
}

extension LinkCatalog.Kind: ExpressibleByArgument {}

struct StructureLinksOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "links",
        abstract: "List every link of one sentence, or the observed paths of one value.",
        subcommands: [SentenceLinksOptions.self, CatalogQueryOptions.self])

    /// Reached when neither command is named, which is an error for the script too.
    func result(workingDirectory: URL) -> CommandResult {
        CommandResult(stderr: ["error: name one of the two commands: links sentence or links catalog"], exitCode: 2)
    }
}

struct SentenceLinksOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "sentence",
        abstract: "List every link of one sentence of an article.",
        discussion: """
            The kinds and the directions are those of the link catalog: `out` when the link points from the \
            sentence, `in` when it points to it. When a record has a move or a paragraph has a type, \
            --vocabulary has to be given. Nothing is written.
            Exit codes: 0 the links are printed; 2 an input is missing or invalid, the sidecars fail S1, S2, S3 \
            or the plan of S5 (`propositions validate structure`), there is no such sentence, or an argument \
            is wrong.
            """)

    @OptionGroup var files: StructureFileOptions

    @Option(help: "A position, or the id of a proposition.")
    var at: String

    @Flag(help: "Leave out the text of the sentences.")
    var noText = false

    @Option(help: "The vocabulary of moves and paragraph types (vocabulary.yaml in the plugin's catalog directory).")
    var vocabulary: String?

    @Option(help: "What is printed: text or json.")
    var format = StructureFormat.text

    func result(workingDirectory: URL) -> CommandResult {
        StructureRun.result(unfit: 2) {
            let inputs = StructureInputs(workingDirectory)
            let found = try SentenceLinks(StructureTree(inputs, files), at: at, withText: !noText) { try inputs.vocabulary(vocabulary) }
            return format == .json ? found.json() : found.text()
        }
    }
}

struct CatalogQueryOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "catalog",
        abstract: "List the observed and the unseen paths of one value in the link catalog.",
        discussion: """
            One of --from and --to is given: a move, a paragraph type, START or END. The links that match are \
            listed with their counts, the most frequent first. What is unseen was never observed in the \
            annotated manuscripts; it is not forbidden. The catalog and the vocabulary are files of the plugin, \
            so both have to be named. Nothing is written.
            Exit codes: 0 the links are printed; 2 an input is missing or invalid, a value is not in the \
            vocabulary, or an argument is wrong.
            """)

    @Option(help: "The value that the links point from.")
    var from: String?

    @Option(help: "The value that the links point to.")
    var to: String?

    @Option(help: "Only links of this kind: next, head, also, cites, discharge or paragraph.")
    var kind: LinkCatalog.Kind?

    @Option(help: "Only links in paragraphs of this type.")
    var type: String?

    @Option(help: "Only links from manuscripts with this label.")
    var label: String?

    @Flag(help: "Also list the values never observed at the other end (needs --kind).")
    var unseen = false

    @Option(help: "The link catalog (links.csv in the plugin's catalog directory).")
    var catalog: String

    @Option(help: "The vocabulary of moves and paragraph types (vocabulary.yaml in the plugin's catalog directory).")
    var vocabulary: String

    @Option(help: "What is printed: text or json.")
    var format = StructureFormat.text

    func validate() throws {
        guard (from == nil) != (to == nil) else { throw ValidationError("give exactly one of --from and --to") }
    }

    func result(workingDirectory: URL) -> CommandResult {
        StructureRun.result(unfit: 2) {
            let inputs = StructureInputs(workingDirectory)
            let question = CatalogQuery.Question(isFrom: from != nil, value: from ?? to ?? "", kind: kind, type: type, label: label, unseen: unseen)
            let query = try CatalogQuery(question, try inputs.vocabulary(vocabulary)) {
                let path = PythonText.path(catalog)
                return try LinkCatalog.read(try inputs.text(path, missing: "catalog not found"), name: StructureInputs.name(path))
            }
            return format == .json ? query.json() : query.text()
        }
    }
}
