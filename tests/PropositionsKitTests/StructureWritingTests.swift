import Foundation
import Testing
@testable import PropositionsKit

/// What `propositions structure catalog` and `structure migrate` write, say before it and refuse to write over,
/// and the words about a wrong argument of the commands on the sidecars (issue 328).
struct StructureWritingTests {
    typealias Runs = StructureToolRuns

    private static let count = "links left out (an end has no move or type): x 3"
    private static let header = LinkCatalog.columns.joined(separator: ",")

    private static func catalog(_ out: String) -> [String] { ["catalog", "--sidecars", "x=a", "--out", out, "--vocabulary", "voc.yaml"] }
    private static let migrate = ["migrate", "--jsonl", "led/main.jsonl", "--tex", "led/main.tex", "--out-dir", "new/out"]

    private static func article(_ more: [String: String] = [:]) -> [String: String] {
        let files = Runs.article().files
        return ["a/main.jsonl": files["main.jsonl"]!, "a/discourse.jsonl": files["discourse.jsonl"]!, "a/structure.json": files["structure.json"]!, "voc.yaml": Runs.vocabulary]
            .merging(more) { $1 }
    }

    private static func old(_ more: [String: String] = [:]) -> [String: String] {
        ["led/main.jsonl": "{\"id\": \"a\", \"location\": \"L1\"}\n{\"id\": \"b\", \"location\": \"L3\"}\n", "led/main.tex": "text\n\nmore\n",
         "led/discourse.jsonl": "{\"prop_id\": \"a\", \"relation\": \"start\"}\n{\"prop_id\": \"b\", \"relation\": \"reason\"}\n",
         "led/structure.json": "{\"structure_version\": \"1.0\", \"thesis\": [\"a\"], \"sections\": [{\"id\": \"s\", \"heading\": \"H\", \"role\": \"introduction\", \"first_prop\": \"a\"}]}"].merging(more) { $1 }
    }

    /// Everything below a directory: the bytes of a file, where a link leads, or nothing for a directory.
    private static func state(_ root: URL) throws -> [String: Data] {
        try FileManager.default.subpathsOfDirectory(atPath: root.path).reduce(into: [:]) { found, name in
            let path = root.appendingPathComponent(name).path
            found[name] = (try? FileManager.default.destinationOfSymbolicLink(atPath: path)).map { Data(("-> " + $0).utf8) } ?? FileManager.default.contents(atPath: path) ?? Data()
        }
    }

    private static func link(_ box: Manuscript, _ name: String, to target: String) throws {
        try FileManager.default.createSymbolicLink(atPath: box.root.path + "/" + name, withDestinationPath: target)
    }

    // MARK: - The list of links

    // spec-example: article-structure / what the list of links is not written over
    @Test func `The list is not written over an input or another file`() throws {
        let files = Self.article(["README.md": "my notes\n", "almost.csv": Self.header + "s\n", "dir/x": ""])
        let box = try Manuscript(files)
        try Self.link(box, "soft.csv", to: "a/structure.json")
        try FileManager.default.linkItem(atPath: box.root.path + "/a/structure.json", toPath: box.root.path + "/hard.csv")
        try Self.link(box, "nowhere.csv", to: "gone/new.csv")
        try Self.link(box, "notes.csv", to: "README.md")
        let input = "the command reads this file", other = "the file that is there is not a list of links", symbolic = "it is a symbolic link"
        var cases = [
            ("a/main.jsonl", input), ("./a//discourse.jsonl", input), ("a/structure.json", input), ("voc.yaml", input), ("soft.csv", input), ("hard.csv", input),
            ("README.md", other), ("almost.csv", other), ("nowhere.csv", symbolic), ("notes.csv", symbolic), ("dir", "Is a directory"), ("/dev/null", "it is not a regular file"), ("gone/new.csv", "No such file or directory"),
        ]
        // On a disk that takes a name in any letter case.
        if FileManager.default.fileExists(atPath: box.root.path + "/A/Main.JSONL") { cases.append(("A/Main.JSONL", input)) }
        let before = try Self.state(box.root)
        for (out, reason) in cases {
            let answer = Runs.swift(Self.catalog(out), in: box.root)
            #expect(answer == .init(stdout: Self.count + "\n", stderr: "error: cannot write \(PythonText.path(out)): \(reason)\n", exit: 2), "\(out)")
            #expect(try Self.state(box.root) == before, "\(out)")
        }
    }

