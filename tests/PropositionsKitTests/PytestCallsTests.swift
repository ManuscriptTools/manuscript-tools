import Foundation
import Testing
@testable import PropositionsKit

/// The calls that the pytest suite made of the Python tools before both were deleted (issue 328), with what the
/// tools answered: each is made again of the command that took the tool's place.
/// `tests/fixtures/retired-python/pytest-calls.json` holds one call on each line.
struct PytestCallsTests {
    struct Call: Decodable, CustomTestStringConvertible {
        enum File: Decodable {
            case directory, text(String), link(String), bytes(Data)

            init(from decoder: any Decoder) throws {
                let container = try decoder.singleValueContainer()
                if container.decodeNil() { self = .directory; return }
                if let text = try? container.decode(String.self) { self = .text(text); return }
                let kind = try container.decode([String: String].self)
                if let target = kind["link"] { self = .link(target) } else { self = .bytes(Data((kind["latin1"] ?? "").unicodeScalars.map { UInt8($0.value) })) }
            }
        }
        var tool: String, test: String, examples: [String]?, arguments: [String], files: [String: File?]?
        var exit: Int32, stdout: String?, stderr: String?, after: [String: File?]?
        var testDescription: String { "\(tool) in \(test)" }
    }

    static let calls: [Call] = {
        let data = FileManager.default.contents(atPath: repositoryRoot.appending(path: "tests/fixtures/retired-python/pytest-calls.json").path)
        return (try? JSONDecoder().decode([Call].self, from: data ?? Data())) ?? []
    }()

    /// The command of each tool.
    static let commands = [
        "validate-propositions.py": ["validate", "ledger"], "validate-structure.py": ["validate", "structure"],
        "validate-verification.py": ["validate", "verification"], "proofread-to-verification.py": ["records", "proofread"],
        "check-extraction-coverage.py": ["validate", "coverage"], "refresh-prop-locations.py": ["locations"],
        "audit-code-manuscript.py": ["audit", "code"], "structure-state.py": ["structure", "state"],
        "structure-explain.py": ["structure", "explain"], "structure-links.py": ["structure", "links"], "structure-metrics.py": ["structure", "metrics"],
        "validate-tschema.py": [],
    ]

    struct Answer: Equatable { var exit: Int32, stdout: String, stderr: String, files: [String: String] }

