import ArgumentParser
import Foundation

/// `propositions assign-ids`, the port of `assign-prop-ids.py`: gives each temporary id (`tmp:<name>`) of
/// staged propositions a UUID v7, in `id` and in `cites`.
enum AssignIDs {
    private enum Line { case other(String), proposition(String, [JSONMember]) }

    /// The text when it is a temporary id. One that begins as such and is not written as one stops the command.
    private static func temporary(_ value: JSONValue?) throws(ToolStop) -> String? {
        guard let text = value?.string, text.utf8.starts(with: "tmp:".utf8) else { return nil }
        let name = text.utf8.dropFirst(4)
        guard !name.isEmpty, name.allSatisfy({ MatchText.isLetter($0) || (0x30...0x39).contains($0) || [UInt8(ascii: "_"), UInt8(ascii: "-")].contains($0) }) else {
            throw ToolStop("malformed temporary identifier: \(PythonText.repr(value))", code: 1)
        }
        return text
    }

    private static func read(_ text: String) throws(ToolStop) -> [Line] {
        var lines: [Line] = []
        for (index, raw) in ToolFiles.lines(text).enumerated() {
            let stripped = PythonText.stripped(raw)
            if stripped.utf8.isEmpty || stripped.utf8.starts(with: "//".utf8) { lines.append(.other(raw)); continue }
            guard let value = try? JSONValue.parse(raw) else { throw ToolStop("line \(index + 1): invalid JSON", code: 1) }
            guard let members = value.members else { throw ToolStop("line \(index + 1): not a JSON object", code: 1) }
            if value.has("cites"), value["cites"]?.array == nil { throw ToolStop("line \(index + 1): 'cites' is not a list", code: 1) }
            lines.append(.proposition(raw, Revise.deduplicated(members)))
        }
        return lines
    }

    /// The text with the temporary ids replaced. A line without one stays as it is.
    static func replaced(_ text: String, source: UUIDv7.Source = .init()) throws(ToolStop) -> String {
        let lines = try read(text)
        var source = source, ids: [String: String] = [:]
        for case let .proposition(_, members) in lines {
            guard let id = try temporary(JSONValue.object(members)["id"]) else { continue }
            if ids[id] != nil { throw ToolStop("duplicate temporary id: \(id)", code: 1) }
            ids[id] = ""
        }
        for case let .proposition(_, members) in lines {
            for cite in JSONValue.object(members)["cites"]?.array ?? [] {
                if let id = try temporary(cite), ids[id] == nil { throw ToolStop("unresolved temporary cite: \(id)", code: 1) }
            }
        }
        for case let .proposition(_, members) in lines {
            if let id = try temporary(JSONValue.object(members)["id"]) { ids[id] = source.next() }
        }
        func new(_ value: JSONValue) -> JSONValue { value.string.flatMap { ids[$0] }.map { .string($0) } ?? value }
        return lines.map { line in
            switch line {
            case let .other(raw): return raw
            case let .proposition(raw, members):
                let changed = members.map { member in
                    if ToolFiles.same(member.key, "id") { return JSONMember(key: member.key, value: new(member.value)) }
                    guard ToolFiles.same(member.key, "cites"), let cites = member.value.array else { return member }
                    return JSONMember(key: member.key, value: .array(cites.map(new)))
                }
                if JSONValue.object(changed) == .object(members) { return raw }
                return Revise.dumps(LocationRefresh.pythonNumbers(.object(changed)))
            }
        }.joined(separator: "\n")
    }

    static func run(input: String, out: String?, source: UUIDv7.Source = .init(), workingDirectory: URL) -> CommandResult {
        do throws(ToolStop) {
            let shown = PythonText.path(input)
            func kind(_ path: String) -> PythonFiles.Kind? { PythonFiles.kind(PythonFiles.url(path, workingDirectory).path) }
            guard kind(shown) == .file else { throw ToolStop("input file does not exist: \(shown)") }
            if let out {
                let path = PythonText.path(out)
                if ToolFiles.same(ToolFiles.resolved(path, workingDirectory), ToolFiles.resolved(shown, workingDirectory)) {
                    throw ToolStop("--out must not be the input file: \(path)")
                }
                if kind(path) != nil { throw ToolStop("--out already exists: \(path)") }
            }
            let text = try replaced(ToolFiles.text(shown, workingDirectory), source: source)
            guard let out else {
                var result = CommandResult(stdout: text.utf8.isEmpty ? [] : [text], exitCode: 0)
                result.endsOpen = true
                return result
            }
            guard try ToolFiles.write(text, to: out, new: true, workingDirectory) else {
                throw ToolStop("--out already exists: \(PythonText.path(out))")
            }
            return CommandResult(exitCode: 0)
        } catch { return error.result() }
    }
}

struct AssignIDsOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "assign-ids",
        abstract: "Replace the temporary ids of staged propositions by UUID v7 ids.",
        discussion: """
            A temporary id is tmp: and one or more letters, digits, hyphens or underscores. Each one that \
            is the id of a proposition gets a new UUID, in id and in every cites; the UUIDs increase in \
            the order of the lines. A line without a temporary id, an empty line and a comment line stay \
            as they are. The input file is never changed, and --out never replaces a file.
            Exit codes: 0 done; 1 a temporary id is used twice, is cited and not there, or is not written \
            as one, or a line is not a JSON object with a list of cites; 2 a file cannot be read or \
            written, or an argument is wrong. With 1 and 2 no result is written.
            """)

    @Argument(help: "The staged propositions, one to a line.")
    var input: String

    @Option(help: "The file to write, which must not be there yet (default: standard output).")
    var out: String?

    func result(workingDirectory: URL) -> CommandResult { AssignIDs.run(input: input, out: out, workingDirectory: workingDirectory) }
}
