import ArgumentParser
import Foundation

/// How the sentences of a paragraph relate, read out of the sidecars: the port of `structure-explain.py` (issue 328).
struct StructureExplain {
    enum Choice { case paragraph(String), section(String), all }

    struct Also {
        let to: Int?
        let relation: String?
    }

    struct Sentence {
        let position: Int
        let id: String
        /// The edges up to the root; a pending head counts as one.
        let depth: Int
        let move: JSONValue?
        let moveLabel: String?
        let head: StructureCheck.Head
        let relation: String?
        let also: [Also]
        /// Nil when the text was not asked for.
        let text: String?
    }

    struct Paragraph {
        let id: String
        let section: JSONValue
        let type: JSONValue?
        let typeLabel: String?
        let head: String?
        let relation: String?
        let sentences: [Sentence]
    }

    let paragraphs: [Paragraph]

    /// `vocabulary` is asked for when a record has a move or a paragraph has a type.
    init(_ tree: StructureTree, _ choice: Choice, withText: Bool, vocabulary load: () throws -> MoveVocabulary) throws {
        let all = tree.check.paragraphs, plan = tree.check.plan
        func same(_ a: String, _ b: String) -> Bool { JSONKey(a) == JSONKey(b) }
        let chosen: [Int]
        switch choice {
        case .all: chosen = Array(all.indices)
        case let .paragraph(id):
            chosen = all.indices.filter { same(all[$0].id, id) }
            if chosen.isEmpty { throw StructureCheck.Failure(message: "no paragraph `\(id)`") }
        case let .section(id):
            guard let place = plan.firstIndex(where: { same($0.id, id) }) else { throw StructureCheck.Failure(message: "no section `\(id)`") }
            chosen = all.indices.filter { all[$0].section == place }
        }
        let vocabulary = tree.isLabelled ? try load() : nil
        let texts = withText ? tree.field("text") : nil
        paragraphs = chosen.map { index in
            let type = tree.entry(index)["type"]
            return Paragraph(
                id: all[index].id, section: Self.section(tree, index),
                type: type, typeLabel: vocabulary?.paragraphTypes.label(type), head: all[index].head.map { all[$0].id }, relation: all[index].relation,
                sentences: tree.positions(index).map { Self.sentence(tree, $0, vocabulary, texts) })
        }
    }

    private static func sentence(_ tree: StructureTree, _ position: Int, _ vocabulary: MoveVocabulary?, _ texts: [JSONKey: JSONValue]?) -> Sentence {
        let record = tree.record(position), head = tree.check.heads[position] ?? .root
        var depth = 0, current = position
        while let next = tree.head(current) { (depth, current) = (depth + 1, next) }
        if tree.check.heads[current] == .pending { depth += 1 }
        let also = (record["also"]?.array ?? []).map { entry in
            Also(to: entry["to"]?.string.flatMap { tree.check.ledger.positions[JSONKey($0)] }, relation: entry["relation"]?.string)
        }
        return Sentence(position: position, id: tree.id(position), depth: depth, move: record["move"], moveLabel: vocabulary?.moves.label(record["move"]),
                        head: head, relation: head == .root ? nil : record["relation"]?.string, also: also,
                        text: texts.map { $0[JSONKey(tree.id(position))]?.pythonText ?? "" })
    }

    // MARK: - What is printed

    private static func gloss(_ relation: String?) -> String? { relation.flatMap { LinkCatalog.relationGlosses[$0] } }

    func json() -> [String] {
        StructureRun.json(PythonFiles.object(["paragraphs": .array(paragraphs.map { paragraph in
            PythonFiles.object([
                "id": .string(paragraph.id), "section": paragraph.section["id"] ?? .null,
                "section_heading": paragraph.section["heading"] ?? .null, "section_role": paragraph.section["role"] ?? .null,
                "type": paragraph.type ?? .null, "type_zh": .text(paragraph.typeLabel), "head": .text(paragraph.head),
                "relation": .text(paragraph.relation), "relation_gloss": .text(Self.gloss(paragraph.relation)),
                "propositions": .array(paragraph.sentences.map(Self.json)),
            ])
        })]))
    }

    private static func json(_ sentence: Sentence) -> JSONValue {
        let head: JSONValue = switch sentence.head { case .root: .null; case .pending: .string("pending"); case let .at(position): .whole(position) }
        let also = sentence.also.map { PythonFiles.object(["to": .whole($0.to), "relation": .text($0.relation), "relation_gloss": .text(gloss($0.relation))]) }
        let item = PythonFiles.object([
            "position": .whole(sentence.position), "prop_id": .string(sentence.id), "depth": .whole(sentence.depth),
            "move": sentence.move ?? .null, "move_zh": .text(sentence.moveLabel), "head": head, "relation": .text(sentence.relation),
            "relation_gloss": .text(gloss(sentence.relation)), "also": .array(also),
        ])
        return .object((item.members ?? []) + (sentence.text.map { [JSONMember(key: "text", value: .string($0))] } ?? []))
    }

