import Foundation
import Testing
@testable import PropositionsKit

/// `propositions extract range` and `extract merge`, which do what two Python blocks of the skill
/// prop-extract do (issue 328).
struct ExtractionStepsTests {
    private static func row(_ id: String, _ location: String?, _ more: String = "") -> String {
        "{\"id\": \"\(id)\"" + (location.map { ", \"location\": \"\($0)\"" } ?? "") + ", \"text\": \"Text of \(id) é, which is longer than the sixty characters that are shown.\"\(more)}"
    }

    private static let manuscript = ["m/main.tex": lines(5, [2: "\\input{parts/a} \\input{b.tex} % \\input{no}", 4: "a \\% \\include{ c }"]), "m/parts/a.tex": lines(4, [3: "\\input{parts/deep}"]),
                                     "m/b.tex": "one\ntwo", "m/c.tex": lines(3), "m/parts/deep.tex": lines(2), "other.tex": lines(9)]

    private static let files = ["m/main.tex", "m/parts/a.tex", "m/b.tex", "m/c.tex", "m/parts/deep.tex"]

    private static let ledger = ["// head", row("p1", "main.tex:L1"), row("p2", "parts/a.tex:L1-L2"), "", row("gone", "parts/a.tex:L2", ", \"retired\": {}"), row("p3", "./parts/../parts/deep.tex:L2"), row("p4", "b.tex:L1"),
                                 row("p5", "L3-L4"), row("none", nil), row("far", "main.tex:L99"), row("out", "../other.tex:L1"), row("p6", "c.tex:L2-L3"), row("p7", " main.tex:L5 ")]

    private static func text(_ rows: [String]) -> String { rows.map { $0 + "\n" }.joined() }

    // MARK: - Is the range free

    private static func range(_ name: String, _ ledger: String, _ file: String, _ a: Int, _ b: Int, main: String = "m/main.tex") -> PortedTool.Case {
        .init(name, manuscript.merging(["l/main.jsonl": ledger]) { $1 }, python: ["l/main.jsonl", file, main, "\(a)", "\(b)", PortedTool.scripts],
              swift: ["extract", "range", "--jsonl", "l/main.jsonl", "--tex", file, "--lines", "\(a)-\(b)"] + (file == main ? [] : ["--main", main]))
    }

