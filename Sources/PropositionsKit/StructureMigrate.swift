import ArgumentParser
import Foundation

/// The sidecars of version 1.0 as version 2.0: the port of `migrate-structure-v2.py` (issue 328). Version 1.0 has
/// one relation for each proposition, to the one before it; version 2.0 has a tree. What is made is a starting
/// point, and the review lists the places that a person has to look at.
struct StructureMigration {
    static let outputs = ["structure.json", "discourse.jsonl", "migration-review.json"]

    private typealias Failure = StructureCheck.Failure

    private struct Heading {
        let line: Int
        let level: Int
        let command: String
    }

    /// An entry of `sections`; each value may be anything that Python takes as a key.
    private struct Section {
        let entry: JSONValue
        let id: PythonKey
        let first: PythonKey
    }

    private(set) var structure: JSONValue = .null
    private(set) var records: [JSONValue] = []
    private(set) var review: [(kind: String, item: JSONValue)] = []

    init(jsonl: String, tex: String, out: String, workingDirectory: URL) throws {
        let inputs = StructureInputs(workingDirectory)
        let source = PythonText.parent(PythonText.path(jsonl))
        func url(_ path: String) -> URL { PythonFiles.url(path, workingDirectory) }
        func beside(_ name: String) -> String { PythonText.path(source + name) }
        if Self.canonical(url(out).path) == Self.canonical(url(PythonText.path(source)).path) {
            throw Failure(message: "--out-dir is the ledger's directory; the 1.0 sidecars must not be overwritten — choose another directory")
        }
        let oldText = try inputs.text(beside("structure.json"), missing: "not found")
        guard let old = try? JSONValue.parse(oldText) else { throw Failure(message: "structure.json: invalid JSON") }
        guard old.isObject else { throw Failure(message: "structure.json: not a JSON object") }
        guard old["structure_version"]?.string == "1.0" else {
            throw Failure(message: "structure.json has structure_version \(PythonText.repr(old["structure_version"] ?? .null)); only version 1.0 is migrated")
        }
        if NewFiles.isTaken(PythonText.path(out), workingDirectory), PythonFiles.kind(url(PythonText.path(out)).path) != .directory {
            throw Failure(message: "\(PythonText.path(out)) is there and is not a directory")
        }
        let existing = Self.outputs.filter { NewFiles.isTaken(StructureInputs.under(out, $0), workingDirectory) }
        guard existing.isEmpty else {
            throw Failure(message: "\(PythonText.path(out)) already holds \(existing.joined(separator: ", ")); remove them or choose another --out-dir")
        }
        let oldRecords = try Self.objects(inputs, beside("discourse.jsonl"))
        let rows = try Self.objects(inputs, PythonText.path(jsonl)).filter { !$0.has("retired") }
        let ledger = try rows.map { row in
            guard let id = row["id"]?.string else { throw Failure(message: "\(StructureInputs.name(PythonText.path(jsonl))): a proposition has no `id` that is a text") }
            return (id: id, location: row["location"])
        }
        let lines = PythonText.lines(try inputs.text(PythonText.path(tex), missing: "TeX file not found"))
        guard let entries = (old["sections"] ?? .array([])).array else { throw Failure(message: "structure.json: `sections` is not a list") }
        let paragraphs = try Self.paragraphs(ledger, starts: Set(entries.compactMap { $0["first_prop"]?.string.map(Paragraphs.scalars) }), lines)
        let sections = try Self.sections(entries)
        let relations = migrate(oldRecords, ledger.map(\.id), paragraphs)
        let newParagraphs = self.paragraphs(paragraphs, relations, sectionFirsts: Set(sections.map(\.first)))
        let starts = Dictionary(ledger.map { (PythonKey($0.id), Location.parse($0.location?.string ?? "")?.start ?? 0) }, uniquingKeysWith: { $1 })
        let parents = self.parents(sections, starts, Self.headings(lines))
        structure = PythonFiles.object([
            "structure_version": .string("2.0"), "thesis": old["thesis"] ?? .array([]),
            "sections": .array(sections.map { section in
                let kept = ["id", "heading", "role", "first_prop"].compactMap { key in section.entry[key].map { JSONMember(key: key, value: $0) } }
                let parent = parents[section.id].flatMap { $0.isTrue ? [JSONMember(key: "parent", value: $0)] : nil }
                return .object(kept + (parent ?? []))
            }),
            "paragraphs": .array(newParagraphs),
        ])
    }

