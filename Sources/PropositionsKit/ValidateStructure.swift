import ArgumentParser
import Foundation

/// `propositions validate structure`: the port of `validate-structure.py` (issue 68), with the report of what
/// each rule examined, which the Python does not have.
struct ValidateStructureOptions: ResultCommand {
    enum Format: String, ExpressibleByArgument, CaseIterable { case text, json }

    static let configuration = CommandConfiguration(
        commandName: "structure",
        abstract: "Check a ledger's article-structure sidecars, format 2.0 (S1-S9).",
        discussion: """
            The rules are those of docs/STRUCTURE.md. The command reads the ledger, structure.json and \
            discourse.jsonl, and the vocabulary when a record has a move or a paragraph has a type; then \
            --vocabulary has to be given, because the vocabulary is a file of the plugin and not of this command.
            With --report, the units that each rule examined, those that gave it nothing to compare and \
            those that it skipped, with the reason, are written to a file as JSON, with the SHA-256 of every \
            file that was read. Nothing else is written.
            Exit codes: 0 no rule fails (warnings and information allowed); 1 at least one rule fails; 2 an \
            input file is missing, unreadable or not valid JSON, structure_version is not "2.0", the \
            vocabulary is needed and cannot be used, the report cannot be written, or an argument is wrong.
            """)

    @Option(help: "The ledger (main.jsonl).")
    var jsonl: String

    @Option(help: "The structure file (default: structure.json beside the ledger).")
    var structure: String?

    @Option(help: "The discourse file (default: discourse.jsonl beside the ledger).")
    var discourse: String?

    @Option(help: "The vocabulary of moves and paragraph types (vocabulary.yaml in the plugin's catalog directory).")
    var vocabulary: String?

    @Flag(help: "An unfinished draft: open commitments and an empty thesis are information, and a head may be pending in the last paragraph.")
    var partial = false

    @Option(help: "What is printed: text or json.")
    var format = Format.text

    @OptionGroup var report: ReportFileOption

    func result(workingDirectory: URL) -> CommandResult {
        let files = FilesRead(), mode = partial ? ["partial": "true"] : [:]
        let (result, report) = judge(files, mode: mode, workingDirectory: workingDirectory)
        return result.reporting(report ?? .stopped("validate structure", mode: mode, rules: StructureReport.blocks, reason: result.reason),
                                to: self.report.path, workingDirectory: workingDirectory, inputs: files.asked)
    }

    /// The result, and what was judged; no report when the run stopped before that.
    private func judge(_ files: FilesRead, mode: [String: String], workingDirectory: URL) -> (CommandResult, CheckReport?) {
        let inputs = StructureInputs(workingDirectory, files)
        let check: StructureCheck
        do {
            let (ledger, records, article) = try inputs.article(jsonl: jsonl, structure: structure, discourse: discourse)
            check = try StructureCheck(ledger: ledger, records: records, structure: article, partial: partial) { try inputs.vocabulary(vocabulary) }
        } catch {
            return (CommandResult(stderr: ["error: \(StructureInputs.message(error))"], exitCode: 2), nil)
        }
        return (CommandResult(stdout: format == .json ? Self.json(check, ledger: PythonText.path(jsonl)) : Self.text(check), exitCode: check.count(.error) > 0 ? 1 : 0),
                CheckReport(command: "validate structure", mode: mode, inputs: inputs.read, rules: StructureReport.rules(check)))
    }

    // MARK: - What is printed

    static func text(_ check: StructureCheck) -> [String] {
        var out: [String] = []
        for (rule, name) in StructureCheck.rules {
            let problems = check.problems(of: rule)
            let counted = problems.filter { $0.severity != .info }.count
            out.append("[\(check.status(of: rule))] \(rule) \(name)" + (counted > 0 ? " (\(counted) problem(s))" : ""))
            for problem in problems {
                out.append(problem.severity == .info ? "  [INFO] \(rule) \(problem.place): \(problem.message)"
                    : "  [\(rule)] \(problem.place): \(problem.message)" + (problem.severity == .warning ? " (warning)" : ""))
            }
        }
        let errors = check.count(.error)
        return out + ["\(errors > 0 ? "FAIL" : "OK"): \(errors) error(s), \(check.count(.warning)) warning(s)"]
    }

    /// The JSON of `json.dumps(…, ensure_ascii=False, indent=1)`.
    static func json(_ check: StructureCheck, ledger: String) -> [String] {
        func q(_ text: String) -> String { PythonText.jsonString(text) }
        func number(_ value: Int?) -> String { value.map(String.init) ?? "null" }
        var out = ["{", " \"ledger\": \(q(ledger)),", " \"partial\": \(check.partial),", " \"rules\": ["]
        for (index, (rule, name)) in StructureCheck.rules.enumerated() {
            out += ["  {", "   \"rule\": \(q(rule)),", "   \"name\": \(q(name)),", "   \"status\": \(q(check.status(of: rule))),"]
            let problems = check.problems(of: rule)
            out.append(problems.isEmpty ? "   \"problems\": []" : "   \"problems\": [")
            for (place, problem) in problems.enumerated() {
                out += ["    {", "     \"severity\": \(q(problem.severity.rawValue)),", "     \"position\": \(number(problem.position)),",
                        "     \"prop_id\": \(PythonText.jsonScalar(problem.position == nil ? nil : problem.id)),",
                        "     \"line\": \(number(problem.line)),", "     \"message\": \(q(problem.message))",
                        place == problems.count - 1 ? "    }" : "    },"]
            }
            if !problems.isEmpty { out.append("   ]") }
            out.append(index == StructureCheck.rules.count - 1 ? "  }" : "  },")
        }
        return out + [" ]", "}"]
    }
}

extension PythonText {
    /// A string as `json.dumps(…, ensure_ascii=False)` writes it.
    static func jsonString(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            default:
                if scalar.value < 0x20 {
                    let hex = String(scalar.value, radix: 16)
                    out += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        return out + "\""
    }

    /// A string, a number, true, false or null as `json.dumps` writes it.
    static func jsonScalar(_ value: JSONValue?) -> String {
        switch value {
        case let .string(text)?: jsonString(text)
        case let .bool(truth)?: truth ? "true" : "false"
        case nil, .null?: "null"
        case let value?: ["inf": "Infinity", "-inf": "-Infinity"][repr(value)] ?? repr(value)
        }
    }
}