    func text() -> [String] {
        var out: [String] = [], current: JSONKey?
        func label(_ zh: String?, _ raw: JSONValue?) -> String {
            zh ?? raw.flatMap { $0.isTrue ? "\($0.pythonText)（不在詞彙裡）" : nil } ?? "未標"
        }
        func hangs(_ relation: String?, _ on: String) -> String { "\(Self.gloss(relation) ?? "接在") \(on)（\(relation ?? "None")）" }
        for paragraph in paragraphs {
            let section = StructureCheck.text(paragraph.section["id"])
            if current != JSONKey(section) {
                current = JSONKey(section)
                out.append("== \(section)  \(StructureCheck.text(paragraph.section["heading"]))（\(StructureCheck.text(paragraph.section["role"]))）")
            }
            out.append("\(paragraph.id)  \(label(paragraph.typeLabel, paragraph.type))" + (paragraph.head.map { "  " + hangs(paragraph.relation, $0) } ?? ""))
            for sentence in paragraph.sentences {
                let pad = String(repeating: "  ", count: sentence.depth)
                let place = switch sentence.head { case .root: "段根"; case .pending: "等待後面的句子當頭"; case let .at(head): hangs(sentence.relation, "#\(head)") }
                let text = sentence.text.flatMap { $0.unicodeScalars.isEmpty ? nil : PythonText.oneLine($0) }
                out.append(pad + (["#\(sentence.position)", label(sentence.moveLabel, sentence.move), place] + (text.map { [$0] } ?? [])).joined(separator: "  "))
                out += sentence.also.map { "\(pad)  另：\(hangs($0.relation, "#\($0.to.map(String.init) ?? "None")"))" }
            }
            out.append("")
        }
        return out
    }
}

extension PythonText {
    /// `" ".join(text.split())`
    static func oneLine(_ text: String) -> String {
        text.unicodeScalars.split(whereSeparator: isSpace).map { string($0) }.joined(separator: " ")
    }
}

extension StructureExplain {
    /// The id, the section and its heading of each paragraph that has a sentence with these characters in it.
    static func containing(_ phrase: String, _ tree: StructureTree) -> [String] {
        let texts = tree.field("text")
        return tree.check.paragraphs.indices.compactMap { index in
            guard tree.positions(index).contains(where: { PythonText.contains(texts[JSONKey(tree.id($0))]?.pythonText ?? "", phrase) }) else { return nil }
            let section = section(tree, index)
            return "\(tree.check.paragraphs[index].id) \(StructureCheck.text(section["id"])) \(StructureCheck.text(section["heading"]))"
        }
    }

    private static func section(_ tree: StructureTree, _ paragraph: Int) -> JSONValue {
        tree.check.paragraphs[paragraph].section.flatMap { tree.check.structure["sections"]?.array?[tree.check.plan[$0].entry] } ?? .null
    }
}

struct StructureExplainOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "explain",
        abstract: "Read out how the sentences of a paragraph relate.",
        discussion: """
            For each sentence: what it does (its move), which sentence it hangs on and by what relation, indented \
            by its depth in the tree of the paragraph. One of --paragraph, --section, --all and --containing is \
            given. --containing finds a paragraph by a phrase of it, as the ledger has the text: for each \
            paragraph with a sentence that holds the phrase it prints one line with the id, the section and \
            the heading of the section, and nothing when there is none. When a \
            record has a move or a paragraph has a type, --vocabulary has to be given, because the vocabulary is \
            a file of the plugin and not of this command; --containing needs none. Nothing is written.
            Exit codes: 0 the paragraphs are printed, or none has the phrase; 2 an input is missing or invalid, the sidecars fail S1, \
            S2, S3 or the plan of S5 (`propositions validate structure`), there is no such paragraph or \
            section, or an argument is wrong.
            """)

    @OptionGroup var files: StructureFileOptions

    @Option(help: "The id of one paragraph.")
    var paragraph: String?

    @Option(help: "The id of one section: its paragraphs.")
    var section: String?

    @Flag(help: "Every paragraph.")
    var all = false

    @Option(help: ArgumentHelp("Name the paragraphs with a sentence that holds this phrase, one on a line.", valueName: "phrase"))
    var containing: String?

    @Option(help: "The vocabulary of moves and paragraph types (vocabulary.yaml in the plugin's catalog directory).")
    var vocabulary: String?

    @Flag(help: "Leave out the text of the sentences.")
    var noText = false

    @Option(help: "What is printed: text or json.")
    var format = StructureFormat.text

    func validate() throws {
        guard [paragraph != nil, section != nil, all, containing != nil].filter({ $0 }).count == 1 else {
            throw ValidationError("give exactly one of --paragraph, --section, --all and --containing")
        }
        if containing == "" { throw ValidationError("--containing names no phrase") }
        if containing != nil, noText || format == .json { throw ValidationError("--containing prints lines of its own; give it without --no-text and --format json") }
    }

    func result(workingDirectory: URL) -> CommandResult {
        StructureRun.result(unfit: 2) {
            let inputs = StructureInputs(workingDirectory)
            if let containing { return StructureExplain.containing(containing, try StructureTree(inputs, files)) }
            let choice: StructureExplain.Choice = paragraph.map { .paragraph($0) } ?? section.map { .section($0) } ?? .all
            let explained = try StructureExplain(StructureTree(inputs, files), choice, withText: !noText) { try inputs.vocabulary(vocabulary) }
            return format == .json ? explained.json() : explained.text()
        }
    }
}