    // MARK: - Reading

    /// `path.resolve()`: links are followed as far as the path exists, and the rest is taken as it is written.
    private static func canonical(_ path: String) -> String {
        path.split(separator: "/").reduce("") { done, part in
            switch part {
            case ".": return done
            case "..": return String(done.prefix(upTo: done.lastIndex(of: "/") ?? done.startIndex))
            default:
                let next = done + "/" + part
                guard let real = Article.real(URL(fileURLWithPath: next)) else { return next }
                return real == "/" ? "" : real
            }
        }
    }

    private static func objects(_ inputs: StructureInputs, _ path: String) throws -> [JSONValue] {
        try PythonText.lines(try inputs.text(path, missing: "not found")).enumerated().compactMap { index, line in
            if PythonText.stripped(line).isEmpty { return nil }
            let place = "\(StructureInputs.name(path)) line \(index + 1)"
            guard let value = try? JSONValue.parse(line) else { throw Failure(message: "\(place): invalid JSON") }
            guard value.isObject else { throw Failure(message: "\(place): not a JSON object") }
            return value
        }
    }

    private static func sections(_ entries: [JSONValue]) throws -> [Section] {
        try entries.enumerated().map { index, entry in
            guard let id = entry["id"].flatMap({ PythonKey($0) }), let first = entry["first_prop"].flatMap({ PythonKey($0) }) else {
                throw Failure(message: "structure.json: section \(index + 1) has no usable `id` or `first_prop`")
            }
            return Section(entry: entry, id: id, first: first)
        }
    }

    /// The paragraphs of the TeX source, by the rule of `propositions paragraphs`, for a manuscript of one file.
    private static func paragraphs(_ ledger: [(id: String, location: JSONValue?)], starts: Set<[UInt32]>, _ lines: [String]) throws -> [Paragraphs.Paragraph] {
        let runs = Paragraphs.runs(lines)
        for (id, location) in ledger {
            let raw = location ?? .string("")
            guard let text = raw.string, let parsed = Location.parse(text) else { throw Failure(message: "cannot parse location \(PythonText.repr(raw)) of \(id)") }
            if let file = parsed.file, file != "main.tex" {
                throw Failure(message: "location \(text) names another file; multi-file manuscripts are not supported, list paragraphs by hand")
            }
            guard parsed.start <= runs.count, runs[parsed.start - 1] != nil else { throw Failure(message: "location \(text) of \(id) is not inside a TeX paragraph") }
        }
        do {
            return try Paragraphs.derive(propositions: ledger.map { ($0.id, $0.location?.string) }, starts: starts) { _ in lines }
        } catch let failure as Paragraphs.Failure {
            throw Failure(message: failure.message)
        }
    }

    /// The first sectioning command of each line, before its first `%`.
    private static func headings(_ lines: [String]) -> [Heading] {
        let levels = [("chapter", 0), ("section", 1), ("subsection", 2), ("subsubsection", 3)]
        return lines.enumerated().compactMap { index, line in
            let text = Array(line.unicodeScalars.prefix { $0 != "%" })
            for start in text.indices where text[start] == "\\" {
                guard let (name, level) = levels.first(where: { opens(text, start + 1, $0.0) }) else { continue }
                return Heading(line: index + 1, level: level, command: name)
            }
            return nil
        }
    }

