import ArgumentParser
import Foundation

/// `propositions structure summary`: what the staged sidecars of the article structure hold, for the author to
/// look over before they are written. The step A5 of the skill prop-annotate.
enum StructureSummary {
    /// How often each value occurs, the most frequent first and equal ones in the order of their first place,
    /// as Python prints the dictionary of a `Counter`.
    private static func counted(_ values: [String]) -> String {
        var order: [String] = [], counts: [JSONKey: Int] = [:]
        for value in values {
            if counts[JSONKey(value)] == nil { order.append(value) }
            counts[JSONKey(value), default: 0] += 1
        }
        let sorted = order.enumerated().map { (at: $0, value: $1, count: counts[JSONKey($1)]!) }.sorted { $0.count != $1.count ? $0.count > $1.count : $0.at < $1.at }
        return "{" + sorted.map { "\(PythonText.repr(.string($0.value))): \($0.count)" }.joined(separator: ", ") + "}"
    }

    /// One object of a sidecar, with the name it has in a message.
    private struct Entry {
        let value: JSONValue
        let name: String

        init(_ value: JSONValue, _ name: String) throws(ToolStop) {
            guard value.isObject else { throw ToolStop("\(name) is not a JSON object") }
            (self.value, self.name) = (value, name)
        }

        func has(_ key: String) -> Bool { value.has(key) }

        func string(_ key: String) throws(ToolStop) -> String {
            guard let text = value[key]?.string else { throw ToolStop("\(name): `\(key)` is not a string") }
            return text
        }

        func list(_ key: String) throws(ToolStop) -> [JSONValue] {
            guard let value = value[key] else { return [] }
            guard let items = value.array else { throw ToolStop("\(name): `\(key)` is not a list") }
            return items
        }
    }

    /// The values of a key in the entries that have it.
    private static func values(_ key: String, _ entries: [Entry]) throws(ToolStop) -> [String] {
        var out: [String] = []
        for entry in entries where entry.has(key) { out.append(try entry.string(key)) }
        return out
    }

    private static func objects(_ path: String, _ workingDirectory: URL) throws(ToolStop) -> [Entry] {
        var entries: [Entry] = []
        for (index, raw) in ToolFiles.lines(try ToolFiles.text(path, workingDirectory)).enumerated() {
            let stripped = PythonText.stripped(raw)
            if stripped.utf8.isEmpty || stripped.utf8.starts(with: "//".utf8) { continue }
            guard let value = try? JSONValue.parse(raw) else { throw ToolStop("line \(index + 1) of \(path) is not JSON") }
            entries.append(try Entry(value, "line \(index + 1) of \(path)"))
        }
        return entries
    }

    private struct Commitment {
        let id: String
        var kind: String
        var opened: Int
        var kept: [Int] = []
    }

