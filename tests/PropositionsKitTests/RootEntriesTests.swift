import Foundation
import Testing

/// The entry points at the root of the repository, which the CI of manuscript repositories calls at a fixed
/// release tag. Each says which command took its place (issue 328).
struct RootEntriesTests {
    /// The command of each entry, with the arguments that the notice shows.
    static let entries = [
        "audit-citations.py": "audit citations", "audit-code-manuscript.py": "audit code", "audit-symbols.py": "audit symbols",
        "audit-theorem-boundaries.py": "audit theorems", "migrate-json-to-jsonl.py": "migrate json-to-jsonl", "migrate-prop-id-to-uuid.py": "migrate ids",
        "refresh-prop-locations.py": "locations", "validate-propositions.py": "validate ledger", "run-audit.sh": "audit all",
    ]
    static let directory = repositoryRoot.appending(path: "scripts")
    static let closing = [
        "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:",
        "  https://github.com/ManuscriptTools/manuscript-tools/releases",
        "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool",
    ]

    /// What an entry prints, by the lines of its text.
    static func printed(_ name: String) throws -> [String] {
        let lines = try String(contentsOf: directory.appending(path: name), encoding: .utf8).components(separatedBy: "\n")
        guard name.hasSuffix(".py") else { return Array(try #require(lines.split(separator: "cat >&2 <<'END'").last?.split(separator: "END").first)) }
        // A caller starts it with `python3`, so it has to stay a Python program.
        #expect(lines.first == "#!/usr/bin/env python3" && lines.filter { $0 == "import sys" }.count == 1)
        #expect(Array(lines.suffix(3)) == [")", "sys.exit(2)", ""])
        let start = try #require(lines.firstIndex(of: "sys.stderr.write("))
        return try lines[(start + 1)..<(lines.count - 3)].map { line in
            let text = try #require(line.wholeMatch(of: #/    "([^"\\]*)\\n"/#), "\(name): \(line)")
            return String(text.1)
        }
    }

    // spec-example: umbrella-marketplace-layout / each root-level entry names its command
    @Test(arguments: entries.keys.sorted()) func `An entry says which command took its place`(name: String) throws {
        let lines = try Self.printed(name), command = try #require(Self.entries[name])
        // Two went before the others, when the command took their place (issue 69).
        let day = ["audit-citations.py", "audit-symbols.py"].contains(name) ? "2026-11-21" : "2027-01-01"
        #expect(lines.count == 5 && lines[0] == "\(name) was retired on \(day): use the propositions command-line tool instead.", "\(lines)")
        #expect(lines[1].hasPrefix("  propositions \(command) ") && Array(lines.dropFirst(2)) == Self.closing, "\(lines)")
        #expect(FileManager.default.isExecutableFile(atPath: Self.directory.appending(path: name).path))
    }

    @Test func `The shell entry prints its notice on standard error and exits with 2`() throws {
        let process = Process(), out = Pipe(), err = Pipe()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [Self.directory.appending(path: "run-audit.sh").path, "manuscript"]
        (process.standardOutput, process.standardError) = (out, err)
        try process.run()
        let texts = [out, err].map { String(decoding: $0.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self) }
        process.waitUntilExit()
        #expect(try process.terminationStatus == 2 && texts[0].isEmpty && texts[1] == Self.printed("run-audit.sh").map { $0 + "\n" }.joined())
    }

    @Test func `The directory holds the entries and the release script, and nothing else`() throws {
        let found = try FileManager.default.contentsOfDirectory(atPath: Self.directory.path).filter { !$0.hasPrefix(".") && $0 != "__pycache__" }
        #expect(found.sorted() == (Array(Self.entries.keys) + ["release-signed.sh"]).sorted())
    }
}