    /// Whether the name of a command stands at a place, with its star or not, and its argument follows.
    private static func opens(_ text: [Unicode.Scalar], _ start: Int, _ name: String) -> Bool {
        guard text[start...].starts(with: name.unicodeScalars) else { return false }
        var rest = text[(start + name.unicodeScalars.count)...]
        if rest.first == "*" { rest = rest.dropFirst() }
        return rest.first { !PythonText.isSpace($0) }.map { $0 == "{" || $0 == "[" } ?? false
    }

    // MARK: - Writing version 2.0

    private mutating func note(_ kind: String, _ id: JSONValue, _ reason: String) {
        review.append((kind, PythonFiles.object(["kind": .string(kind), "id": id, "reason": .string(reason)])))
    }

    private static func known(_ relation: JSONValue?) -> String? { relation?.string.flatMap { StructureVocabulary.relations.contains($0) ? $0 : nil } }

    /// Makes the records, and gives the old relation of the first record of each paragraph, by the paragraph's id.
    private mutating func migrate(_ old: [JSONValue], _ ids: [String], _ paragraphs: [Paragraphs.Paragraph]) -> [String: JSONValue] {
        let positions = Dictionary(ids.enumerated().map { (JSONKey($1), $0 + 1) }, uniquingKeysWith: { $1 })
        let firsts = Dictionary(paragraphs.map { (JSONKey($0.firstProp), $0.id) }, uniquingKeysWith: { $1 })
        var relations: [String: JSONValue] = [:], previous = JSONValue.null
        for record in old {
            let id = record["prop_id"] ?? .null, relation = record["relation"], key = id.string.map { JSONKey($0) }
            if let word = relation?.string, ["start", "shift", "return"].contains(word) {
                let item = PythonFiles.object(["kind": .string("record"), "position": .whole(key.flatMap { positions[$0] }), "prop_id": id, "original_relation": .string(word)])
                review.append(("record", .object((item.members ?? []) + (record["refers_to"].map { [JSONMember(key: "refers_to", value: $0)] } ?? []))))
            }
            let kept = Revise.deduplicated(record.members ?? []).filter { !["relation", "refers_to"].contains($0.key) }
            if let paragraph = key.flatMap({ firsts[$0] }) {
                relations[paragraph] = relation ?? .null
                records.append(.object(kept))
            } else {
                records.append(.object([
                    JSONMember(key: "prop_id", value: id), JSONMember(key: "head", value: previous),
                    JSONMember(key: "relation", value: .string(Self.known(relation) ?? "continue")),
                ] + kept.filter { $0.key != "prop_id" }))
            }
            previous = id
        }
        return relations
    }

    private mutating func paragraphs(_ paragraphs: [Paragraphs.Paragraph], _ relations: [String: JSONValue], sectionFirsts: Set<PythonKey>) -> [JSONValue] {
        paragraphs.enumerated().map { index, paragraph in
            let old = relations[paragraph.id], relation = Self.known(old), id = JSONValue.string(paragraph.id)
            var members = [JSONMember(key: "id", value: id), JSONMember(key: "first_prop", value: .string(paragraph.firstProp))]
            if index == 0 || sectionFirsts.contains(PythonKey(paragraph.firstProp)) {
                if let relation { note("paragraph", id, "first paragraph of a section; its 1.0 relation `\(relation)` to the previous section was dropped") }
            } else {
                members.append(JSONMember(key: "head", value: .string(paragraphs[index - 1].id)))
                members.append(JSONMember(key: "relation", value: .string(relation ?? "continue")))
                if relation == nil { note("paragraph", id, "relation replaced by `continue` (1.0 relation `\((old ?? .null).pythonText)`)") }
            }
            return .object(members)
        }
    }

