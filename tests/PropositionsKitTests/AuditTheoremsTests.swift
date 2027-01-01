import Foundation
import Testing
@testable import PropositionsKit

/// `propositions audit theorems`, the port of audit-theorem-boundaries.py (issue 328).
struct AuditTheoremsTests {
    private static let tool = PortedTool(script: "audit-theorem-boundaries.py")

    private static func item(_ name: String, _ tex: String, _ arguments: [String] = [], ledger: [String] = []) -> PortedTool.Case {
        let all = ["main.tex"] + arguments
        return .init(name, ["main.tex": tex, "l.jsonl": ledger.map { $0 + "\n" }.joined()], python: all, swift: ["audit", "theorems"] + all)
    }

    private static let plain = """
        \\begin{theorem}\\label{thm:a}
        text
        \\end{theorem}
        \\begin{proof}[Proof of Theorem~\\ref{thm:a}, by Lemma~\\ref{lem:b}]
        \\end{proof}
          \\begin{lemma}

        \\label{lem:b}
        \\end{lemma}
        \\begin{proof}
        \\begin{remark}
        \\end{remark}
        \\end{proof}
        \\begin{corollary}
        \\begin{corollary} \\label{cor:é𝛼"\\}
        \\end{corollary}
        \\end{theorem}
        \\begin{definition}

        """

    private static let declared = "%\\newtheorem{gone}{Gone}\n\\newtheorem{ass}[theorem]{Assumption}\\newtheorem*{ dfn }{D}\n\\begin{ass}\n\\end{ass}\n\\begin{gone}\n\\end{gone}\n"
        + "\\begin{dfn}\n\\end{dfn}\n\\begin{theorem}\n\\end{theorem}\n\\begin{proof}\n\\end{proof}\n"

    private static func row(_ block: String, _ location: String, id: String = "\"p\"") -> String { "{\"id\": \(id), \"containing_block\": \(block), \"location\": \(location)}" }

    // spec-example: manuscript-audit / the two versions of the theorem audit print the same
    @Test func `The two versions print the same`() throws {
        let ledger = [
            Self.row("\"thm:a\"", "\"main.tex:L1-L3\""), Self.row("\"theorem:thm:a/proof\"", "\"main.tex:L4-L5\""), Self.row("\"thm:a\"", "\"main.tex:L2-L4\""),
            Self.row("\"lem:b\"", "\"see main.tex:L٧ and main.tex:L1\"", id: "5"), Self.row("\"lemma:lem:b\"", "\"main.tex:L10-Lx\"", id: "null"), Self.row("\"cor:é𝛼\\\"\\\\\"", "\"main.tex:L1\"", id: "\"é\""),
            Self.row("\"thm:a\"", "\"L2\""), Self.row("\"thm:a\"", "\"main.tex:L0\""), Self.row("\"thm:a\"", "\"main.tex:L3-L1\""), Self.row("\"thm:a\"", "\"xmain.tex:L9main.tex:L1\""),
            Self.row("\"sec:x\"", "\"main.tex:L1\""), Self.row("\"\"", "5"), Self.row("\"thm:a\"", "[]"), Self.row("\"sec:x\"", "5"), "{}", "", "  ", "// comment", "{broken", "\u{A0}" + Self.row("\"thm:a\"", "\"main.tex:L9\""),
            "{\"containing_block\": \"thm:a\", \"location\": \"main.tex:L99999\"}",
        ]
        let compared = ["--jsonl", "l.jsonl"]
        var cases = [("plain", Self.plain), ("declared names", Self.declared), ("nothing", ""), ("no environment", "text\n"), ("labels of nothing", "\\begin{theorem}\\label{}\n\\end{theorem}\n\\begin{lemma}\n\\label{}\\label{lem:b}\n\\end{lemma}\n\\begin{proof}[\\ref{} and \\ref{lem:b}]\n\\end{proof}\n"), ("only proofs declared", "\\newtheorem{proof}{P}\n\\begin{lemma}\n\\end{lemma}\n"),
                     ("line ends of three kinds", Self.plain.replacingOccurrences(of: "\n", with: "\r\n") + "\\begin{remark}\r\\end{remark}\u{0C}\\begin{remark}\u{2028}\\end{remark}"),
                     ("a byte-order mark", "\u{FEFF}" + Self.plain)].flatMap { name, tex in
            [[], ["--format", "text"], ["--format", "md"], ["--format", "json"], compared].map { Self.item("\(name) \($0)", tex, $0, ledger: ledger) }
        }
        cases += [
            Self.item("no mismatch", Self.plain, compared, ledger: [ledger[0], ledger[1]]),
            Self.item("an empty ledger", Self.plain, compared),
            Self.item("no ledger", Self.plain, ["--jsonl", "./no//such.jsonl"]),
            .init("no file", [:], python: ["no/./main.tex"], swift: ["audit", "theorems", "no/./main.tex"]),
        ]
        try Self.tool.expectSame(cases, codes: [0, 1, 2])
    }

