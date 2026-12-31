import Foundation
import Testing
@testable import PropositionsKit

/// The specification `symbol-order` (issue 55).
struct SymbolOrderTests {
    static func row(_ id: String, uses: String? = nil, introduces: String? = nil, text: String = "A sentence.", retired: String? = nil) -> String {
        var members = [#""id": "\#(id)""#, #""location": "L\#(id.dropFirst())""#, #""text": "\#(text)""#]
        if let uses { members.append(#""mathematical_objects": \#(uses)"#) }
        if let introduces { members.append(#""introduces": \#(introduces)"#) }
        if let retired { members.append(#""retired": \#(retired)"#) }
        return "{" + members.joined(separator: ", ") + "}"
    }

    static let gone = #"{"since": "2026-12-01", "mechanism": "removed", "match": "exact", "reason": "cut"}"#

    /// The output, and the lists of the rule in the report.
    func run(_ rows: [String], structure: String? = nil, _ arguments: [String] = []) throws -> (result: CommandResult, rule: JSONValue) {
        var files = ["manuscript/propositions/main.jsonl": rows.joined(separator: "\n") + "\n"]
        files["manuscript/propositions/structure.json"] = structure
        let manuscript = try Manuscript(files)
        let result = PropositionsCLI.run(["symbol-order", "--report", "r.json"] + arguments, workingDirectory: manuscript.root)
        let report = try JSONValue.parse(String(contentsOf: manuscript.root.appendingPathComponent("r.json"), encoding: .utf8))
        return (result, try #require(report["rules"]?.array?.first))
    }

    static func list(_ rule: JSONValue, _ key: String) -> [String] { (rule[key]?.array ?? []).compactMap { $0.string ?? $0["unit"]?.string } }

    // spec-example: symbol-order / symbols that are and are not introduced in time
    @Test func `A symbol is reported once, at its first use, with the proposition that introduces it later`() throws {
        let (result, rule) = try run([
            Self.row("p1", uses: #"["x"]"#, introduces: #"["x"]"#),
            Self.row("p2", uses: #"["x", "f", "g"]"#),
            Self.row("p3", uses: #"["f", "g", "h"]"#, introduces: #"["f"]"#),
            Self.row("p4", uses: "[]"),
        ])
        #expect(result == CommandResult(stdout: [
            "WARN order:symbols: p2 (L2) uses f, which p3 (L3) introduces later",
            "WARN order:symbols: p2 (L2) is the first to use g, and no proposition introduces it",
            "WARN order:symbols: p3 (L3) is the first to use h, and no proposition introduces it",
            "symbol-order: 3 warning(s); 3 proposition(s) checked, 0 not checked",
        ], exitCode: 0))
        #expect(Self.list(rule, "examined") == ["p1", "p2", "p3"] && Self.list(rule, "nothing_to_compare") == ["p4"])
        #expect(Self.list(rule, "findings") == ["p2", "p2", "p3"])
        #expect(rule["findings"]?.array?.first?["severity"]?.string == "warning")
    }

    // spec-example: symbol-order / propositions that are left out
    @Test func `What is retired or stands in the abstract introduces nothing, and what cannot be read is said`() throws {
        let structure = #"{"structure_version": "2.0", "sections": [{"id": "a", "heading": "Abstract", "role": "abstract", "first_prop": "p1"}, {"id": "b", "heading": "Results", "role": "results", "first_prop": "p2"}]}"#
        let rows = [
            Self.row("p1", uses: #"["y"]"#, introduces: #"["y"]"#),
            Self.row("p2", uses: #"["y"]"#),
            Self.row("p3", uses: #"["z"]"#, introduces: #"["z"]"#, retired: Self.gone),
            Self.row("p4", uses: #"["z"]"#),
            Self.row("p5", text: "It costs \\\\$5."),
            Self.row("p6", text: "Let $w$ be a number."),
            Self.row("p7", uses: #""w""#),
            Self.row("p8", uses: #"["w"]"#, introduces: "[1]"),
            Self.row("p9", uses: #"["v"]"#, retired: "true"),
        ]
        let (result, rule) = try run(rows, structure: structure)
        #expect(result == CommandResult(stdout: [
            "WARN order:symbols: p2 (L2) is the first to use y, and no proposition introduces it",
            "WARN order:symbols: p4 (L4) is the first to use z, and no proposition introduces it",
            "NOT CHECKED order:symbols: p6 (L6): its text holds mathematics and it has no mathematical_objects",
            "NOT CHECKED order:symbols: p7 (L7): its mathematical_objects or introduces is not a list of names",
            "NOT CHECKED order:symbols: p8 (L8): its mathematical_objects or introduces is not a list of names",
            "NOT CHECKED order:symbols: p9 (L9): its retired block is not well formed",
            "symbol-order: 2 warning(s); 2 proposition(s) checked, 4 not checked",
        ], exitCode: 1))
        #expect(Self.list(rule, "nothing_to_compare") == ["p1", "p5"] && Self.list(rule, "skipped") == ["p3", "p6", "p7", "p8", "p9"])
        // Without the structure file the abstract is a section like the others; one that cannot be used is said.
        #expect(try run(Array(rows.prefix(2))).result.stdout == ["symbol-order: 0 warning(s); 2 proposition(s) checked, 0 not checked"])
        let bare = try run(Array(rows.prefix(2)))
        #expect(bare.rule["scope"]?.array?.first?.string?.hasPrefix("the abstract is not known") == true && !rule.has("scope"))
    }

    // spec-example: symbol-order / runs that stop
    @Test func `A ledger that cannot be used stops the run`() throws {
        for (rows, message) in [
            ([Self.row("p1"), Self.row("p1")], "error: the ledger, line 2: the id p1 is also that of line 1"),
            (["{"], "error: the ledger, line 1: not a JSON object"),
        ] {
            let (result, rule) = try run(rows)
            #expect(result == CommandResult(stderr: [message], exitCode: 2) && rule.has("not_run"))
        }
        // A structure file that is there and cannot be used: what the abstract uses would pass for introduced.
        let broken = try run([Self.row("p1")], structure: "{}"), gone = try run([Self.row("p1")], ["--structure", "gone.json"])
        #expect(broken.result == CommandResult(stderr: ["error: the structure file does not have the structure version 2.0"], exitCode: 2) && broken.rule.has("not_run"))
        #expect(gone.result == CommandResult(stderr: ["error: cannot read the structure file gone.json"], exitCode: 2) && gone.rule.has("not_run"))
        let manuscript = try Manuscript(["manuscript/propositions/main.jsonl": Self.row("p1") + "\n"])
        try FileManager.default.createSymbolicLink(at: manuscript.root.appendingPathComponent("manuscript/propositions/structure.json"),
                                                   withDestinationURL: manuscript.root.appendingPathComponent("nowhere"))
        #expect(PropositionsCLI.run(["symbol-order"], workingDirectory: manuscript.root).exitCode == 2)
    }

    /// Found by the review of #55: the other list of a proposition that is not checked introduces its symbols.
    @Test func `The list that can be read introduces its symbols although the other cannot`() throws {
        let rows = [Self.row("p1", uses: "1", introduces: #"["g"]"#), Self.row("p2", uses: #"["h"]"#, introduces: "{}"), Self.row("p3", uses: #"["g", "h"]"#)]
        #expect(try run(rows).result.stdout == [
            "NOT CHECKED order:symbols: p1 (L1): its mathematical_objects or introduces is not a list of names",
            "NOT CHECKED order:symbols: p2 (L2): its mathematical_objects or introduces is not a list of names",
            "symbol-order: 0 warning(s); 1 proposition(s) checked, 2 not checked",
        ])
    }

    @Test(arguments: [("$x$", true), (#"\(x\)"#, true), (#"\ensuremath{x}"#, true), (#"\begin{flalign}x\end{flalign}"#, true), (#"\begin{align*}x\end{align*}"#, true),
                      (#"costs \$5 or \$6"#, false), (#"\begin{itemize}"#, false), ("x", false)])
    func `Mathematics is found as LaTeX writes it`(text: String, holds: Bool) { #expect(SymbolOrder.holdsMathematics(text) == holds) }

    @Test func `Symbols are compared as they are written`() throws {
        // Two spellings of one letter are two symbols, and a control character is not printed as it is.
        let (result, _) = try run([Self.row("p1", uses: #"["é"]"#, introduces: "[\"e\u{301}\"]"), Self.row("p2", uses: #"["a\u001b"]"#)])
        #expect(result.stdout.count == 3 && result.stdout[0].contains("is the first to use é") && !result.stdout[1].contains("\u{1B}"), "\(result)")
    }
}