    private static func lines(ledger: String, stage: String, _ workingDirectory: URL) throws(ToolStop) -> [String] {
        var places: [JSONKey: Int] = [:]
        for (index, row) in try objects(ledger, workingDirectory).filter({ !$0.has("retired") }).enumerated() { places[JSONKey(try row.string("id"))] = index + 1 }
        func place(_ id: String, _ name: String) throws(ToolStop) -> Int {
            guard let found = places[JSONKey(id)] else { throw ToolStop("\(name): \(PythonText.repr(.string(id))) is not a proposition of the ledger that is not retired") }
            return found
        }
        let records = try objects(FilesRead.under(stage, "discourse.jsonl"), workingDirectory)
        var before = 0, after = 0, pending = 0
        for record in records {
            guard let head = record.value["head"] else { continue }
            if case .null = head { continue }
            let text = try record.string("head")
            if text == "pending" { pending += 1; continue }
            let own = try place(record.string("prop_id"), record.name), at = try place(text, record.name)
            if at < own { before += 1 } else if at > own { after += 1 }
        }
        var commitments: [Commitment] = [], known: [JSONKey: Int] = [:]
        for record in records {
            for item in try record.list("opens") {
                let item = try Entry(item, "an item of `opens` on \(record.name)"), id = try item.string("id")
                let one = Commitment(id: id, kind: try item.string("kind"), opened: try place(record.string("prop_id"), record.name))
                if let index = known[JSONKey(id)] { commitments[index] = one } else { known[JSONKey(id)] = commitments.count; commitments.append(one) }
            }
        }
        for record in records {
            for item in try record.list("discharges") {
                guard let id = item.string, let index = known[JSONKey(id)] else { throw ToolStop("\(record.name): \(PythonText.repr(item)) is discharged and never opened") }
                commitments[index].kept.append(try place(record.string("prop_id"), record.name))
            }
        }
        var out = ["relations: \(counted(try values("relation", records)))",
                   "moves: \(counted(try values("move", records)))  without a move: \(records.filter { !$0.has("move") }.count)",
                   "heads: before \(before) after \(after) roots \(records.filter { !$0.has("head") }.count) pending \(pending)", "commitments:"]
        out += commitments.map { one in
            let kept = one.kept.isEmpty ? "never" : "[" + one.kept.map { "'#\($0)'" }.joined(separator: ", ") + "]"
            return "  \(ToolFiles.padded(one.id, 28)) \(ToolFiles.padded(one.kind, 13)) opened #\(ToolFiles.padded(String(one.opened), 4)) kept \(kept)"
        }

        let path = FilesRead.under(stage, "structure.json")
        guard let value = try? JSONValue.parse(ToolFiles.text(path, workingDirectory)) else { throw ToolStop("\(path) is not JSON") }
        let article = try Entry(value, path)
        for key in ["sections", "paragraphs", "thesis"] where !article.has(key) { throw ToolStop("\(path) has no `\(key)`") }
        out.append("sections:")
        for (index, item) in try article.list("sections").enumerated() {
            let section = try Entry(item, "section \(index + 1) of \(path)")
            let first = try place(section.string("first_prop"), section.name)
            guard let heading = section.value["heading"] else { throw ToolStop("\(section.name) has no `heading`") }
            let parent = section.value["parent"].flatMap { $0.isTrue ? "  (under \($0.pythonText))" : nil } ?? ""
            out.append("  #\(ToolFiles.padded(String(first), 4)) \(ToolFiles.padded(try section.string("role"), 13)) \(heading.pythonText)\(parent)")
        }
        var paragraphs: [Entry] = []
        for (index, item) in try article.list("paragraphs").enumerated() { paragraphs.append(try Entry(item, "paragraph \(index + 1) of \(path)")) }
        var thesis: [String] = []
        for item in try article.list("thesis") {
            guard let id = item.string else { throw ToolStop("\(path): an item of `thesis` is not a string") }
            thesis.append("'#\(try place(id, "`thesis` of \(path)"))'")
        }
        return out + ["paragraphs: \(paragraphs.count)  with a head: \(paragraphs.filter { $0.has("head") }.count)",
                      "paragraph types: \(counted(try values("type", paragraphs)))  without a type: \(paragraphs.filter { !$0.has("type") }.count)",
                      "thesis: [\(thesis.joined(separator: ", "))]", "notes: \(records.filter { $0.value["note"]?.isTrue == true }.count)"]
    }

    static func run(jsonl: String, stage: String, workingDirectory: URL) -> CommandResult {
        do throws(ToolStop) {
            return CommandResult(stdout: try lines(ledger: PythonText.path(jsonl), stage: PythonText.path(stage), workingDirectory), exitCode: 0)
        } catch { return error.result() }
    }
}

struct StructureSummaryOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "summary",
        abstract: "Print what the staged sidecars of the article structure hold.",
        discussion: """
            Reads discourse.jsonl and structure.json in the directory and prints how often each relation, \
            move and paragraph type occurs, where the heads are, each commitment with the places that \
            open and keep it, the sections, and the thesis. A number after # is the place of a \
            proposition among those of the ledger that are not retired. It judges nothing: \
            propositions validate structure does.
            Exit codes: 0 printed; 2 a file cannot be read or is not of that form, or an argument is wrong.
            """)

    @Option(help: "The ledger.")
    var jsonl: String

    @Option(help: "The directory with discourse.jsonl and structure.json.")
    var stage: String

    func result(workingDirectory: URL) -> CommandResult { StructureSummary.run(jsonl: jsonl, stage: stage, workingDirectory: workingDirectory) }
}