    // spec-example: manuscript-audit / the two versions of the theorem audit print the same
    @Test func `The two versions print the same for generated files and the fixtures`() throws {
        var dice = PythonToolRuns.Dice(state: 98)
        let types = ["theorem", "lemma", "proof", "ass", "remark*", "equation"], labels = ["thm:a", "lem:b", "a/b", "é"]
        var cases = (0..<100).map { index in
            let tex = (0..<dice.number(0...25)).map { _ in
                dice.one(of: ["\\begin{\(dice.one(of: types))}", "\\end{\(dice.one(of: types))}", "\\end{\(dice.one(of: types))}", "\\label{\(dice.one(of: labels))}", "text", "",
                              "\\begin{proof}[Proof of~\\ref{\(dice.one(of: labels))}]", "  \\begin{theorem}\\label{\(dice.one(of: labels))}", dice.hits(4) ? "\\newtheorem{ass}{A}" : "% \\newtheorem{ass}{A}"])
            }.joined(separator: "\n")
            let ledger = (0..<8).map { _ in
                let first = dice.number(0...25), block = dice.one(of: ["", "theorem:", "proof:", "ass:"]) + dice.one(of: labels) + dice.one(of: ["", "/proof"])
                return Self.row("\"\(block)\"", "\"main.tex:L\(first)\(dice.hits(2) ? "-L\(first + dice.number(-1...6))" : "")\"")
            }
            return Self.item("\(index): \(tex)", tex, dice.one(of: [["--format", "json"], ["--format=md"], [], ["--jsonl", "l.jsonl"], ["--jsonl", "l.jsonl"]]), ledger: ledger)
        }
        for name in ["duplicate_id", "missing_cite", "conditional_60_path_c", "rollback_60", "rollback_60_real"] {
            func text(_ end: String) throws -> String { try String(contentsOf: repositoryRoot.appendingPathComponent("tests/fixtures/_smoke_tests/\(name).\(end)"), encoding: .utf8) }
            cases.append(Self.item(name, try text("tex"), ["--jsonl", "l.jsonl"], ledger: [try text("jsonl")]))
            cases.append(Self.item(name, try text("tex"), ["--format", "json"]))
        }
        try Self.tool.expectSame(cases, codes: [0, 1])
    }

    // spec-example: manuscript-audit / where the two versions of the theorem audit differ
    @Test func `Where Python stops with an error of its own, the command says what is wrong`() throws {
        var bytes = Self.item("not UTF-8", "")
        bytes.files["main.tex"] = Data([0xE9, 0x0A])
        let compared = ["--jsonl", "l.jsonl"], tex = "\\begin{theorem}\\label{thm:a}\n\\end{theorem}\n\\begin{lemma}\n"
        let warning = "WARN: parse_envs() — unmatched \\begin{lemma} at line 3 (no matching \\end)\n"
        let cases: [(PortedTool.Case, String)] = [
            (bytes, "error: cannot read main.tex: 'utf-8' codec can't decode byte 0xe9 in position 0: invalid continuation byte\n"),
            (Self.item("a row that is a list", tex, compared, ledger: ["[1]"]), warning + "error: line 1 of l.jsonl: not a JSON object\n"),
            (Self.item("a block that is a number", tex, compared, ledger: ["{}", Self.row("5", "\"main.tex:L1\"")]), warning + "error: line 2 of l.jsonl: `containing_block` is not a string\n"),
            (Self.item("a location that is a number", tex, compared, ledger: [Self.row("\"thm:a\"", "5")]), warning + "error: line 1 of l.jsonl: `location` is not a string\n"),
        ]
        for ((name, python, swift), (_, message)) in zip(try Self.tool.outcomes(cases.map(\.0)), cases) {
            #expect(python.stderr.hasSuffix(PortedTool.traceback) && python.exit == 1, "\(name)")
            #expect(swift.stdout.isEmpty && swift.stderr == message && swift.exit == 2, "\(name)")
        }
        let box = try Manuscript(["main.tex": tex, "l.jsonl": "{\"containing_block\": \"thm:a\", \"location\": \"main.tex:L9\", \"x\": NaN}\n"])
        #expect(PropositionsCLI.run(["audit", "theorems", "main.tex"] + compared, workingDirectory: box.root).stdout.last
            == "  [summary] total=0 checked=0 skipped_no_cb_or_loc=0 skipped_unresolvable_cb=0 mismatches=0")
    }

    @Test func `A format that is not one of the three is a wrong argument`() {
        #expect(PropositionsCLI.run(["audit", "theorems", "main.tex", "--format", "xml"], workingDirectory: repositoryRoot).exitCode == 2)
        #expect(PropositionsCLI.run(["audit", "theorems"], workingDirectory: repositoryRoot).exitCode == 2)
    }
}
