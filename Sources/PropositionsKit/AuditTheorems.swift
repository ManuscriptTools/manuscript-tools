import ArgumentParser
import Foundation

/// `propositions audit theorems`, the port of `audit-theorem-boundaries.py`: the theorem-like environments of
/// one file with their lines, or whether the propositions of a ledger stand inside the one they name.
enum AuditTheorems {
    enum Format: String, ExpressibleByArgument, CaseIterable { case text, md, json }

    private static func text(_ bytes: [UInt8]) -> String { String(decoding: bytes, as: UTF8.self) }

    /// `json.dumps(…, indent=2)`, which writes every letter outside ASCII as an escape.
    private static func json(_ environments: [TheoremEnvironment]) -> [String] {
        func name(_ label: [UInt8]?) -> JSONValue { label.map { .string(text($0)) } ?? .null }
        let value = JSONValue.array(environments.map {
            PythonFiles.object(["type": .string(text($0.type)), "begin_line": PythonFiles.number($0.begin), "label": name($0.label),
                                "proof_target": name($0.proofTarget), "end_line": PythonFiles.number($0.end)])
        })
        return PythonFiles.dumps(value, indent: 2).map { line in
            line.unicodeScalars.map { scalar in
                scalar.value < 0x7F ? String(scalar) : String(scalar).utf16.map { unit in
                    let hex = String(unit, radix: 16)
                    return "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                }.joined()
            }.joined()
        }
    }

    private static func inventory(_ environments: [TheoremEnvironment], _ format: Format) -> [String] {
        func label(_ one: TheoremEnvironment) -> String { one.label.map(text) ?? "(no-label)" }
        switch format {
        case .json: return json(environments)
        case .md:
            return ["| label | type | begin | end | line count |", "|-------|------|-------|-----|------------|"]
                + environments.map { "| `\(label($0))` | \(text($0.type)) | L\($0.begin) | L\($0.end) | \($0.end - $0.begin + 1) |" }
        case .text:
            return ["type          begin    end  label", String(repeating: "-", count: 60)] + environments.map {
                "\(ToolFiles.padded(text($0.type), 12)) \(ToolFiles.aligned($0.begin, 6)) \(ToolFiles.aligned($0.end, 6))  \(label($0))"
            }
        }
    }

    /// The lines that the first `main.tex:L<start>[-L<end>]` in a location names, whatever stands around it.
    static func lines(in location: String) -> ClosedRange<Int>? {
        let scalars = Array(location.unicodeScalars), name = Array("main.tex:L".unicodeScalars)
        func number(at start: Int) -> (value: Int, end: Int)? {
            var end = start
            while end < scalars.count, scalars[end].properties.numericType == .decimal { end += 1 }
            return end == start ? nil : PythonText.integer(PythonText.string(scalars[start..<end])).map { ($0, end) }
        }
        for start in scalars.indices where scalars[start...].starts(with: name) {
            guard let first = number(at: start + name.count) else { continue }
            var last = first.value
            if scalars[first.end...].starts(with: ["-", "L"]), let second = number(at: first.end + 2) { last = second.value }
            return first.value >= 1 && last >= first.value ? first.value...last : nil
        }
        return nil
    }

    /// The lines that say whether each proposition stands inside the environment it names.
    private static func compare(_ environments: [TheoremEnvironment], ledger: String, shown: String) throws(ToolStop) -> CommandResult {
        let byLabel = TheoremEnvironments.byLabel(environments)
        var total = 0, checked = 0, withoutBlock = 0, unresolved = 0
        var mismatches: [String] = []
        for (index, raw) in ToolFiles.lines(ledger).enumerated() {
            guard let row = try? JSONValue.parse(PythonText.stripped(raw)) else { continue }
            func stop(_ problem: String) -> ToolStop { ToolStop("line \(index + 1) of \(shown): \(problem)") }
            guard row.isObject else { throw stop("not a JSON object") }
            total += 1
            guard let block = row["containing_block"], block.isTrue, let location = row["location"], location.isTrue else { withoutBlock += 1; continue }
            guard let name = block.string else { throw stop("`containing_block` is not a string") }
            guard let allowed = byLabel[TheoremEnvironments.label(ofBlock: name).label] else { unresolved += 1; continue }
            checked += 1
            guard let written = location.string else { throw stop("`location` is not a string") }
            guard let lines = lines(in: written) else { continue }
            if allowed.contains(where: { $0.begin <= lines.lowerBound && lines.upperBound <= $0.end }) { continue }
            let places = allowed.map { "\(text($0.type)):L\($0.begin)-L\($0.end)" }.joined(separator: ", ")
            mismatches.append("  - prop \(row["id"]?.pythonText ?? "?") containing_block=\(PythonText.repr(block)) location=\(written) not in [\(places)]")
        }
        let summary = "  [summary] total=\(total) checked=\(checked) skipped_no_cb_or_loc=\(withoutBlock) "
            + "skipped_unresolvable_cb=\(unresolved) mismatches=\(mismatches.count)"
        let head = mismatches.isEmpty ? "OK: 0 mismatches in \(shown)" : "FAIL: \(mismatches.count) mismatch(es) in \(shown)"
        return CommandResult(stdout: [head, summary] + mismatches, exitCode: mismatches.isEmpty ? 0 : 1)
    }

    static func run(tex: String, format: Format, jsonl: String?, workingDirectory: URL) -> CommandResult {
        var notes: [String] = []
        do throws(ToolStop) {
            func require(_ path: String) throws(ToolStop) -> String {
                let shown = PythonText.path(path)
                guard PythonFiles.kind(PythonFiles.url(shown, workingDirectory).path) != nil else { throw ToolStop("\(shown) not found") }
                return shown
            }
            let lines = TheoremEnvironments.lines(try ToolFiles.text(try require(tex), workingDirectory))
            let found = TheoremEnvironments.read(lines, types: TheoremEnvironments.types([lines]))
            notes = found.unclosed.map { "WARN: parse_envs() — unmatched \\begin{\(text($0.type))} at line \($0.begin) (no matching \\end)" }
            guard let jsonl else { return CommandResult(stdout: inventory(found.closed, format), stderr: notes, exitCode: 0) }
            let shown = try require(jsonl)
            let result = try compare(found.closed, ledger: ToolFiles.text(shown, workingDirectory), shown: shown)
            return CommandResult(stdout: result.stdout, stderr: notes, exitCode: result.exitCode)
        } catch { return error.result(notes) }
    }
}

struct AuditTheoremsOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "theorems",
        abstract: "List the theorem-like environments of a file with their lines, or compare a ledger with them.",
        discussion: """
            The environments are those the file declares with \\newtheorem, and proof; when it declares \
            none, theorem, lemma, proposition, corollary, definition, remark, conjecture and proof. It \
            reads this one file and not what it includes. A \\begin without its \\end is named on \
            standard error. With --jsonl it prints no list: it says which propositions have a location \
            outside the environment, and its proof, that their containing_block names. propositions \
            validate ledger checks the same over the whole manuscript as its rule R9.
            Exit codes: 0 listed, or no mismatch; 1 at least one mismatch; 2 a file cannot be read, a \
            line of the ledger cannot be compared, or an argument is wrong.
            """)

    @Argument(help: "The file, such as manuscript/main.tex.")
    var texPath: String

    @Option(help: "text, md or json; without effect together with --jsonl.")
    var format = AuditTheorems.Format.text

    @Option(help: "The ledger to compare.")
    var jsonl: String?

    func result(workingDirectory: URL) -> CommandResult {
        AuditTheorems.run(tex: texPath, format: format, jsonl: jsonl, workingDirectory: workingDirectory)
    }
}
