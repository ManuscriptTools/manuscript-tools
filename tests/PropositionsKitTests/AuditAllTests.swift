import Foundation
import Testing
@testable import PropositionsKit

/// `propositions audit all`, the port of run-audit.sh (issue 328).
struct AuditAllTests {
    @discardableResult
    private static func run(_ program: String, _ arguments: [String], in directory: URL, environment: [String: String] = [:]) throws -> PythonToolRuns.Run {
        let process = Process(), stdout = Pipe(), errors = directory.deletingLastPathComponent().appendingPathComponent("stderr-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: errors) }
        FileManager.default.createFile(atPath: errors.path, contents: nil)
        process.executableURL = URL(fileURLWithPath: program)
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = ProcessInfo.processInfo.environment.merging(["GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"]) { $1 }.merging(environment) { $1 }
        process.standardOutput = stdout
        process.standardError = try FileHandle(forWritingTo: errors)
        try process.run()
        let printed = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return PythonToolRuns.Run(stdout: String(decoding: printed, as: UTF8.self), stderr: try String(contentsOf: errors, encoding: .utf8), exit: process.terminationStatus)
    }

    @discardableResult
    private static func git(_ arguments: [String], in directory: URL) throws -> String {
        let run = try run("/usr/bin/env", ["git", "-c", "user.name=t", "-c", "user.email=t@example.test", "-c", "commit.gpgsign=false"] + arguments, in: directory)
        try #require(run.exit == 0, "git \(arguments): \(run.stderr)")
        return run.stdout.trimmingCharacters(in: .newlines)
    }

    /// A program that stands for the command-line tool in run-audit.sh: it prints what the commands of this
    /// build print, so that no built binary is needed.
    private static func commandLineTool(for root: String, in directory: URL, at place: URL) throws -> String {
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        var script = "#!/bin/sh\n[ \"$1\" = --version ] && { echo \(PropositionsVersion.current); exit 0; }\n"
        for kind in ["symbols", "citations"] {
            let result = PropositionsCLI.run(["audit", kind, "--manuscript-root", root, "--report-format", "md"], workingDirectory: directory)
            for (name, lines) in [("out", result.stdout), ("err", result.stderr)] {
                try lines.map { $0 + "\n" }.joined().write(to: place.appendingPathComponent(kind + name), atomically: true, encoding: .utf8)
            }
            script += "[ \"$2\" = \(kind) ] && { cat '\(place.path)/\(kind)out'; cat '\(place.path)/\(kind)err' >&2; exit \(result.exitCode); }\n"
        }
        let program = place.appendingPathComponent("propositions")
        try script.write(to: program, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        return program.path
    }

    /// The names of the tools, in which the two reports differ.
    private static func masked(_ text: String) -> String {
        text.replacing(#/\*\*Tool versions\*\*: .*/#, with: "**Tool versions**").replacing(#/## R4: Proposition-iso \(.*\)/#, with: "## R4: Proposition-iso")
    }

    /// Both outcomes: the script first.
    private static func outcomes(_ files: [String: String], root: String = "m", _ arguments: [String] = ["--code-root", "code"], commit: Bool = false) throws -> (script: PortedTool.Outcome, command: PortedTool.Outcome) {
        let box = try Manuscript(["tool/.keep": "", "a/code/.keep": "", "b/code/.keep": ""])
        let places = ["a", "b"].map { box.root.appendingPathComponent($0) }
        for place in places {
            for (name, text) in files {
                let url = place.appendingPathComponent(name)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try text.write(to: url, atomically: true, encoding: .utf8)
            }
        }
        if commit {
            try git(["init", "-q"], in: box.root)
            try git(["commit", "-q", "--allow-empty", "-m", "x"], in: box.root)
        }
        let tool = try commandLineTool(for: root, in: places[0], at: box.root.appendingPathComponent("tool"))
        let script = try run("/bin/bash", [PortedTool.scripts + "/run-audit.sh", root] + arguments, in: places[0], environment: ["PROPOSITIONS_CLI": tool, "PYTHON": ParityTests.interpreter!])
        let result = PythonToolRuns.Run(PropositionsCLI.run(["audit", "all", root] + arguments, workingDirectory: places[1]))
        func outcome(_ run: PythonToolRuns.Run, _ place: URL) throws -> PortedTool.Outcome {
            PortedTool.Outcome(stdout: run.stdout, stderr: run.stderr, exit: run.exit, files: try PortedTool.files(below: place))
        }
        return (try outcome(script, places[0]), try outcome(result, places[1]))
    }

    private static let ledger = """
        {"id": "0190a000-0000-7000-8000-000000000001", "text": "A claim.", "location": "main.tex:L1", "containing_block": "sec:a", "claim_type": "claim", "asserts": ["x"], "cites": [], "evidence_class": "derived"}
        {"id": "0190a000-0000-7000-8000-000000000002", "text": "Not there.", "location": "main.tex:L1", "containing_block": "sec:a", "claim_type": "claim", "asserts": ["x"], "cites": ["P9"], "evidence_class": "derived"}

        """
    private static let meta = "{\"schema_version\": \"1.9\", \"source\": {\"file\": \"main.tex\"}}"
    private static let findings = "A claim. See \\texttt{code/a.py} and \\verb|notes/b.md|, \\citep{thm:x}.\n\\cite{gone}\n"

    // spec-example: manuscript-audit / the script and the command write the same report
    @Test(.enabled(if: ParityTests.interpreter != nil), arguments: [
        ("clean, without a ledger", ["m/main.tex": "Text.\n"], Int32(0)),
        ("findings of each audit", ["m/main.tex": findings, "m/refs.bib": "@book{never, title={x}}", "m/docs/a.md": "`no_such` and `key_one`\n", "code/a.py": "unused_name = 1\n"], 1),
        ("a ledger with errors", ["m/main.tex": findings, "m/propositions/main.jsonl": ledger, "m/propositions/_meta.json": meta], 1),
        ("a ledger without errors", ["m/main.tex": "A claim.\n", "m/propositions/main.jsonl": ledger.components(separatedBy: "\n")[0] + "\n", "m/propositions/_meta.json": meta], 0),
        ("a ledger without its metadata", ["m/main.tex": "A claim.\n", "m/propositions/main.jsonl": ledger], 1),
        ("a ledger of the older layout", ["m/main.tex": "A claim.\n", "m/propositions/main.json": "{\"propositions\": []}"], 0),
        ("both layouts", ["m/main.tex": "A claim.\n", "m/propositions/main.json": "{}", "m/propositions/main.jsonl": ledger], 1),
        ("warnings of the input tree", ["m/main.tex": "\\subimport{a}{b}\nText.\n", "m/propositions/main.jsonl": ""], 0),
        ("a report of the same day", ["m/main.tex": "Text.\n", "m/docs/audit/old.md": "`not_read`\n"], 0),
    ] as [(String, [String: String], Int32)])
    func `The script and the command write the same`(name: String, files: [String: String], code: Int32) throws {
        for (root, commit) in [("m", true), ("./m//", false)] {
            let (script, command) = try Self.outcomes(files, root: root, commit: commit)
            #expect(command.masking(Self.masked) == script.masking(Self.masked), "\(name) \(root)")
            #expect(script.exit == code, "\(name)")
            let report = try #require(command.files.first { $0.key.hasPrefix("m/docs/audit/audit-") }?.value)
            #expect(report.contains("`(no git info)`") == !commit)
            #expect(report.contains("**Tool versions**: propositions audit symbols / citations / code, propositions validate ledger \(PropositionsVersion.current)\n"))
            #expect(report.contains("\n## R4: Proposition-iso (propositions validate ledger)\n"))
        }
    }

    // spec-example: manuscript-audit / the script and the command write the same report
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The script and the command stop alike`() throws {
        let main = ["m/main.tex": "Text.\n"]
        let cases: [(String, [String: String], String, [String])] = [
            ("no manuscript directory", main, "no", ["--code-root", "code"]), ("a file in its place", main, "m/main.tex", ["--code-root", "code"]), ("no name", main, "", ["--code-root", "code"]),
            ("no analysis directory", main, "m", []), ("no code directory", main, "m", ["--code-root", "no/"]), ("an empty name", main, "m", ["--code-root", ""]),
            ("no main file", ["m/x": ""], "m", ["--code-root", "code"]), ("a script that cannot be read", main.merging(["code/a.py": "# coding: nope\n"]) { $1 }, "m", ["--code-root", "code"]),
        ]
        for (name, files, root, arguments) in cases {
            let (script, command) = try Self.outcomes(files, root: root, arguments)
            #expect(command == script, "\(name)")
            #expect(script.exit == 2)
        }
        for arguments in [[], ["m", "--code-root"], ["m", "--code-root", "--x"], ["m", "--other"]] {
            let box = try Manuscript(["m/main.tex": ""])
            let script = try Self.run("/bin/bash", [PortedTool.scripts + "/run-audit.sh"] + arguments, in: box.root)
            #expect(script.exit == 2 && PropositionsCLI.run(["audit", "all"] + arguments, workingDirectory: box.root).exitCode == 2, "\(arguments)")
        }
    }

    // spec-example: manuscript-audit / where the script and the command differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The command says why the validator did not run`() throws {
        let (script, command) = try Self.outcomes(["m/main.tex": "Text.\n", "m/propositions/main.jsonl": "[1]\n"])
        let last = "error: at least one audit pass did not run or failed with rc>=2 (R1=0 R2=0 R3=0 R4=2)\n"
        #expect(script.stderr == last && script.exit == 2)
        #expect(command.stderr == "✗ parse error: JSONL line 1 is not a JSON object\n" + last && command.exit == 2)
        #expect(command.files == script.files, "no report")
    }

    // spec-example: manuscript-audit / where the script and the command differ
    @Test func `A report that cannot be written is said`() throws {
        let box = try Manuscript(["m/main.tex": "Text.\n", "m/docs/audit": "a file", "code/x": ""])
        let result = PropositionsCLI.run(["audit", "all", "m", "--code-root", "code"], workingDirectory: box.root)
        #expect(result == CommandResult(stderr: ["error: cannot make the directory m/docs/audit"], exitCode: 2))
    }

    // spec-example: manuscript-audit / the commit in the report
    @Test func `The commit is the one that git names`() throws {
        let box = try Manuscript(["r/m/main.tex": "", "free/x": ""])
        let root = box.root.appendingPathComponent("r"), manuscript = root.path + "/m"
        #expect(AuditAll.commit(of: box.root.path + "/free") == nil, "in no repository")
        try Self.git(["init", "-q", "-b", "main"], in: root)
        #expect(AuditAll.commit(of: manuscript) == nil, "before the first commit")
        func commit(_ message: String) throws -> String {
            try Self.git(["commit", "-q", "--allow-empty", "-m", message], in: root)
            return try Self.git(["rev-parse", "HEAD"], in: root)
        }
        let first = try commit("one")
        #expect(AuditAll.commit(of: manuscript) == first)
        try Self.git(["pack-refs", "--all"], in: root)
        #expect(AuditAll.commit(of: root.path) == first, "packed")
        try Self.git(["switch", "-q", "-c", "a/b"], in: root)
        let second = try commit("two")
        #expect(AuditAll.commit(of: manuscript) == second, "a branch with a slash")
        try Self.git(["worktree", "add", "-q", "../tree", "main"], in: root)
        #expect(AuditAll.commit(of: box.root.path + "/tree") == first, "a work tree that was added")
        try Self.git(["switch", "-q", "--detach", first], in: root)
        #expect(AuditAll.commit(of: manuscript) == first, "no branch")
    }
}