    /// What the command answers, with the directory of the case as `{dir}`.
    static func answer(_ call: Call) throws -> Answer {
        let box = try Manuscript([:]), root = ReadingOrder.following(box.root.path)
        try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
        func placed(_ text: String) -> String { text.replacingOccurrences(of: "{dir}", with: root).replacingOccurrences(of: "{repo}", with: repositoryRoot.path) }
        for (name, file) in (call.files ?? [:]).sorted(by: { $0.key < $1.key }) {
            let url = URL(filePath: root).appending(path: name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            switch file ?? .directory {
            case .directory: try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            case .text(let text): try Data(placed(text).utf8).write(to: url)
            case .bytes(let data): try data.write(to: url)
            case .link(let target): try FileManager.default.createSymbolicLink(atPath: url.path, withDestinationPath: placed(target))
            }
        }
        var arguments = call.arguments.map(placed)
        // The Python tools found the vocabulary of the plugin themselves.
        if ["validate-structure.py", "structure-explain.py", "structure-links.py"].contains(call.tool), !arguments.contains("--vocabulary") {
            arguments += ["--vocabulary", RecordedPython.catalog("vocabulary.yaml")]
        }
        let before = try PortedTool.files(below: URL(filePath: root))
        let result = call.tool == "validate-tschema.py" ? TschemaCheckCLI.run(arguments, workingDirectory: URL(filePath: root))
            : PropositionsCLI.run((commands[call.tool] ?? []) + arguments, workingDirectory: URL(filePath: root))
        func hidden(_ text: String) -> String { text.replacingOccurrences(of: root, with: "{dir}").replacingOccurrences(of: repositoryRoot.path, with: "{repo}") }
        func text(_ lines: [String]) -> String { hidden(lines.map { $0 + "\n" }.joined()) }
        var stdout = text(result.stdout)
        if result.endsOpen, !stdout.isEmpty { stdout.removeLast() }
        let files = try PortedTool.files(below: URL(filePath: root)).filter { before[$0.key] != $0.value }.mapValues(hidden)
        return Answer(exit: result.exitCode, stdout: stdout, stderr: text(result.stderr), files: files)
    }

    /// An answer without what the specifications list as different in the command, which these calls come upon.
    static func compared(_ answer: Answer, of tool: String) -> Answer {
        var answer = answer
        // The words of Python's own readers after the finding, and of the system where a file is not there.
        for (pattern, text) in [(#"((?:malformed|invalid) JSON|parse error|syntax error at line \d+|cannot read [^:\n]*\.py)(?:: | \()[^\n]*"#, "$1"),
                                (#"\[Errno 2\] No such file or directory: '([^'\n]*)'"#, "$1"),
                                ("migrate-structure-v2\\.py", "`propositions structure migrate`"), ("run validate-structure\\.py and", "run `propositions validate structure` and")] {
            answer.stderr = answer.stderr.replacingOccurrences(of: pattern, with: text, options: .regularExpression)
            answer.stdout = answer.stdout.replacingOccurrences(of: pattern, with: text, options: .regularExpression)
        }
        var dropped: [String] = []
        // The Python audit ended its report without a line end.
        if tool == "audit-code-manuscript.py", answer.stdout.hasSuffix("\n") { answer.stdout.removeLast() }
        switch tool {
        // R9 names the propositions it did not examine.
        case "validate-propositions.py": dropped = [#"\[summary\] R9 — \d+ prop\(s\) not examined[^\n]*\n(?: {4}[^\n]*\n)*"#]
        // The command names every verdict that stands against a proposition.
        case "validate-verification.py": dropped = [#"\[(?:not-refuted|WARN\] disagreement)[^\n]*\n"#]
        case "audit-code-manuscript.py": dropped = [#"  "tool": "[^"]*",\n  "version": "[^"]*",\n"#]
        default: break
        }
        for pattern in dropped { answer.stdout = answer.stdout.replacingOccurrences(of: pattern, with: "", options: .regularExpression) }
        // The command names the entries of a bibliography that it cannot read.
        if tool == "audit-code-manuscript.py" { answer.stderr = answer.stderr.replacing(#/warning: not read: [^\n]* no key that can be read\n/#, with: "") }
        // How the arguments were wrong is said in other words.
        if answer.exit == 2, answer.stderr.contains(#/(?m)^(usage|Usage): /#) { answer.stderr = "wrong arguments" }
        return answer
    }

    @Test(arguments: calls) func `A command answers a call of the pytest suite as its tool did`(call: Call) throws {
        let files = (call.after ?? [:]).compactMapValues { file in if case .text(let text)? = file { text } else { nil } }
        var stdout = call.stdout ?? ""
        // Without `--checked-at` a record has the day of the run, which was another one when the answers were recorded.
        if call.tool == "proofread-to-verification.py", !call.arguments.contains(where: { $0.hasPrefix("--checked-at") }) {
            stdout = stdout.replacing(#/"checked_at": "2027-01-01"/#, with: "\"checked_at\": \"\(ProofreadRecordsOptions.today())\"")
        }
        let recorded = Answer(exit: call.exit, stdout: stdout, stderr: call.stderr ?? "", files: files), now = try Self.answer(call)
        #expect(Self.compared(now, of: call.tool) == Self.compared(recorded, of: call.tool))
    }

    /// The examples of the specifications that these calls are the test of. The list stands here so that a call
    /// which is lost from the file is noticed.
    static let examples = """
        // spec-example: location-refresh / \\nolinkurl is read as \\url is
        // spec-example: location-refresh / \\string takes one token
        // spec-example: location-refresh / a $$ in verbatim text does not change the count
        // spec-example: location-refresh / a backslash at the end of a line does not keep math mode open
        // spec-example: location-refresh / a blank line the text does not contain is not crossed
        // spec-example: location-refresh / a braced \\verb argument ends at its brace
        // spec-example: location-refresh / a bracket inside braces does not end the options of \\lstinline
        // spec-example: location-refresh / a closing line that carries more text
        // spec-example: location-refresh / a closing line with a trailing comment
        // spec-example: location-refresh / a comment before a blank line is not skipped
        // spec-example: location-refresh / a comment between a control word and its argument is skipped
        // spec-example: location-refresh / a comment in a text box is a comment
        // spec-example: location-refresh / a comment that mentions the delimiter does not block
        // spec-example: location-refresh / a delimiter after \\string is not one
        // spec-example: location-refresh / a delimiter in a \\verb argument does not start a verbatim block
        // spec-example: location-refresh / a delimiter inside a comment is not taken
        // spec-example: location-refresh / a delimiter inside a text box is live
        // spec-example: location-refresh / a delimiter line with a trailing comment keeps its side
        // spec-example: location-refresh / a delimiter that closes other text is not taken
        // spec-example: location-refresh / a delimiter that is not there is not looked for elsewhere
        // spec-example: location-refresh / a difference that the normalization ignores
        // spec-example: location-refresh / a difference within the printed text is refused
        // spec-example: location-refresh / a display that ends in two silent lines
        // spec-example: location-refresh / a dollar after \\string does not change the count
        // spec-example: location-refresh / a line break with an optional argument is not a delimiter
        // spec-example: location-refresh / a line end after \\string still counts toward a blank line
        // spec-example: location-refresh / a line that is not of the text is not covered
        // spec-example: location-refresh / a lone $$ keeps its role
        // spec-example: location-refresh / a neighbouring display delimiter is not taken
        // spec-example: location-refresh / a paragraph is not widened into the next one
        // spec-example: location-refresh / a percent sign after a literal command is a character
        // spec-example: location-refresh / a percent sign in a URL is not a comment
        // spec-example: location-refresh / a proposition that starts partway through a line
        // spec-example: location-refresh / a repeated closing line does not cut the span short
        // spec-example: location-refresh / a second display on the closing line does not block
        // spec-example: location-refresh / adjacent inline formulas are not a display delimiter
        // spec-example: location-refresh / an empty line after \\string is its token
        // spec-example: location-refresh / an optional argument of \\lstinline is not its delimiter
        // spec-example: location-refresh / formulas in any text box do not close a display
        // spec-example: location-refresh / literal text of other commands and one-line environments does not change the count
        // spec-example: location-refresh / of several places the nearest that holds the whole text is taken
        // spec-example: location-refresh / other closing lines are kept
        // spec-example: location-refresh / text without the delimiter lines keeps its span
        // spec-example: location-refresh / the closing delimiter line is kept
        // spec-example: location-refresh / the mode in a text box and the mode around it
        // spec-example: location-refresh / the opening delimiter line is kept
        // spec-example: location-refresh / the text differs from the manuscript only in what is not printed
        // spec-example: location-refresh / the tokens of \\let are not carried out
        // spec-example: location-refresh / two inline formulas in a text box do not close a display
        // spec-example: manuscript-audit / a file that is not UTF-8 stops the code pass
        // spec-example: manuscript-audit / a script in the encoding it declares is read
        // spec-example: manuscript-audit / the code pass knows every entry type
        // spec-example: multifile-manuscript-support / a current snapshot gives no warning
        // spec-example: multifile-manuscript-support / a multi-file ledger without the key stays quiet
        // spec-example: multifile-manuscript-support / a single-file ledger with leftover parts is warned
        // spec-example: multifile-manuscript-support / a single-file ledger without the key stays quiet
        // spec-example: multifile-manuscript-support / a stale snapshot is reported and not rewritten
        // spec-example: multifile-manuscript-support / backward-compatible unprefixed location
        // spec-example: multifile-manuscript-support / strict fails on a stale snapshot
        // spec-example: tschema-check / a path with a NUL character
        // spec-example: verification-records / a date the converter refuses
        // spec-example: verification-records / a line not walked yet that carries a note
        // spec-example: verification-records / a line that is no object, read by another script
        // spec-example: verification-records / an entry of the old single-file ledger that is no object
        // spec-example: verification-records / dates and ledger lines the validator refuses
        // spec-example: verification-records / marks that are no mark
        """

    @Test func `Each example that the pytest suite tested has its calls`() {
        #expect(Dictionary(grouping: Self.calls, by: \.tool).mapValues(\.count) == [
            "refresh-prop-locations.py": 336, "validate-propositions.py": 128, "validate-structure.py": 114, "check-extraction-coverage.py": 61,
            "structure-state.py": 45, "validate-tschema.py": 45, "structure-links.py": 36, "structure-metrics.py": 23, "validate-verification.py": 19,
            "audit-code-manuscript.py": 18, "structure-explain.py": 17, "proofread-to-verification.py": 17,
        ])
        let named = Set(Self.calls.flatMap { $0.examples ?? [] })
        for example in Self.examples.feedLines { #expect(named.contains(example.replacing("// spec-example: ", with: "")), "\(example)") }
    }
}
