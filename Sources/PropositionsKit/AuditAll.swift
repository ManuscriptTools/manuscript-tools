import ArgumentParser
import Foundation

/// `propositions audit all`, the port of `run-audit.sh`: the audits R1, R2 and R3 and the ledger validator (R4)
/// on one manuscript, and one report of the four with the date in its name.
enum AuditAll {
    /// What one audit gave.
    private struct Pass {
        let code: Int32
        /// What stands in the report.
        let text: String

        init(_ result: CommandResult, withErrors: Bool = false) {
            code = result.exitCode
            text = ((withErrors ? result.stderr : []) + result.stdout).map { $0 + "\n" }.joined()
        }

        init(skipped text: String) { (code, self.text) = (0, text) }

        /// The number in the first line that begins with the words before it, such as `## Definite (`; 0 without one.
        func count(after words: String, before end: String) -> Int {
            for line in ToolFiles.lines(text) where line.lowercased().hasPrefix(words.lowercased()) {
                let rest = line.dropFirst(words.count), digits = rest.prefix { $0.isASCII && $0.isNumber }
                if !digits.isEmpty, rest.dropFirst(digits.count).hasPrefix(end), let number = Int(digits) { return number }
            }
            return 0
        }
    }

    /// The commit that is checked out in the repository of a directory, read from its files; nil outside one and
    /// before the first commit. A `.git` that is a file and names no repository ends the search, as it does in git.
    static func commit(of directory: String) -> String? {
        func text(_ path: String) -> String? {
            FileManager.default.contents(atPath: path).map { PythonText.stripped(String(decoding: $0, as: UTF8.self)) }
        }
        func joined(_ path: String, _ base: String) -> String { PythonText.isAbsolute(path) ? path : base + "/" + path }
        func isCommit(_ text: String) -> Bool { [40, 64].contains(text.utf8.count) && text.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) } }
        /// What HEAD says and where the branches are, when the directory is one of git.
        func repository(_ git: String) -> (head: String, shared: String)? {
            guard let head = text(git + "/HEAD"), head.hasPrefix("ref:") || isCommit(head) else { return nil }
            let shared = text(git + "/commondir").map { joined($0, git) } ?? git
            guard ["/objects", "/refs"].allSatisfy({ PythonFiles.kind(shared + $0) == .directory }) else { return nil }
            return (head, shared)
        }
        func commit(_ git: String, _ found: (head: String, shared: String)) -> String? {
            guard found.head.hasPrefix("ref:") else { return found.head }
            var name = PythonText.stripped(String(found.head.dropFirst(4)))
            // A branch can name another one; git follows five.
            for _ in 0..<5 {
                guard let value = text(git + "/" + name) ?? text(found.shared + "/" + name) else { break }
                guard value.hasPrefix("ref:") else { return isCommit(value) ? value : nil }
                name = PythonText.stripped(String(value.dropFirst(4)))
            }
            let packed = text(found.shared + "/packed-refs").map(ToolFiles.lines) ?? []
            return packed.first { $0.hasSuffix(" " + name) }.map { String($0.prefix { $0 != " " }) }.flatMap { isCommit($0) ? $0 : nil }
        }
        var parts = PythonText.parts(ReadingOrder.following(directory))
        while true {
            let above = "/" + parts.joined(separator: "/"), place = "/" + (parts + [".git"]).joined(separator: "/")
            if PythonFiles.kind(place) == .file {
                // In a work tree that was added, and in a submodule, the file names the directory.
                guard let line = text(place), line.hasPrefix("gitdir: ") else { return nil }
                let git = joined(PythonText.stripped(String(line.dropFirst(8))), above)
                return repository(git).flatMap { commit(git, $0) }
            }
            if let found = repository(place) { return commit(place, found) }
            if parts.isEmpty { return nil }
            parts.removeLast()
        }
    }

    /// The date of this computer, as `date +%F` writes it.
    private static func today() -> String {
        var now = time(nil), parts = tm()
        localtime_r(&now, &parts)
        func two(_ value: Int32) -> String { (value < 10 ? "0" : "") + String(value) }
        return "\(parts.tm_year + 1900)-\(two(parts.tm_mon + 1))-\(two(parts.tm_mday))"
    }

    private static let skipped = "_R4 proposition-iso: SKIPPED (propositions/main.jsonl, legacy main.json, or main.tex not found)_\n"

    static func run(manuscriptRoot root: String, codeRoot: String, workingDirectory: URL) -> CommandResult {
        func kind(_ path: String) -> PythonFiles.Kind? { path.isEmpty ? nil : PythonFiles.kind(PythonFiles.url(path, workingDirectory).path) }
        guard kind(root) == .directory else { return ToolStop("manuscript root not found: \(root)").result() }
        guard kind(codeRoot) == .directory else { return ToolStop("code root not found: \(codeRoot)").result() }
        let directory = root + "/docs/audit", date = today(), path = "\(directory)/audit-\(date).md"
        // A link on the way to the report could lead anywhere. It may stay in the repository of the manuscript.
        let manuscript = ToolFiles.resolved(root, workingDirectory), limit = ToolFiles.repository(of: manuscript)
        guard ToolFiles.isInside(ToolFiles.resolved(directory, workingDirectory), limit) else {
            return ToolStop("\(directory) leads out of \(limit == manuscript ? "the manuscript directory" : "the repository of the manuscript")").result()
        }
        do { try FileManager.default.createDirectory(at: PythonFiles.url(directory, workingDirectory), withIntermediateDirectories: true) } catch {
            return ToolStop("cannot make the directory \(directory)").result()
        }
        let target: ToolFiles.Target
        do throws(ToolStop) { target = try ToolFiles.target(path, workingDirectory) } catch { return error.result() }

        let symbols = AuditRun.run(.symbols, manuscriptRoot: root, tex: nil, format: "md", workingDirectory: workingDirectory)
        let citations = AuditRun.run(.citations, manuscriptRoot: root, tex: nil, format: "md", workingDirectory: workingDirectory)
        let code = AuditCodeRun.run(manuscriptRoot: root, codeRoot: codeRoot, latexRoots: [], json: false, shortest: AuditCodeOptions.shortestName, report: nil,
                                    workingDirectory: workingDirectory)
        var notes = symbols.stderr + citations.stderr + code.stderr
        let ledger = root + "/propositions/main.jsonl", meta = root + "/propositions/_meta.json"
        let legacy = root + "/propositions/main.json", main = root + "/main.tex"
        var validated: CommandResult?
        if kind(main) == .file, kind(ledger) == .file || kind(legacy) == .file {
            let lines = kind(ledger) == .file
            let paths = LedgerValidation.paths(jsonl: lines ? ledger : nil, json: lines ? nil : legacy, meta: kind(meta) == .file ? meta : nil,
                                               tex: main, workingDirectory)
            validated = LedgerValidation.run(paths, strict: false, workingDirectory: workingDirectory).result
        }
        let passes = [Pass(symbols), Pass(citations), Pass(code), validated.map { Pass($0, withErrors: true) } ?? Pass(skipped: skipped)]
        let codes = passes.enumerated().map { "R\($0 + 1)=\($1.code)" }
        if passes.contains(where: { $0.code >= 2 }) {
            // The lines of the validator are in no report then, so that they are said here.
            if let validated, validated.exitCode >= 2 { notes += validated.stderr }
            return ToolStop("at least one audit pass did not run or failed with rc>=2 (\(codes.joined(separator: " ")))").result(notes)
        }

        let ending = validated == nil ? " (skipped)" : ""
        do throws(ToolStop) {
            let text = report(passes, date: date, codes: codes.joined(separator: " / ") + ending, hasLedger: validated != nil,
                              snapshot: commit(of: PythonFiles.url(root, workingDirectory).path) ?? "(no git info)")
            try ToolFiles.write([(target, text)])
        } catch { return error.result(notes) }
        return CommandResult(stdout: ["→ Audit report: \(path)", "→ Pass exit codes: \(codes.joined(separator: " "))\(ending)"], stderr: notes,
                             exitCode: passes.contains { $0.code == 1 } ? 1 : 0)
    }

    private static func report(_ passes: [Pass], date: String, codes: String, hasLedger: Bool, snapshot: String) -> String {
        func count(_ pass: Int, _ severity: String) -> Int { passes[pass].count(after: "## \(severity) (", before: ")") }
        func found(_ word: String) -> String {
            guard hasLedger else { return "—" }
            let line = ToolFiles.lines(passes[3].text).first { $0.hasPrefix("=== ") && $0.contains(" \(word)(s)") }
            return line.map { String($0.dropFirst(4).prefix { $0 != " " }) } ?? "0"
        }
        let definite = (0...2).map { count($0, "Definite") }, likely = (0...1).map { count($0, "Likely") }
        let suspicious = count(0, "Suspicious"), fyi = count(2, "Fyi")
        let head = """
            # Manuscript Consistency Audit — \(date)

            **Manuscript snapshot**: `\(snapshot)`
            **Tool versions**: propositions audit symbols / citations / code, propositions validate ledger \(PropositionsVersion.current)
            **Exit codes**: \(codes)

            ## Summary

            | Severity | R1 (symbols) | R2 (citations) | R3 (code↔manuscript) | Total |
            |----------|--------------|----------------|----------------------|-------|
            | Definite | \(definite[0]) | \(definite[1]) | \(definite[2]) | \(definite.reduce(0, +)) |
            | Likely | \(likely[0]) | \(likely[1]) | — | \(likely.reduce(0, +)) |
            | Suspicious | \(suspicious) | — | — | \(suspicious) |
            | FYI | — | — | \(fyi) | \(fyi) |

            ## R4 proposition-iso (separate counts: rule-level PASS/FAIL not severity)

            | Pass | Errors | Warnings |
            |------|--------|----------|
            | R4   | \(found("ERROR")) | \(found("WARNING")) |


            """
        return head + passes.prefix(3).map { "---\n\n\($0.text)\n" }.joined()
            + "---\n\n## R4: Proposition-iso (propositions validate ledger)\n\n```\n\(passes[3].text)```\n"
    }
}

struct AuditAllOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "all",
        abstract: "Run the audits R1, R2 and R3 and the ledger validator (R4), and write one report.",
        discussion: """
            The report is docs/audit/audit-<date>.md in the manuscript directory; one of the same day is \
            replaced. It may not be a symbolic link, and its directory may not lead out of the repository. R4 runs when the directory has main.tex and propositions/main.jsonl, or \
            propositions/main.json of the older layout, and is skipped otherwise. When an audit cannot \
            read a file, the command says which and writes no report.
            Exit codes: 0 nothing found; 1 at least one finding of an audit or one error of the \
            validator; 2 a directory is missing, an audit could not be done, the report cannot be \
            written, or an argument is wrong.
            """)

    @Argument(help: "The manuscript directory.")
    var manuscriptRoot: String

    @Option(help: "The directory of the analysis code.")
    var codeRoot = "analysis"

    func result(workingDirectory: URL) -> CommandResult {
        AuditAll.run(manuscriptRoot: manuscriptRoot, codeRoot: codeRoot, workingDirectory: workingDirectory)
    }
}