    /// The id of the parent of each section, from the levels of the headings.
    private mutating func parents(_ sections: [Section], _ starts: [PythonKey: Int], _ headings: [Heading]) -> [PythonKey: JSONValue] {
        var headingOf: [PythonKey: Int] = [:], order: [Section] = []
        for section in sections {
            guard let line = starts[section.first], let index = headings.lastIndex(where: { $0.line <= line }) else { continue }
            if headingOf.updateValue(index, forKey: section.id) == nil { order.append(section) }
        }
        let owners = Dictionary(order.map { (headingOf[$0.id]!, $0.entry["id"]!) }, uniquingKeysWith: { $1 })
        var parents: [PythonKey: JSONValue] = [:]
        for section in sections {
            let id = section.entry["id"]!
            parents[section.id] = .null
            guard let index = headingOf[section.id] else {
                note("section", id, "no sectioning command found before its first proposition; parent could not be determined (left top-level)")
                continue
            }
            guard let enclosing = headings[..<index].lastIndex(where: { $0.level < headings[index].level }) else { continue }
            if let owner = owners[enclosing] {
                parents[section.id] = owner
            } else {
                note("section", id, "the enclosing \\\(headings[enclosing].command) on line \(headings[enclosing].line) has no section entry; "
                    + "parent could not be determined (left top-level)")
            }
        }
        return parents
    }

    /// What is said before the three files are written, and the step that writes them, all or none.
    func plan(to out: String, workingDirectory: URL) throws -> WritingPlan {
        func lines(_ value: JSONValue) -> String { StructureRun.json(value).map { $0 + "\n" }.joined() }
        let texts = [lines(structure), records.map { Revise.dumps($0.asPythonWrites) + "\n" }.joined(), lines(PythonFiles.object(["items": .array(review.map(\.item))]))]
        let directory = PythonText.path(out), named = "\(directory)/structure.json, discourse.jsonl and migration-review.json"
        func count(_ kind: String) -> Int { review.filter { $0.kind == kind }.count }
        let end = ["wrote \(named)", "review: \(count("record")) record(s), \(count("paragraph")) paragraph(s), \(count("section")) section(s)"]
        let files: NewFiles
        do { files = try NewFiles(zip(Self.outputs, texts).map { ($0, $1) }, in: directory, workingDirectory) } catch { throw Failure(message: error.message) }
        return WritingPlan(said: CommandResult(stdout: ["about to write \(named); no file is replaced"], exitCode: 0)) {
            do throws(ToolStop) {
                try files.write()
                return CommandResult(stdout: end, exitCode: 0)
            } catch { return error.result() }
        }
    }
}

struct StructureMigrateOptions: WritingCommand {
    static let configuration = CommandConfiguration(
        commandName: "migrate",
        abstract: "Turn structure sidecars of version 1.0 into version 2.0.",
        discussion: """
            Reads structure.json and discourse.jsonl beside the ledger and writes structure.json, \
            discourse.jsonl and migration-review.json into --out-dir, and nowhere else: all three or none, and \
            never in the place of something that is there. It says so before it writes. The paragraphs come \
            from the blank lines of the TeX file, each sentence hangs on the one before it, and the parent of \
            a section comes from the level of its heading. The review lists what has to be looked at. A \
            manuscript of several files is not migrated.
            Exit codes: 0 the files are written; 2 an input is missing or invalid, the sidecars are not of \
            version 1.0, --out-dir is the directory of the ledger or already holds one of the files, a file \
            cannot be written, or an argument is wrong.
            """)

    @Option(help: "The ledger (main.jsonl); the sidecars of version 1.0 are beside it.")
    var jsonl: String

    @Option(help: "The manuscript's main TeX file.")
    var tex: String

    @Option(help: "The directory for the sidecars of version 2.0 and for migration-review.json.")
    var outDir: String

    func plan(workingDirectory: URL) -> WritingPlan {
        var plan: WritingPlan?
        let read = StructureRun.result(unfit: 2) {
            plan = try StructureMigration(jsonl: jsonl, tex: tex, out: outDir, workingDirectory: workingDirectory).plan(to: outDir, workingDirectory: workingDirectory)
            return []
        }
        return plan ?? WritingPlan(said: read)
    }
}
