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

    @Test func `The tool that the variable names gets the arguments, and its code is the answer`() throws {
        let box = try Manuscript(["tool": "#!/bin/bash\nprintf '[%s]' \"$@\"\nexit 7\n"])
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.root.appending(path: "tool").path)
        for (script, given, got) in [("run-audit.sh", ["a b", "--code-root=c"], "[audit][all][a b][--code-root=c]"), ("run-tool.sh", ["validate", ""], "[validate][]")] {
            let process = Process(), out = Pipe()
            process.executableURL = URL(filePath: "/bin/bash")
            process.arguments = [Self.directory.appending(path: script).path] + given
            process.environment = ["PATH": "/usr/bin:/bin", "HOME": box.root.path, "PROPOSITIONS_CLI": box.root.appending(path: "tool").path]
            process.standardOutput = out
            try process.run()
            let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            #expect(text == got && process.terminationStatus == 7)
        }
    }

    @Test func `The directory holds the entries, what they run and the release script, and nothing else`() throws {
        let found = try FileManager.default.contentsOfDirectory(atPath: Self.directory.path).filter { !$0.hasPrefix(".") && $0 != "__pycache__" }
        #expect(found.sorted() == (Array(Self.entries.keys) + ["release-signed.sh", "run-tool.sh"]).sorted())
    }
}