    // spec-example: article-structure / what is said before a file is written
    @Test func `The list says what it replaces before it writes`() throws {
        let box = try Manuscript(Self.article(["empty.csv": "", "old.csv": Self.header + "\r\nold\n"]))
        #expect(chmod(box.root.path + "/old.csv", 0o640) == 0)
        for (out, place) in [("new.csv", "a new file"), ("empty.csv", "in the place of the file that is there"), ("old.csv", "in the place of the file that is there"), ("new.csv", "in the place of the file that is there")] {
            let before = try Self.state(box.root)
            var said: [CommandResult] = []
            let end = PropositionsCLI.run(["structure"] + Self.catalog(out), workingDirectory: box.root) { first in
                said.append(first)
                #expect((try? Self.state(box.root)) == before, "\(out)")
            }
            #expect(said == [CommandResult(stdout: [Self.count, "about to write \(out), \(place)"], exitCode: 0)], "\(out)")
            #expect(end == CommandResult(stdout: ["written: \(out)"], exitCode: 0), "\(out)")
            let text = try String(contentsOf: box.root.appendingPathComponent(out), encoding: .utf8)
            #expect(text.hasPrefix(Self.header + "\n") && text.split(separator: "\n").count > 10 && !text.contains("\nold\n"), "\(out)")
        }
        var info = stat()
        #expect(stat(box.root.path + "/old.csv", &info) == 0 && info.st_mode & 0o777 == 0o640)
        #expect(Runs.swift(Self.catalog("new.csv") + ["--check"], in: box.root) == .init(stdout: Self.count + "\ncurrent: new.csv\n", stderr: "", exit: 0))
    }

    // MARK: - The migration

    @Test func `The migration says what it writes before it writes`() throws {
        let box = try Manuscript(Self.old()), before = try Self.state(box.root)
        var said: [CommandResult] = []
        let end = PropositionsCLI.run(["structure"] + Self.migrate, workingDirectory: box.root) { first in
            said.append(first)
            #expect((try? Self.state(box.root)) == before)
        }
        #expect(said == [CommandResult(stdout: ["about to write new/out/structure.json, discourse.jsonl and migration-review.json; no file is replaced"], exitCode: 0)])
        #expect(end.exitCode == 0 && end.stdout.first == "wrote new/out/structure.json, discourse.jsonl and migration-review.json")
        #expect(Set(try Self.state(box.root).keys).subtracting(before.keys) == ["new", "new/out", "new/out/structure.json", "new/out/discourse.jsonl", "new/out/migration-review.json"])
    }

    // spec-example: article-structure / a link in the directory of the migration
    @Test func `A link counts as a file that is there`() throws {
        for name in StructureMigration.outputs {
            let box = try Manuscript(Self.old(["new/out/x": "", "elsewhere/x": ""]))
            try Self.link(box, "new/out/\(name)", to: "../../elsewhere/new.json")
            let before = try Self.state(box.root), answer = Runs.swift(Self.migrate, in: box.root)
            #expect(answer == .init(stdout: "", stderr: "error: new/out already holds \(name); remove them or choose another --out-dir\n", exit: 2))
            #expect(try Self.state(box.root) == before, "\(name)")
        }
        // The directory itself may be a link to one, and not a link to nothing.
        let box = try Manuscript(Self.old(["real/x": ""]))
        try Self.link(box, "new", to: "real")
        try Self.link(box, "gone", to: "nowhere")
        #expect(Runs.swift(Self.migrate, in: box.root).exit == 0 && FileManager.default.fileExists(atPath: box.root.path + "/real/out/structure.json"))
        #expect(Runs.swift(Array(Self.migrate.dropLast()) + ["gone"], in: box.root) == .init(stdout: "", stderr: "error: gone is there and is not a directory\n", exit: 2))
    }

