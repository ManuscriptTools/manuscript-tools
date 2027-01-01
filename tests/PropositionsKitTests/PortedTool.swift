import Foundation
import Testing
@testable import PropositionsKit

/// A command and the Python program that it is the port of, each on its own copy of the same files, so that what
/// they write is compared as well as what they print. The program is gone; its answers are `RecordedPython`.
struct PortedTool {
    /// The files of one run, by their paths in an empty directory, and the arguments of both sides.
    struct Case {
        var name: String
        var files: [String: Data]
        var python: [String]
        var swift: [String]

        init(_ name: String, _ files: [String: String], python: [String], swift: [String]) {
            (self.name, self.files, self.python, self.swift) = (name, files.mapValues { Data($0.utf8) }, python, swift)
        }
    }

    struct Outcome: Equatable {
        var stdout: String
        var stderr: String
        var exit: Int32
        /// Every regular file afterwards.
        var files: [String: String]

        /// The same with a change made to each text in it.
        func masking(_ change: (String) -> String) -> Outcome {
            Outcome(stdout: change(stdout), stderr: change(stderr), exit: exit, files: files.mapValues(change))
        }
    }

    /// Where the Python program stopped with an error of its own.
    static let traceback = RecordedPython.traceback

    /// The name of the Python program, as the recorded answers have it.
    let script: String

    private static func write(_ item: Case, to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, data) in item.files {
            let url = directory.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
    }

    static func files(below directory: URL) throws -> [String: String] {
        try FileManager.default.subpathsOfDirectory(atPath: directory.path).reduce(into: [:]) { found, name in
            let url = directory.appendingPathComponent(name)
            guard PythonFiles.kind(url.path) == .file else { return }
            // Each byte as one character, so that files that are not UTF-8 differ when their bytes do.
            let data = try Data(contentsOf: url)
            found[name] = FilesRead.text(data) ?? "bytes: " + data.map { PythonFiles.hex($0) }.joined()
        }
    }

    static func swift(_ item: Case, in directory: URL) throws -> Outcome {
        try write(item, to: directory)
        let result = PropositionsCLI.run(item.swift, workingDirectory: directory)
        var stdout = result.stdout.map { $0 + "\n" }.joined()
        if result.endsOpen, !stdout.isEmpty { stdout.removeLast() }
        return Outcome(stdout: stdout, stderr: result.stderr.map { $0 + "\n" }.joined(), exit: result.exitCode, files: try files(below: directory))
    }

    private func python(_ item: Case, in directory: URL) throws -> Outcome {
        try Self.write(item, to: directory)
        let run = try RecordedPython.run(script, item.python, in: directory)
        return Outcome(stdout: run.stdout, stderr: run.stderr, exit: run.exit, files: try Self.files(below: directory))
    }

    /// Both outcomes of each case: the one of Python first.
    func outcomes(_ cases: [Case], setup: (URL) throws -> Void = { _ in }) throws -> [(name: String, python: Outcome, swift: Outcome)] {
        // The path without a link on it, as both tools print it.
        let root = URL(fileURLWithPath: ReadingOrder.following(FileManager.default.temporaryDirectory.path)).appendingPathComponent("ported-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        func directories(_ side: String) -> [URL] { cases.indices.map { root.appendingPathComponent("\(side)/\($0)") } }
        for directory in directories("a") + directories("b") {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try setup(directory)
        }
        return try zip(cases, zip(directories("a"), directories("b"))).map { ($0.name, try python($0, in: $1.0), try Self.swift($0, in: $1.1)) }
    }

    /// Expects the same of both, after `change` was made to each text.
    func expectSame(_ cases: [Case], codes: Set<Int32>, _ change: (String) -> String = { $0 }) throws {
        let outcomes = try outcomes(cases)
        for (name, python, swift) in outcomes { #expect(swift.masking(change) == python.masking(change), "\(name)") }
        #expect(Set(outcomes.map(\.python.exit)) == codes)
    }
}
