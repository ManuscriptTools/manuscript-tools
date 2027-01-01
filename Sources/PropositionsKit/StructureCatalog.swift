import ArgumentParser
import Foundation

/// The list of the links observed in annotated articles: the port of `build-link-catalog.py` (issue 328).
struct StructureCatalog {
    /// A label and the ledger directory it stands before.
    struct Source {
        let label: String
        let directory: String

        /// `<label>=<directory>`
        init(_ argument: String) throws {
            let scalars = argument.unicodeScalars
            guard let sign = scalars.firstIndex(of: "="), scalars.index(after: sign) != scalars.endIndex, LinkCatalog.isLabel(String(scalars[..<sign])) else {
                throw StructureCheck.Failure(message: "--sidecars \(PythonText.repr(.string(argument))) is not <label>=<directory> with a lowercase label")
            }
            label = String(scalars[..<sign])
            directory = PythonText.path(String(scalars[scalars.index(after: sign)...]))
        }
    }

    private(set) var counts: [LinkCatalog.Row: Int] = [:]
    /// Per label, the links that are not in the list because an end has no move or no type.
    private(set) var leftOut: [String: Int] = [:]

    init(_ sources: [Source], _ vocabulary: MoveVocabulary, _ inputs: StructureInputs) throws {
        for source in sources.enumerated().sorted(by: {
            $0.element.label == $1.element.label ? $0.offset < $1.offset : LinkCatalog.precedes($0.element.label, $1.element.label)
        }).map(\.element) {
            let tree = try StructureTree(inputs, jsonl: StructureInputs.under(source.directory, "main.jsonl"))
            try Self.check(tree, vocabulary, source.directory)
            add(tree, label: source.label)
        }
    }

    private static func check(_ tree: StructureTree, _ vocabulary: MoveVocabulary, _ directory: String) throws {
        func fail(_ message: String) -> StructureCheck.Failure { StructureCheck.Failure(message: "\(directory): \(message)") }
        if tree.check.heads.values.contains(.pending) { throw fail("a head is `pending`; build the catalog from finished annotations") }
        for record in tree.check.records {
            if let move = record.data["move"], move != .null, vocabulary.moves.label(move) == nil { throw fail("move \(PythonText.repr(move)) is not in the vocabulary") }
        }
        for paragraph in tree.firsts.indices {
            if let type = tree.entry(paragraph)["type"], type != .null, vocabulary.paragraphTypes.label(type) == nil {
                throw fail("paragraph type \(PythonText.repr(type)) is not in the vocabulary")
            }
        }
    }

    private mutating func add(_ tree: StructureTree, label: String) {
        leftOut[label, default: 0] += 0
        func type(_ paragraph: Int) -> String? { tree.entry(paragraph)["type"]?.string }
        func value(_ kind: LinkCatalog.Kind, _ end: LinkCatalog.End) -> String? {
            guard case let .at(place) = end else { return end.name }
            return kind == .paragraph ? type(place) : tree.record(place)["move"]?.string
        }
        for link in LinkCatalog.links(tree) {
            guard let from = value(link.kind, link.source), let to = value(link.kind, link.target) else {
                leftOut[label, default: 0] += 1
                continue
            }
            var paragraphType = ""
            if link.kind != .paragraph, let anchor = [link.source, link.target].lazy.compactMap({ if case let .at(place) = $0 { place } else { nil } }).first {
                paragraphType = type(tree.paragraph(anchor)) ?? ""
            }
            counts[.init(kind: link.kind, paragraphType: paragraphType, from: from, to: to, relation: link.relation, scope: link.scope, label: label), default: 0] += 1
        }
    }
}

struct StructureCatalogOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "catalog",
        abstract: "Count the links between moves in annotated articles, and write them as one CSV file.",
        discussion: """
            Each directory holds main.jsonl, structure.json and discourse.jsonl; directories with one label add \
            up. The file has one row for each kind, paragraph type, pair of values, relation, scope and label. \
            It holds no text, id or path of an article. A link whose end has no move, or no type, is left out; \
            the number left out is printed for each label. Only the file of --out is written, and with \
            --check nothing is.
            Exit codes: 0 the file is written, or with --check it is current; 1 with --check, the file is \
            missing or differs; 2 an input is missing or invalid, a value is not in the vocabulary, a head is \
            pending, the sidecars fail S1, S2, S3 or the plan of S5 (`propositions validate structure`), the \
            file cannot be written, or an argument is wrong.
            """)

    @Option(help: ArgumentHelp("A label and a ledger directory; may be given more than once.", valueName: "label=directory"))
    var sidecars: [String]

    @Option(help: "The CSV file.")
    var out: String

    @Option(help: "The vocabulary of moves and paragraph types (vocabulary.yaml in the plugin's catalog directory).")
    var vocabulary: String

    @Flag(help: "Write nothing, and say whether the file is what would be written.")
    var check = false

    func result(workingDirectory: URL) -> CommandResult {
        let path = PythonText.path(out), url = PythonFiles.url(path, workingDirectory)
        var lines: [String] = [], text = ""
        let built = StructureRun.result(unfit: 2) {
            let sources = try sidecars.map { try StructureCatalog.Source($0) }
            let inputs = StructureInputs(workingDirectory)
            let catalog = try StructureCatalog(sources, try inputs.vocabulary(vocabulary), inputs)
            text = LinkCatalog.render(catalog.counts)
            lines = ["links left out (an end has no move or type): "
                + catalog.leftOut.keys.sorted(by: LinkCatalog.precedes).map { "\($0) \(catalog.leftOut[$0] ?? 0)" }.joined(separator: ", ")]
            return lines
        }
        guard built.exitCode == 0 else { return built }
        func refused(_ message: String) -> CommandResult { CommandResult(stdout: lines, stderr: ["error: \(path): \(message)"], exitCode: 2) }
        if check {
            var current: String?
            if PythonFiles.kind(url.path) == .file {
                guard let data = FileManager.default.contents(atPath: url.path), let read = FilesRead.text(data) else { return refused("cannot be read as UTF-8 text") }
                current = PythonText.string(PythonFiles.withLineFeeds(read))
            }
            guard let current, current.utf8.elementsEqual(text.utf8) else {
                return CommandResult(stdout: lines + ["stale: \(path) differs from what the sidecars produce"], exitCode: 1)
            }
            return CommandResult(stdout: lines + ["current: \(path)"], exitCode: 0)
        }
        guard (try? Data(text.utf8).write(to: url)) != nil else { return refused("cannot be written") }
        return CommandResult(stdout: lines + ["written: \(path)"], exitCode: 0)
    }
}