    // spec-example: proposition-extraction / the block and the command list the same propositions
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The block and the command list the same propositions`() throws {
        let ledger = Self.text(Self.ledger)
        var cases = [Self.range("an empty ledger", "", "m/main.tex", 1, 5), Self.range("no text, and an id that is a number", "{\"id\": 5, \"location\": \"L1\"}\r\n{\"id\": null, \"location\": \"L1\", \"text\": \"\"}", "m/main.tex", 1, 1),
                     Self.range("a file outside the manuscript", ledger, "other.tex", 1, 9), Self.range("another spelling of the file", ledger, "./m/parts/../b.tex", 1, 2)]
        for file in Self.files {
            let count = LatexLine.splitLines(Self.manuscript[file]!).count
            for a in 1...count { for b in a...count { cases.append(Self.range("\(file) \(a)-\(b)", ledger, file, a, b)) } }
        }
        let block = try PortedTool.Block(skill: "prop-extract", mark: "range is free")
        let outcomes = try PortedTool(program: block.url.path).outcomes(cases)
        for (name, python, swift) in outcomes { #expect(swift == python, "\(name)") }
        #expect(Set(outcomes.map(\.python.exit)) == [0])
        #expect(outcomes.contains { $0.python.stdout == "range is free\n" } && outcomes.contains { $0.python.stdout.contains("p3  ./parts/../parts/deep.tex:L2  Text of p3 é") })
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test func `What the range command refuses`() throws {
        let box = try Manuscript(Self.manuscript.merging(["l/main.jsonl": "{}\n{oops\n", "l/id.jsonl": "{\"location\": \"L1\"}", "l/number.jsonl": "{\"id\": \"a\", \"location\": 5}", "l/list.jsonl": "[1]"]) { $1 })
        func run(_ ledger: String, _ file: String = "m/main.tex", _ lines: String = "1-2") -> CommandResult {
            PropositionsCLI.run(["extract", "range", "--jsonl", ledger, "--tex", file, "--lines", lines], workingDirectory: box.root)
        }
        for (result, message) in [
            (run("l/main.jsonl"), "error: l/main.jsonl line 2: invalid JSON"), (run("l/id.jsonl"), "error: l/id.jsonl line 1: it has no id"),
            (run("l/number.jsonl"), "error: l/number.jsonl line 1: `location` is not a string"), (run("l/list.jsonl"), "error: l/list.jsonl line 1: not a JSON object"),
            (run("l/no.jsonl"), "error: file not found: l/no.jsonl"), (run("l/id.jsonl", "m/main.tex", "4-6"), "error: invalid --lines '4-6': the file has 5 lines"),
            (run("l/id.jsonl", "m/main.tex", "5-4"), "error: invalid --lines '5-4': the range runs backwards"),
            (run("l/id.jsonl", "m/no.tex"), "error: file not found: m/no.tex"),
        ] { #expect(result == CommandResult(stderr: [message], exitCode: 2)) }
    }

    // MARK: - The copy with the new propositions

    private static let new = row("n1", "b.tex:L1") + "\n" + row("n2", "b.tex:L2")

    private static func merge(_ name: String, _ ledger: String, _ new: String, _ file: String, _ line: Int, more: [String: String] = [:]) -> PortedTool.Case {
        .init(name, manuscript.merging(["l/main.jsonl": ledger, "s/new.jsonl": new]) { $1 }.merging(more) { $1 },
              python: ["l/main.jsonl", "s/new.jsonl", "s/merged.jsonl", file, "m/main.tex", "\(line)", PortedTool.scripts],
              swift: ["extract", "merge", "--jsonl", "l/main.jsonl", "--new", "s/new.jsonl", "--out", "s/merged.jsonl", "--tex", file, "--line", "\(line)", "--main", "m/main.tex"])
    }

    // spec-example: proposition-extraction / the block and the command write the same copy
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The block and the command write the same copy`() throws {
        let ledger = Self.text(Self.ledger)
        var cases = [Self.merge("an empty ledger", "", Self.new, "m/b.tex", 1), Self.merge("no new proposition", ledger, "", "m/b.tex", 1), Self.merge("a copy that is there", ledger, Self.new + "\n", "m/b.tex", 1, more: ["s/merged.jsonl": "old"]),
                     Self.merge("carriage returns", ledger.replacingOccurrences(of: "\n", with: "\r\n"), Self.new + "\r\n", "./m//b.tex", 2)]
        for file in Self.files { for line in 1...LatexLine.splitLines(Self.manuscript[file]!).count { cases.append(Self.merge("\(file) \(line)", ledger, Self.new, file, line)) } }
        // The place is that of the first later proposition, whatever the order of the ledger.
        cases.append(Self.merge("a ledger out of order", Self.text(Self.ledger.reversed()), Self.new, "m/b.tex", 1))
        let block = try PortedTool.Block(skill: "prop-extract", mark: "insert before ledger line")
        let outcomes = try PortedTool(program: block.url.path).outcomes(cases)
        for (name, python, swift) in outcomes { #expect(swift == python, "\(name)") }
        #expect(Set(outcomes.map(\.python.exit)) == [0])
        #expect(Set(outcomes.map(\.python.stdout)).count > 5, "the places differ")
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `A ledger whose last line has no line end`() throws {
        let block = try PortedTool.Block(skill: "prop-extract", mark: "insert before ledger line")
        let last = Self.row("p1", "main.tex:L1")
        let (_, python, swift) = try PortedTool(program: block.url.path).outcomes([Self.merge("no line end", last, Self.new, "m/b.tex", 1)])[0]
        #expect(python.files["s/merged.jsonl"] == last + Self.new + "\n", "two propositions on one line")
        #expect(swift.files["s/merged.jsonl"] == last + "\n" + Self.new + "\n")
        #expect(swift.stdout == "insert before ledger line 2 of 1\n")
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The command reads the input tree as the other commands do`() throws {
        let block = try PortedTool.Block(skill: "prop-extract", mark: "insert before ledger line")
        let ledger = Self.row("p2", "main.tex:L2") + "\n" + Self.row("p4", "main.tex:L4") + "\n"
        func places(_ main: String) throws -> (python: PortedTool.Outcome, swift: PortedTool.Outcome) {
            let (_, python, swift) = try PortedTool(program: block.url.path).outcomes([Self.merge("", ledger, Self.new, "m/b.tex", 1, more: ["m/main.tex": main])])[0]
            return (python, swift)
        }
        // A file that is included twice stands where it is first included.
        let twice = try places(lines(4, [1: "\\input{b}", 3: "\\input{b}"]))
        #expect(twice.python.stdout == "insert before ledger line 2 of 2\n" && twice.swift.stdout == "insert before ledger line 1 of 2\n")
        // An \input that is quoted includes nothing.
        let quoted = try places(lines(4, [3: "\\verb|\\input{b}|"]))
        #expect(quoted.python.exit == 0 && quoted.swift.stderr == "error: m/b.tex is not a file of the manuscript m/main.tex\n")
        // One that is not there.
        let missing = try places(lines(4, [1: "\\input{b}", 3: "\\input{no}"]))
        #expect(missing.python.exit == 0 && missing.swift.stderr == "error: \\input target not found: no.tex (referenced at main.tex:3)\n")
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test func `What the merge command refuses`() throws {
        let box = try Manuscript(Self.manuscript.merging(["l/main.jsonl": Self.text(Self.ledger), "s/new.jsonl": Self.new, "bad.tex": "\\input{gone}\n"]) { $1 })
        func run(_ out: String = "s/out.jsonl", _ file: String = "m/b.tex", _ line: Int = 1, main: String = "m/main.tex") -> CommandResult {
            PropositionsCLI.run(["extract", "merge", "--jsonl", "l/main.jsonl", "--new", "s/new.jsonl", "--out", out, "--tex", file, "--line", "\(line)", "--main", main], workingDirectory: box.root)
        }
        for (result, message) in [
            (run("l/../l/main.jsonl"), "error: --out names a file that the command reads: l/../l/main.jsonl"), (run("m/c.tex"), "error: --out names a file that the command reads: m/c.tex"),
            (run("s/out.jsonl", "other.tex"), "error: other.tex is not a file of the manuscript m/main.tex"), (run("s/out.jsonl", "m/b.tex", 3), "error: m/b.tex has 2 lines, and --line is 3"),
            (run("s/out.jsonl", "m/b.tex", 0), "error: m/b.tex has 2 lines, and --line is 0"), (run("no/out.jsonl"), "error: cannot write no/out.jsonl: No such file or directory"),
            (run("s/out.jsonl", "bad.tex", main: "bad.tex"), "error: \\input target not found: gone.tex (referenced at bad.tex:1)"),
        ] { #expect(result == CommandResult(stderr: [message], exitCode: 2)) }
        #expect(PythonFiles.kind(box.root.path + "/s/out.jsonl") == nil)
        #expect(run().exitCode == 0)
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test func `The copy is never written over a file that the command reads`() throws {
        let files = Self.manuscript.merging(["l/main.jsonl": Self.text(Self.ledger), "s/new.jsonl": Self.new, "s/old.jsonl": "old\n"]) { $1 }
        let box = try Manuscript(files), manager = FileManager.default, root = box.root.path
        try manager.linkItem(atPath: root + "/l/main.jsonl", toPath: root + "/s/hard.jsonl")
        try manager.createSymbolicLink(atPath: root + "/s/soft.jsonl", withDestinationPath: "../l/main.jsonl")
        try manager.createSymbolicLink(atPath: root + "/s/old-link.jsonl", withDestinationPath: "old.jsonl")
        try manager.createSymbolicLink(atPath: root + "/s/none-link.jsonl", withDestinationPath: "none.jsonl")
        let before = try PortedTool.files(below: box.root)
        func run(_ out: String) -> CommandResult {
            PropositionsCLI.run(["extract", "merge", "--jsonl", "l/main.jsonl", "--new", "s/new.jsonl", "--out", out, "--tex", "m/b.tex", "--line", "1", "--main", "m/main.tex"], workingDirectory: box.root)
        }
        // On a volume that tells letter case apart, the other spelling is another file.
        let ignoresCase = manager.fileExists(atPath: root + "/L/Main.jsonl")
        for out in ["s/hard.jsonl", "s/soft.jsonl"] + (ignoresCase ? ["l/Main.jsonl", "S/NEW.jsonl", "M/B.tex"] : []) {
            #expect(run(out) == CommandResult(stderr: ["error: --out names a file that the command reads: \(out)"], exitCode: 2))
        }
        for out in ["s/old-link.jsonl", "s/none-link.jsonl"] {
            #expect(run(out) == CommandResult(stderr: ["error: cannot write \(out): it is a symbolic link"], exitCode: 2))
        }
        #expect(try PortedTool.files(below: box.root) == before)

        // A file that is there is replaced and keeps its permissions, and nothing else is left beside it.
        try manager.setAttributes([.posixPermissions: 0o640], ofItemAtPath: root + "/s/old.jsonl")
        #expect(run("s/old.jsonl").exitCode == 0)
        #expect(try manager.attributesOfItem(atPath: root + "/s/old.jsonl")[.posixPermissions] as? Int == 0o640)
        #expect(Set(try manager.subpathsOfDirectory(atPath: root + "/s")) == ["new.jsonl", "hard.jsonl", "soft.jsonl", "old-link.jsonl", "none-link.jsonl", "old.jsonl"])
    }

    // spec-example: proposition-extraction / where the blocks and the commands differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Names of a file in the ledger that the two read differently`() throws {
        let block = try PortedTool.Block(skill: "prop-extract", mark: "insert before ledger line"), tool = PortedTool(program: block.url.path)
        func places(_ ledger: [String], _ file: String, more: [String: String], setup: (URL) throws -> Void = { _ in }) throws -> [String] {
            let item = Self.merge("", Self.text(ledger), Self.new, file, 1, more: more)
            let (_, python, swift) = try tool.outcomes([item], setup: setup)[0]
            return [python, swift].map { $0.exit == 0 ? $0.stdout : "\($0.exit)" }
        }
        // U+2028 inside a text is text; the block ends the line there and stops with an error of its own.
        let separator = Self.row("p1", "main.tex:L1", ", \"note\": \"a\u{2028}b\"")
        #expect(try places([separator, Self.row("p5", "main.tex:L5")], "m/b.tex", more: [:]) == ["1", "insert before ledger line 2 of 2\n"])
        // An accented letter in one character and in two.
        #expect(try places([Self.row("p1", "e\u{301}.tex:L2")], "m/é.tex", more: ["m/main.tex": "\\input{é}\n", "m/é.tex": "a\nb\n"])
            == ["insert before ledger line 2 of 1\n", "insert before ledger line 1 of 1\n"])
        // A file that stands outside the directory of the main file, and is included through a link.
        #expect(try places([Self.row("p1", "link/c.tex:L2")], "m/link/c.tex", more: ["m/main.tex": "\\input{link/c}\n", "shared/c.tex": "a\nb\n"]) { root in
            try FileManager.default.createDirectory(atPath: root.path + "/m", withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(atPath: root.path + "/m/link", withDestinationPath: "../shared")
        } == ["insert before ledger line 1 of 1\n", "insert before ledger line 2 of 1\n"])
        // A file that is included four levels down: the other commands refuse the manuscript.
        let deep = ["m/main.tex": "\\input{1}\n", "m/1.tex": "\\input{2}\n", "m/2.tex": "\\input{3}\n", "m/3.tex": "\\input{4}\n", "m/4.tex": "a\nb\n"]
        #expect(try places([Self.row("p1", "4.tex:L2")], "m/main.tex", more: deep) == ["insert before ledger line 2 of 1\n", "2"])
    }
}
