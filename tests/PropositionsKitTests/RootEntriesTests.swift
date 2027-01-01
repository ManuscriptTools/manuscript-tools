import Foundation
import Testing

/// The entry points at the root of the repository, which the CI of manuscript repositories calls. Each hands its
/// arguments to the command that took its place (issue 328).
struct RootEntriesTests {
    static let entries = [
        "audit-citations.py": "audit citations", "audit-code-manuscript.py": "audit code", "audit-symbols.py": "audit symbols",
        "audit-theorem-boundaries.py": "audit theorems", "migrate-json-to-jsonl.py": "migrate json-to-jsonl", "migrate-prop-id-to-uuid.py": "migrate ids",
        "refresh-prop-locations.py": "locations", "validate-propositions.py": "validate ledger", "run-audit.sh": "audit all",
    ]
    static let directory = repositoryRoot.appending(path: "scripts")

    // spec-example: umbrella-marketplace-layout / each root-level entry runs its command
    @Test(arguments: entries.keys.sorted()) func `An entry hands its arguments to its command`(name: String) throws {
        let text = try String(contentsOf: Self.directory.appending(path: name), encoding: .utf8), command = try #require(Self.entries[name])
        #expect(FileManager.default.isExecutableFile(atPath: Self.directory.appending(path: name).path))
        guard name.hasSuffix(".py") else { return }  // the next test runs it
        let words = command.split(separator: " ").map { "\"\($0)\"" }.joined(separator: ", ")
        // A caller starts it with `python3`, so it is a Python program; no test needs python3.
        #expect(text == """
            #!/usr/bin/env python3
            \"""Runs `propositions \(command)` with the arguments given (run-tool.sh). Python only because callers start it with python3.\"""
            import os
            import sys

            tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "run-tool.sh")
            os.execv("/bin/bash", ["bash", tool, \(words), *sys.argv[1:]])

            """)
    }

    /// An entry run with the variables given: its exit code, standard output and standard error.
    static func run(_ script: String, _ arguments: [String], _ box: Manuscript, _ variables: [String: String]) throws -> (status: Int32, out: String, err: String) {
        let process = Process(), out = Pipe(), errors = box.root.appending(path: "stderr")
        try Data().write(to: errors)
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [directory.appending(path: script).path] + arguments
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": box.root.path].merging(variables) { $1 }
        process.standardOutput = out
        process.standardError = try FileHandle(forWritingTo: errors)
        try process.run()
        let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, text, try String(contentsOf: errors, encoding: .utf8))
    }

    /// A directory with stand-ins for commands, each a script that can be run.
    static func box(_ scripts: [String: String]) throws -> Manuscript {
        let box = try Manuscript(scripts.mapValues { "#!/bin/bash\n" + $0 + "\n" })
        for name in scripts.keys { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.root.appending(path: name).path) }
        return box
    }

    @Test func `The tool that the variable names gets the arguments, and its code is the answer`() throws {
        let box = try Self.box(["tool": "printf '[%s]' \"$@\"\nexit 7"]), tool = ["PROPOSITIONS_CLI": box.root.appending(path: "tool").path]
        for (script, given, got) in [("run-audit.sh", ["a b", "--code-root=c"], "[audit][all][a b][--code-root=c]"), ("run-tool.sh", ["validate", ""], "[validate][]")] {
            let run = try Self.run(script, given, box, tool)
            #expect(run.out == got && run.status == 7 && run.err == "")
        }
    }

    @Test(arguments: ["missing", ".", "stderr"]) func `A variable that names no file to run ends with 2 and says so`(name: String) throws {
        let box = try Self.box(["tool": "exit 0"]), path = box.root.appending(path: name).path
        let run = try Self.run("run-tool.sh", ["validate"], box, ["PROPOSITIONS_CLI": path])
        #expect(run.status == 2 && run.out == "")
        #expect(run.err == "scripts/run-tool.sh: PROPOSITIONS_CLI names no file that can be run: \(path)\n")
    }

    @Test func `The data directory of the plugin goes before the path, and its launcher answers`() throws {
        let box = try Self.box(["propositions": "echo wrong"]), data = box.root.appending(path: "propositions-data")
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let run = try Self.run("run-tool.sh", ["validate"], box, ["PROPOSITIONS_PLUGIN_DATA": data.path, "PATH": box.root.path + ":/usr/bin:/bin"])
        #expect(run.status == 3 && run.out.hasPrefix("propositions: NOT RUN (the command-line tool v"))
    }

    /// `uname` stands in for a system without a released binary, and the path has no Swift: nothing is fetched or built.
    @Test func `A tool on the path is used only with the version of the lock`() throws {
        let lock = try String(contentsOf: repositoryRoot.appending(path: "plugins/propositions/hooks/cli.lock"), encoding: .utf8)
        let version = String(try #require(lock.split(separator: "\n").first).dropFirst("version=".count))
        for (answer, status, out) in [(version, 5, "[validate][a b]"), ("0.0.1", 2, ""), ("", 2, "")] as [(String, Int32, String)] {
            let box = try Self.box(["propositions": "[ \"$1\" = --version ] && { echo '\(answer)'; exit 0; }\nprintf '[%s]' \"$@\"\nexit 5", "uname": "[ \"$1\" = -s ] && echo Linux || echo riscv64"])
            for name in ["dirname", "grep"] {
                try FileManager.default.createSymbolicLink(at: box.root.appending(path: name), withDestinationURL: URL(filePath: "/usr/bin/" + name))
            }
            let run = try Self.run("run-tool.sh", ["validate", "a b"], box, ["PATH": box.root.path])
            #expect(run.status == status && run.out == out, "\(answer): \(run)")
            #expect(run.err.contains("is not the version") == (status == 2) && run.err.contains("no Swift toolchain") == (status == 2), "\(run.err)")
        }
    }

    @Test func `Without a place for the tool nothing is fetched, and that is said`() throws {
        let box = try Self.box(["tool": "exit 0"])
        let run = try withExtendedLifetime(box) { try Self.run("run-tool.sh", ["validate"], box, ["HOME": ""]) }
        #expect(run.status == 2 && run.out == "" && run.err.contains("neither HOME nor XDG_CACHE_HOME is set"), "\(run)")
    }

    @Test func `The directory holds the entries, what they run and the release script, and nothing else`() throws {
        let found = try FileManager.default.contentsOfDirectory(atPath: Self.directory.path).filter { !$0.hasPrefix(".") && $0 != "__pycache__" }
        #expect(found.sorted() == (Array(Self.entries.keys) + ["release-signed.sh", "run-tool.sh"]).sorted())
    }
}
