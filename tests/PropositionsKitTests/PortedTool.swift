import Foundation
import Testing
@testable import PropositionsKit

/// A Python program of the plugin and the command that is its port, each run on its own copy of the same files,
/// so that what they write is compared as well as what they print.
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
    static let traceback = "Traceback\n"

    static let scripts = repositoryRoot.appendingPathComponent("plugins/propositions/scripts").path

    /// The path of the Python program, or its path in the directory of the case.
    let program: String

    init(script: String) { program = Self.scripts + "/" + script }

    init(program: String) { self.program = program }

    /// The program between `<<'PY'` and `PY` in a skill that holds `mark`, kept in a file until the value goes away.
    final class Block {
        let url: URL
        init(skill: String, mark: String) throws {
            let text = try String(contentsOf: repositoryRoot.appendingPathComponent("plugins/propositions/skills/\(skill)/SKILL.md"), encoding: .utf8)
            let block = text.components(separatedBy: "<<'PY'\n").dropFirst().map { $0.components(separatedBy: "\nPY\n")[0] }.first { $0.contains(mark) }
            url = FileManager.default.temporaryDirectory.appendingPathComponent("block-\(UUID().uuidString).py")
            try (try #require(block, "\(skill) has no Python block with \(mark)") + "\n").write(to: url, atomically: true, encoding: .utf8)
        }
        deinit { try? FileManager.default.removeItem(at: url) }
    }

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

    private func python(_ cases: [Case], in directories: [URL]) throws -> [Outcome] {
        for (item, directory) in zip(cases, directories) { try Self.write(item, to: directory) }
        let answer = try ParityTests().python("""
            import contextlib, io, os, runpy, warnings
            warnings.simplefilter("ignore")
            out = []
            for directory, program, arguments in json.load(sys.stdin):
                os.chdir(directory)
                path = os.path.join(directory, program)
                sys.argv = [os.path.basename(path)] + arguments
                printed, errors, code = io.StringIO(newline=""), io.StringIO(newline=""), 0
                with contextlib.redirect_stdout(printed), contextlib.redirect_stderr(errors):
                    try:
                        runpy.run_path(path, run_name="__main__")
                    except SystemExit as stop:
                        code = stop.code or 0
                    except BaseException:
                        code = 1
                        errors.write("Traceback\\n")
                out.append([printed.getvalue(), errors.getvalue(), code])
            print(json.dumps(out))
            """, input: zip(cases, directories).map { [$1.path, program, $0.python] as [Any] })
        return try zip(try #require(answer as? [[Any]]), directories).map { row, directory in
            Outcome(stdout: try #require(row[0] as? String), stderr: try #require(row[1] as? String), exit: Int32(try #require(row[2] as? Int)),
                    files: try Self.files(below: directory))
        }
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
        let python = try python(cases, in: directories("a")), places = directories("b")
        return try cases.indices.map { (cases[$0].name, python[$0], try Self.swift(cases[$0], in: places[$0])) }
    }

    /// Expects the same of both, after `change` was made to each text.
    func expectSame(_ cases: [Case], codes: Set<Int32>, _ change: (String) -> String = { $0 }) throws {
        let outcomes = try outcomes(cases)
        for (name, python, swift) in outcomes { #expect(swift.masking(change) == python.masking(change), "\(name)") }
        #expect(Set(outcomes.map(\.python.exit)) == codes)
    }
}
