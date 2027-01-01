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

    /// What the two audits that run-audit.sh takes from the command-line tool have to print, written by hand and
    /// not by this build. `ROOT` stands for the manuscript directory.
    struct Expected {
        var symbols = clean("R1 symbols")
        var citations = clean("R2 + R2-bis citations")
        var codes: (symbols: Int32, citations: Int32) = (0, 0)
        /// The same lines on standard error of both.
        var errors = ""

        static func clean(_ title: String) -> String { "# Audit (\(title)) — Clean\n\nFiles read: `ROOT/main.tex`\n\nZero findings.\n" }
    }

    /// A program that stands for the command-line tool in run-audit.sh and prints that.
    private static func commandLineTool(_ expected: Expected, root: String, at place: URL) throws -> String {
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let shown = PythonText.path(root).hasPrefix("m") && root.hasPrefix("./") ? "./m" : root
        var script = "#!/bin/sh\n[ \"$1\" = --version ] && { echo \(PropositionsVersion.current); exit 0; }\n"
        for (kind, text, code) in [("symbols", expected.symbols, expected.codes.symbols), ("citations", expected.citations, expected.codes.citations)] {
            for (name, text) in [("out", text), ("err", expected.errors)] {
                try text.replacing("ROOT", with: shown).write(to: place.appendingPathComponent(kind + name), atomically: true, encoding: .utf8)
            }
            script += "[ \"$2\" = \(kind) ] && { cat '\(place.path)/\(kind)out'; cat '\(place.path)/\(kind)err' >&2; exit \(code); }\n"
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
    private static func outcomes(_ files: [String: String], root: String = "m", _ arguments: [String] = ["--code-root", "code"], commit: Bool = false, _ expected: Expected = .init()) throws -> (script: PortedTool.Outcome, command: PortedTool.Outcome) {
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
        let tool = try commandLineTool(expected, root: root, at: box.root.appendingPathComponent("tool"))
        // The day and the commit are in the report and in its name.
        let day = Date().formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)", timeZone: .current, calendar: .init(identifier: .gregorian)))
        var variables = ["<day>": day]
        if commit { variables["<commit>"] = try git(["rev-parse", "HEAD"], in: box.root) }
        let script = try RecordedPython.run("run-audit.sh", [root] + arguments, in: places[0], variables: variables, environment: ["PROPOSITIONS_CLI": tool])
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

    /// A path outside `analysis/` and `manuscript/docs/` is suspicious, whatever command shows it.
    private static let suspicious = """
        # Audit (R1 symbols)

        Files read: `ROOT/main.tex`

        ## Suspicious (2)

        ### FSUS-1: `code/a.py`
        - **Location**: `ROOT/main.tex:1`
        - **Proposed fix**: review:可能 false positive,確認 context
        - **Context**:
        ```
        A claim. See \\texttt{code/a.py} and \\verb|notes/b.md|, \\citep{thm:x}.
        \\cite{gone}
        ```

        ### FSUS-2: `notes/b.md`
        - **Location**: `ROOT/main.tex:1`
        - **Proposed fix**: review:可能 false positive,確認 context
        - **Context**:
        ```
        A claim. See \\texttt{code/a.py} and \\verb|notes/b.md|, \\citep{thm:x}.
        \\cite{gone}
        ```


        """

    /// Both keys are cited and in no bibliography; `where` says which one was read.
    private static func missing(files: String, where place: String, unused: String) -> String {
        """
        # Audit (R2 + R2-bis citations)

        Files read: \(files)

        ## Definite (2)

        ### FDEF-1: `gone` (R2-bis)
        - **Location**: `ROOT/main.tex:2`
        - **Proposed fix**: 加 gone 條目到 bibliography,或修正 cite key typo
        - **Context**:
        ```
        \\cite*{gone} but gone not in \(place)
        ```

        ### FDEF-2: `thm:x` (R2-bis)
        - **Location**: `ROOT/main.tex:1`
        - **Proposed fix**: 加 thm:x 條目到 bibliography,或修正 cite key typo
        - **Context**:
        ```
        \\cite*{thm:x} but thm:x not in \(place)
        ```

        \(unused)
        """
    }

    private static let found = Expected(symbols: suspicious, citations: missing(files: "`ROOT/main.tex`, `ROOT/refs.bib`", where: "ROOT/refs.bib", unused: """

        ## Fyi (1)

        ### FFYI-1: `never` (R2-bis)
        - **Location**: `ROOT/refs.bib:1`
        - **Proposed fix**: 考慮刪除 never 條目,或確認是否預期但漏 cite
        - **Context**:
        ```
        @type{never, ...} in ROOT/refs.bib but never cited
        ```


        """), codes: (1, 1))
    private static let foundWithoutBibliography = Expected(symbols: suspicious, citations: missing(files: "`ROOT/main.tex`", where: "the bibliography (none was read)", unused: ""), codes: (1, 1))
    /// The same line comes from each of the two.
    private static let skippedInput = Expected(errors: "[warn] non-standard import macro skipped at main.tex:1 (\\subimport/\\subfile/\\import unsupported)\n")

    // spec-example: manuscript-audit / the script and the command write the same report
    @Test(arguments: [
        ("clean, without a ledger", ["m/main.tex": "Text.\n"], Int32(0), Expected(), "0 | 0 | 0 | 0"),
        ("findings of each audit", ["m/main.tex": findings, "m/refs.bib": "@book{never, title={x}}", "m/docs/a.md": "`no_such` and `key_one`\n", "code/a.py": "unused_name = 1\n"], 1, found, "4 | 0 | 2 | 1"),
        ("a ledger with errors", ["m/main.tex": findings, "m/propositions/main.jsonl": ledger, "m/propositions/_meta.json": meta], 1, foundWithoutBibliography, "2 | 0 | 2 | 0"),
        ("a ledger without errors", ["m/main.tex": "A claim.\n", "m/propositions/main.jsonl": ledger.components(separatedBy: "\n")[0] + "\n", "m/propositions/_meta.json": meta], 0, Expected(), "0 | 0 | 0 | 0"),
        ("a ledger without its metadata", ["m/main.tex": "A claim.\n", "m/propositions/main.jsonl": ledger], 1, Expected(), "0 | 0 | 0 | 0"),
        ("a ledger of the older layout", ["m/main.tex": "A claim.\n", "m/propositions/main.json": "{\"propositions\": []}"], 0, Expected(), "0 | 0 | 0 | 0"),
        ("both layouts", ["m/main.tex": "A claim.\n", "m/propositions/main.json": "{}", "m/propositions/main.jsonl": ledger], 1, Expected(), "0 | 0 | 0 | 0"),
        ("warnings of the input tree", ["m/main.tex": "\\subimport{a}{b}\nText.\n", "m/propositions/main.jsonl": ""], 0, skippedInput, "0 | 0 | 0 | 0"),
        ("a report of the same day", ["m/main.tex": "Text.\n", "m/docs/audit/old.md": "`not_read`\n"], 0, Expected(), "0 | 0 | 0 | 0"),
    ] as [(String, [String: String], Int32, Expected, String)])
    func `The script and the command write the same`(name: String, files: [String: String], code: Int32, expected: Expected, totals: String) throws {
        for (root, commit) in [("m", true), ("./m//", false)] {
            let (script, command) = try Self.outcomes(files, root: root, commit: commit, expected)
            #expect(command.masking(Self.masked) == script.masking(Self.masked), "\(name) \(root)")
            #expect(script.exit == code, "\(name)")
            let report = try #require(command.files.first { $0.key.hasPrefix("m/docs/audit/audit-") }?.value)
            #expect(report.contains("`(no git info)`") == !commit)
            // The totals of the table, counted by hand: definite, likely, suspicious, FYI.
            let rows = report.components(separatedBy: "\n").filter { line in ["| Definite", "| Likely", "| Suspicious", "| FYI"].contains { line.hasPrefix($0) } }
            #expect(rows.map { $0.split(separator: "|").last!.trimmingCharacters(in: .whitespaces) }.joined(separator: " | ") == totals, "\(name)")
            #expect(report.contains("**Tool versions**: propositions audit symbols / citations / code, propositions validate ledger \(PropositionsVersion.current)\n"))
            #expect(report.contains("\n## R4: Proposition-iso (propositions validate ledger)\n"))
        }
    }

    // spec-example: manuscript-audit / the script and the command write the same report
    @Test func `The script and the command stop alike`() throws {
        let main = ["m/main.tex": "Text.\n"]
        let cases: [(String, [String: String], String, [String])] = [
            ("no manuscript directory", main, "no", ["--code-root", "code"]), ("a file in its place", main, "m/main.tex", ["--code-root", "code"]), ("no name", main, "", ["--code-root", "code"]),
            ("no analysis directory", main, "m", []), ("no code directory", main, "m", ["--code-root", "no/"]), ("an empty name", main, "m", ["--code-root", ""]),
            ("no main file", ["m/x": ""], "m", ["--code-root", "code"]), ("a script that cannot be read", main.merging(["code/a.py": "# coding: nope\n"]) { $1 }, "m", ["--code-root", "code"]),
        ]
        for (name, files, root, arguments) in cases {
            let stopped = Expected(symbols: "", citations: "", codes: (2, 2), errors: "error: m/main.tex not found, or not a UTF-8 file\n")
            let (script, command) = try Self.outcomes(files, root: root, arguments, name == "no main file" ? stopped : Expected())
            #expect(command == script, "\(name)")
            #expect(script.exit == 2)
        }
        for arguments in [[], ["m", "--code-root"], ["m", "--code-root", "--x"], ["m", "--other"]] {
            let box = try Manuscript(["m/main.tex": ""])
            let script = try RecordedPython.run("run-audit.sh", arguments, in: box.root)
            #expect(script.exit == 2 && PropositionsCLI.run(["audit", "all"] + arguments, workingDirectory: box.root).exitCode == 2, "\(arguments)")
        }
    }

    // spec-example: manuscript-audit / where the script and the command differ
    @Test func `The command says why the validator did not run`() throws {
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

    // spec-example: manuscript-audit / where the script and the command differ
    @Test func `No report is written through a link`() throws {
        func run(_ link: String, _ target: String, _ more: [String: String] = [:]) throws -> (CommandResult, [String: String]) {
            let box = try Manuscript(["m/main.tex": "Text.\n", "code/x": "", "away/report.md": "kept\n"].merging(more) { $1 })
            let place = box.root.appendingPathComponent(link)
            try FileManager.default.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(atPath: place.path, withDestinationPath: target)
            return (PropositionsCLI.run(["audit", "all", "m", "--code-root", "code"], workingDirectory: box.root), try PortedTool.files(below: box.root.appendingPathComponent("away")))
        }
        let away = ["report.md": "kept\n"]
        for (link, target) in [("m/docs", "../away"), ("m/docs/audit", "../../away"), ("m/docs/audit", "../../away/none")] {
            let (result, files) = try run(link, target)
            #expect(result == CommandResult(stderr: ["error: m/docs/audit leads out of the manuscript directory"], exitCode: 2), "\(link)")
            #expect(files == away)
        }
        let today = try #require(try run("x", "y").0.stdout.first?.components(separatedBy: " ").last)
        for target in ["../../../away/report.md", "nowhere.md"] {
            let (result, files) = try run(today, target)
            #expect(result == CommandResult(stderr: ["error: cannot write \(today): it is a symbolic link"], exitCode: 2))
            #expect(files == away)
        }
        // In a repository the link may lead to another directory of it, and not out of it.
        let inside = ["m/.keep": "", "docs/x": "", ".git/HEAD": ""]
        for (link, target) in [("m/docs", "../docs"), ("m/docs/audit", "../../docs")] {
            let (result, files) = try run(link, target, inside)
            #expect(result.exitCode == 0 && result.stderr.isEmpty, "\(link)")
            #expect(files == away)
        }
        let box = try Manuscript(["r/m/main.tex": "Text.\n", "r/.git/HEAD": "", "r/code/x": "", "away/x": ""])
        try FileManager.default.createSymbolicLink(atPath: box.root.path + "/r/m/docs", withDestinationPath: "../../away")
        #expect(PropositionsCLI.run(["audit", "all", "m", "--code-root", "code"], workingDirectory: box.root.appendingPathComponent("r"))
            == CommandResult(stderr: ["error: m/docs/audit leads out of the repository of the manuscript"], exitCode: 2))
        #expect(PythonFiles.kind(box.root.path + "/away/audit") == nil)
        // A link that stays in the manuscript directory leads nowhere else.
        #expect(try run("m/docs", "papers", ["m/papers/a.md": ""]).0.exitCode == 0)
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

        // Another repository inside it, its own directory of git kept in the outer one.
        try Self.git(["init", "-q", "-b", "main", "../other"], in: root)
        try Self.git(["commit", "-q", "--allow-empty", "-m", "inner"], in: box.root.appendingPathComponent("other"))
        try Self.git(["-c", "protocol.file.allow=always", "submodule", "add", "-q", "../other", "part"], in: root)
        let part = root.appendingPathComponent("part")
        let inner = try Self.git(["rev-parse", "HEAD"], in: part)
        #expect(PythonFiles.kind(part.path + "/.git") == .file && inner != first)
        #expect(AuditAll.commit(of: part.path) == inner, "a submodule")

        // A .git that is a file and names no repository: git stops there and does not take the outer one.
        for text in ["gitdir: ../nowhere\n", "gitdir:\n", "", "gitdir: ..\n"] {
            try text.write(to: root.appendingPathComponent("m/.git"), atomically: true, encoding: .utf8)
            #expect(try Self.run("/usr/bin/env", ["git", "rev-parse", "HEAD"], in: root.appendingPathComponent("m")).exit != 0)
            #expect(AuditAll.commit(of: manuscript) == nil, "\(text)")
        }
        // A directory of that name that is no repository is passed over.
        try FileManager.default.removeItem(atPath: manuscript + "/.git")
        try FileManager.default.createDirectory(atPath: manuscript + "/.git", withIntermediateDirectories: false)
        #expect(try Self.git(["rev-parse", "HEAD"], in: root.appendingPathComponent("m")) == first)
        #expect(AuditAll.commit(of: manuscript) == first, "an empty directory")
    }
}