    @Test func `When one of the files cannot be put in place, none is there`() throws {
        let box = try Manuscript(["out/c": "mine"]), before = try Self.state(box.root)
        for directory in ["out", "new/er/out"] {
            let files = try NewFiles([("a", "1"), ("b", "2"), ("d", "3")], in: directory, box.root)
            var names: [String] = []
            #expect(throws: ToolStop.self) {
                try files.write { from, to in
                    names.append(to)
                    return to.hasSuffix("/d") ? EIO : NewFiles.taking(from, to)
                }
            }
            #expect(names.count == 3)
            #expect(try Self.state(box.root) == before, "\(directory)")
        }
        // A file that appears after the look is not replaced.
        let files = try NewFiles([("a", "1"), ("b", "2")], in: "out", box.root)
        try "theirs".write(to: box.root.appendingPathComponent("out/b"), atomically: true, encoding: .utf8)
        #expect(throws: ToolStop.self) { try files.write() }
        #expect(try Self.state(box.root) == before.merging(["out/b": Data("theirs".utf8)]) { $1 })
        #expect(throws: ToolStop.self) { try NewFiles([("c", "1")], in: "out", box.root) }
    }

    /// What can be seen beforehand stops the command before it says that it writes.
    @Test func `A directory that takes no file is found before the command says that it writes`() throws {
        let box = try Manuscript(Self.old(["shut/x": "", "list/links.csv": Self.header + "\n"]).merging(Self.article()) { $1 }), root = box.root.path
        #expect(chmod(root + "/shut", 0o500) == 0 && chmod(root + "/list", 0o500) == 0)
        defer { chmod(root + "/shut", 0o700); chmod(root + "/list", 0o700) }
        #expect(Runs.swift(Array(Self.migrate.dropLast()) + ["shut/new"], in: box.root) == .init(stdout: "", stderr: "error: cannot write shut/new/structure.json: Permission denied\n", exit: 2))
        #expect(Runs.swift(Self.catalog("list/links.csv"), in: box.root) == .init(stdout: Self.count + "\n", stderr: "error: cannot write list/links.csv: Permission denied\n", exit: 2))
    }

    private static let binary = repositoryRoot.appendingPathComponent(".build/debug/propositions").path

    // spec-example: article-structure / a disk that refuses a file
    @Test(.enabled(if: FileManager.default.isExecutableFile(atPath: binary)))
    func `A write that the disk refuses changes nothing`() throws {
        // The third file of the migration, its review, is the one that is too long.
        let ids = (1...80).map { "p\($0)" }
        let files = Self.article(["links.csv": Self.header + "\n"]).merging(Self.old([
            "led/main.jsonl": ids.map { "{\"id\": \"\($0)\", \"location\": \"L1\"}\n" }.joined(),
            "led/discourse.jsonl": ids.map { "{\"prop_id\": \"\($0)\", \"relation\": \"return\", \"refers_to\": \"p1\"}\n" }.joined(),
            "led/structure.json": "{\"structure_version\": \"1.0\", \"sections\": [{\"id\": \"s\", \"first_prop\": \"p1\"}]}",
        ])) { $1 }
        let box = try Manuscript(files), before = try Self.state(box.root)
        let sources = (1...9).flatMap { ["--sidecars", "x\($0)=a"] }
        for arguments in [["catalog", "--out", "links.csv", "--vocabulary", "voc.yaml"] + sources, Self.migrate] {
            let process = Process(), errors = Pipe(), output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            // No file may grow beyond a few KiB.
            process.arguments = ["-c", "trap '' XFSZ; ulimit -f \(arguments[0] == "catalog" ? 4 : 6); exec \"$@\"", "limit", Self.binary, "structure"] + arguments
            process.currentDirectoryURL = box.root
            process.standardOutput = output
            process.standardError = errors
            try process.run()
            let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            #expect(process.terminationStatus == 2 && said.contains("about to write ") && message.contains(arguments[0] == "catalog" ? "links.csv: the system could not write it whole" : "migration-review.json: the system could not write it whole"),
                    "\(arguments[0]): \(said)\(message)")
            #expect(try Self.state(box.root) == before, "\(arguments[0])")
        }
    }

    // MARK: - Arguments

    // spec-example: article-structure / the words about a wrong argument
    @Test func `A wrong argument is named in the words of the command`() throws {
        let box = try Manuscript([:]), rows = try SecondReading.specExample("article-structure", "the words about a wrong argument")
        #expect(rows.count == 22)
        for row in rows {
            let call = row[0].replacingOccurrences(of: "`", with: "").split(separator: " ").map(String.init)
            let answer = Runs.swift(call, in: box.root)
            #expect(answer.exit == 2 && answer.stdout.isEmpty && answer.stderr.split(separator: "\n").first.map(String.init) == row[1].replacingOccurrences(of: "`", with: ""), "\(row[0])\n\(answer.stderr)")
        }
    }

    // MARK: - A paragraph by a phrase

    // spec-example: article-structure / a paragraph is found by a phrase
    @Test func `A paragraph is found by a phrase of a sentence`() throws {
        let box = try Manuscript(Runs.article { $0.rows[3]["text"] = "Ein \u{E9} $x$ 句子" }.files)
        for row in try SecondReading.specExample("article-structure", "a paragraph is found by a phrase") {
            let answer = Runs.swift(["explain", "--jsonl", "main.jsonl", "--containing", row[0]], in: box.root)
            #expect(answer == .init(stdout: row[1] == "nothing" ? "" : row[1].split(separator: ";").map { PythonText.oneLine(String($0)) + "\n" }.joined(), stderr: "", exit: 0), "\(row)\n\(answer)")
        }
        // The characters are compared as they are written.
        #expect(Runs.swift(["explain", "--jsonl", "main.jsonl", "--containing", "e\u{301}"], in: box.root).stdout.isEmpty)
        for call in [["--containing", ""], ["--containing="]] {
            let answer = Runs.swift(["explain", "--jsonl", "main.jsonl"] + call, in: box.root)
            #expect(answer.exit == 2 && answer.stdout.isEmpty && !answer.stderr.isEmpty, "\(call)\n\(answer)")
        }
        try "{}".write(to: box.root.appendingPathComponent("structure.json"), atomically: true, encoding: .utf8)
        #expect(Runs.swift(["explain", "--jsonl", "main.jsonl", "--containing", "x"], in: box.root).exit == 2)
    }

    /// The program that `propositions:prop-structure` gives the output of `--all --format json` in its step E2.
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The option finds what the program of the skill finds`() throws {
        var input: [[String]] = [], answers: [String] = []
        for seed in 0..<30 {
            var random = StructureCase.Random(state: UInt64(seed) &+ 7)
            var test = Runs.sound(seed, moves: ["preview", "define"], types: ["gap"])
            for index in test.rows.indices where random.chance(50) { test.rows[index]["text"] = random.pick(["", " a \n\t b\u{A0}c ", "\u{E9}\u{3000}e\u{301} $x$", "a\u{1F}b\u{200B}", "Sentence one"]) }
            test.vocabulary = Runs.vocabulary
            let box = try Manuscript(test.files)
            let all = Runs.swift(["explain", "--jsonl", "main.jsonl", "--all", "--format", "json", "--vocabulary", "vocabulary.yaml"], in: box.root)
            try #require(all.exit == 0, "\(all)")
            for phrase in ["Sentence", "Sentence 2", "e\u{301}", "\u{E9}", "a \n", " ", "$x$", "nobody"] {
                input.append([phrase, all.stdout])
                let answer = Runs.swift(["explain", "--jsonl", "main.jsonl", "--containing", phrase], in: box.root)
                #expect(answer.exit == 0 && answer.stderr.isEmpty)
                answers.append(answer.stdout)
            }
        }
        let python = try ParityTests().python("""
            import contextlib, io
            out = []
            for phrase, text in json.load(sys.stdin):
                printed = io.StringIO()
                with contextlib.redirect_stdout(printed):
                    for par in json.loads(text)["paragraphs"]:
                        if any(phrase in p.get("text", "") for p in par["propositions"]):
                            print(par["id"], par["section"], par["section_heading"])
                out.append(printed.getvalue())
            print(json.dumps(out))
            """, input: input)
        #expect(python as? [String] == answers && answers.filter { !$0.isEmpty }.count > 60 && answers.contains(""))
    }
}
