import Foundation
import Testing
@testable import PropositionsKit

/// `propositions migrate json-to-jsonl` and `migrate ids`, the ports of migrate-json-to-jsonl.py and
/// migrate-prop-id-to-uuid.py (issue 328).
struct MigrationsTests {
    /// With these the commands do what the scripts do without them.
    private static let written = ["--write", "--replace"]

    /// The names that lead to one file here: every link, and other letter case on a volume that ignores it.
    private static func ignoresCase(_ root: URL) -> Bool {
        FileManager.default.fileExists(atPath: root.path.uppercased()) && FileManager.default.fileExists(atPath: root.path.lowercased())
    }

    // MARK: - From one object to lines

    private static let script = "tools/scripts/migrate-json-to-jsonl.py"

    /// The script judges by the repository that it stands in, the command by the one of the working directory:
    /// here both are the directory of the case.
    private static func item(_ name: String, _ json: String, _ arguments: [String] = ["main.json"], at path: String = "main.json", more: [String: String] = [:]) throws -> PortedTool.Case {
        let code = try String(contentsOfFile: PortedTool.scripts + "/migrate-json-to-jsonl.py", encoding: .utf8)
        return .init(name, [path: json, script: code, ".git/HEAD": "ref: refs/heads/main\n"].merging(more) { $1 }, python: arguments, swift: ["migrate", "json-to-jsonl"] + arguments + written)
    }

    /// The text without the directory of the case.
    private static func masked(_ text: String) -> String { text.replacing(#/[^ ]*/ported-[-0-9A-F]+/[ab]/#, with: "<temporary>") }

    private static let old = """
        {"schema_version": "1.1", "source": {"file": "main.tex", "n": [1.50, 1e3]}, "propositions": [
          {"id": "P001", "text": "a é \\u6f22 \\"b\\"", "cites": [], "x": {}},
          {"id": "P002", "id": "P003", "n": 2.0},  5, "s", null, []
        ], "empty": {}, "none": [], "ü": null}
        """

    // spec-example: ledger-migration / the two versions of the first step write the same
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The two versions split a ledger alike`() throws {
        let cases = [
            try Self.item("main.json", Self.old),
            try Self.item("another name, in a directory", Self.old, ["./d//old.v1.json"], at: "d/old.v1.json"),
            try Self.item("named outputs", Self.old, ["main.json", "--meta-out", "./m.json", "--jsonl-out", "x.txt"]),
            try Self.item("files that are there", Self.old, more: ["main.jsonl": "old\n", "_meta.json": "a longer old file\n\n\n\n"]),
            try Self.item("deleted", Self.old, ["main.json", "--delete-input"]),
            try Self.item("no propositions in the list, and carriage returns", "{\r\n\"propositions\": []\r}\r\n"),
            try Self.item("a hidden name", Self.old, [".json.json"], at: ".json.json"),
            try Self.item("no key", "{\"a\": 1}"),
            try Self.item("no list", "{\"propositions\": {}}", ["main.json", "--delete-input"]),
            try Self.item("a list", "[1]"),
            try Self.item("a string", "\"x\""),
            try Self.item("another suffix", Self.old, ["main.txt"], at: "main.txt"),
            try Self.item("capital letters", Self.old, ["main.JSON"], at: "main.JSON"),
            try Self.item("no suffix", Self.old, ["main"], at: "main"),
            try Self.item("only a suffix", Self.old, [".json"], at: ".json"),
            try Self.item("no file", Self.old, ["no/such.json"]),
            try Self.item("outside the repository", Self.old, ["../../x.json"]),
            try Self.item("the repository itself", Self.old, ["."]),
        ]
        try PortedTool(program: Self.script).expectSame(cases, codes: [0, 1, 2], Self.masked)
    }

    // spec-example: ledger-migration / where the two versions of the first step differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Where the first step differs`() throws {
        let cases: [(PortedTool.Case, Int32, String)] = [
            (try Self.item("not JSON", "{oops"), 1, "error: migration failed: main.json is not JSON\n"),
            (try Self.item("a byte-order mark", "\u{FEFF}{}"), 1, "error: migration failed: main.json is not JSON\n"),
            (try Self.item("a number", "5"), 2, "error: main.json is not a JSON object\n"),
            (try Self.item("a list with the word", "[\"propositions\"]"), 2, "error: main.json is not a JSON object\n"),
            (try Self.item("an output over the input", Self.old, ["main.json", "--jsonl-out", "./main.json"]), 2, "error: the input, --meta-out and --jsonl-out have to be three files\n"),
            (try Self.item("both outputs one file", Self.old, ["main.json", "--jsonl-out", "_meta.json"]), 2, "error: the input, --meta-out and --jsonl-out have to be three files\n"),
            (try Self.item("no directory for an output", Self.old, ["main.json", "--meta-out", "no/m.json"]), 2, "error: cannot write no/m.json: No such file or directory\n"),
        ]
        for ((name, _, swift), (item, code, message)) in zip(try PortedTool(program: Self.script).outcomes(cases.map(\.0)), cases) {
            #expect(swift.stdout.isEmpty && swift.stderr == message && swift.exit == code, "\(name): \(swift.stderr)")
            #expect(swift.files == item.files.mapValues { String(decoding: $0, as: UTF8.self) }, "\(name): a file changed")
        }
    }

    // spec-example: ledger-migration / where the two versions of the first step differ
    @Test func `The repository of the working directory is the limit`() throws {
        let box = try Manuscript(["repo/.git/HEAD": "", "repo/a/x": "", "repo/b/main.json": Self.old, "other/main.json": Self.old, "free/main.json": Self.old])
        let migrate = { (path: String, place: String) in PropositionsCLI.run(["migrate", "json-to-jsonl", path, "--write"], workingDirectory: box.root.appendingPathComponent(place)) }
        #expect(migrate("../b/main.json", "repo/a").exitCode == 0)
        #expect(migrate("../other/main.json", "repo").stderr.first?.hasPrefix("error: input must be inside repo: ") == true)
        // A temporary directory is in no repository, and the working directory is then the limit.
        #expect(migrate("main.json", "free").exitCode == 0)
        #expect(migrate("../other/main.json", "free").exitCode == 2)
        try FileManager.default.createSymbolicLink(atPath: box.root.path + "/repo/link.json", withDestinationPath: "../other/main.json")
        #expect(migrate("link.json", "repo").exitCode == 2, "a link that leads out")
    }

    // MARK: - From P001 to a UUID

    private static func ids(_ name: String, _ files: [String: String], _ inputs: [String], _ more: [String] = ["--out-dir", "out", "--emit-map", "maps/map.json"]) -> PortedTool.Case {
        .init(name, files, python: inputs + more, swift: ["migrate", "ids"] + inputs + more + written)
    }

    private static func row(_ id: String, _ rest: String = "") -> String { "{\"text\": \"é \\u6f22\", \"id\": \(id)\(rest)}\n" }

    // spec-example: ledger-migration / the two versions of the second step write the same
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The two versions give ids alike`() throws {
        let main = Self.row("\"P001\"", ", \"cites\": []") + "\n" + Self.row("\"P0102\"", ", \"n\": 1.50, \"cites\": [\"P001\", \"C001\", \"P001\"], \"z\": 1e3") + Self.row("\"P0011\"", ", \"cites\": null")
        let pilot = Self.row("\"C001\"", ", \"cites\": [\"P0102\"]") + Self.row("\"C002\"", ", \"cites\": [\"P001\", \"C001\"]")
        let cases = [
            Self.ids("one", ["main.jsonl": Self.row("\"P001\"")], ["main.jsonl"]),
            Self.ids("two, which cite each other", ["main.jsonl": main, "s/b.jsonl": pilot], ["main.jsonl", "./s//b.jsonl"]),
            Self.ids("two, the other way round", ["main.jsonl": main, "s/b.jsonl": pilot], ["s/b.jsonl", "main.jsonl"]),
            Self.ids("the map in the working directory", ["main.jsonl": Self.row("\"P001\"")], ["main.jsonl"], ["--emit-map", "map.json", "--out-dir", "a/b/."]),
            Self.ids("over the ledger", ["main.jsonl": Self.row("\"P001\"")], ["main.jsonl"], ["--emit-map", "map.json", "--out-dir", "."]),
            Self.ids("an empty ledger", ["main.jsonl": ""], ["main.jsonl"]),
            Self.ids("digits of another script, and a line feed after the id", ["é.jsonl": Self.row("\"P٣٤٥\"") + Self.row("\"C001\\n\"")], ["é.jsonl"]),
            Self.ids("carriage returns", ["main.jsonl": main.replacingOccurrences(of: "\n", with: "\r\n"), "b.jsonl": pilot], ["main.jsonl", "b.jsonl"]),
            Self.ids("citations that are text", ["main.jsonl": Self.row("\"P001\"", ", \"cites\": \"P001\"")], ["main.jsonl"]),
            Self.ids("citations that are an object", ["main.jsonl": Self.row("\"P001\"", ", \"cites\": {\"P001\": 1, \"P001\": 2}")], ["main.jsonl"]),
            Self.ids("a citation that is a number", ["main.jsonl": Self.row("\"P001\"", ", \"cites\": [5]")], ["main.jsonl"]),
            Self.ids("a citation of nothing", ["a.jsonl": Self.row("\"P001\"", ", \"cites\": [\"P999\"]")], ["a.jsonl"]),
            Self.ids("an id twice", ["main.jsonl": Self.row("\"P001\"") + "\n" + Self.row("\"P001\"")], ["main.jsonl"]),
        ] + ["\"P01\"", "\"p001\"", "\"P001 \"", "\"P001\\n\\n\"", "\"xP001\"", "5", "null", "\"it's\"", "[\"P001\"]"].map { id in
            Self.ids("the id \(id)", ["main.jsonl": Self.row("\"P009\"") + Self.row(id)], ["main.jsonl"])
        } + [Self.ids("no id", ["main.jsonl": "{}\n[1]\n"], ["main.jsonl"])]
        try PortedTool(script: "migrate-prop-id-to-uuid.py").expectSame(cases, codes: [0, 1])
    }

    // spec-example: ledger-migration / where the two versions of the second step differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Where the second step differs`() throws {
        let cases: [(PortedTool.Case, Int32, String)] = [
            (Self.ids("not JSON", ["a.jsonl": "\n// comment\n"], ["a.jsonl"]), 1, "ERROR: line 2 of a.jsonl is not JSON\n"),
            (Self.ids("a list", ["a.jsonl": "[1]\n"], ["a.jsonl"]), 2, "ERROR: a.jsonl:1: not a JSON object\n"),
            (Self.ids("no file", [:], ["a.jsonl"]), 2, "ERROR: cannot read a.jsonl: [Errno 2] No such file or directory: 'a.jsonl'\n"),
            (Self.ids("a citation that is a list", ["a.jsonl": Self.row("\"P001\"", ", \"cites\": [[]]")], ["a.jsonl"]), 2, "ERROR: a.jsonl:1: `cites` is not a list of ids\n"),
            (Self.ids("two of one name", ["a.jsonl": Self.row("\"P001\""), "b/a.jsonl": Self.row("\"P002\"")], ["a.jsonl", "b/a.jsonl"]), 2, "ERROR: a.jsonl and b/a.jsonl would be written to one file, out/a.jsonl\n"),
            (Self.ids("a file in the place of the directory", ["a.jsonl": "", "out": ""], ["a.jsonl"]), 2, "ERROR: cannot write out/a.jsonl: Not a directory\n"),
            // The script has written the first of the two by then.
            (Self.ids("a citation of nothing, in the second ledger", ["a.jsonl": Self.row("\"P001\""), "b.jsonl": Self.row("\"P002\"", ", \"cites\": [\"P999\"]")], ["a.jsonl", "b.jsonl"]), 1, "ERROR: b.jsonl:1: cite 'P999' does not resolve to any prop id\n"),
            (Self.ids("U+2028 in a text", ["a.jsonl": Self.row("\"P001\"", ", \"note\": \"a\u{2028}b\"")], ["a.jsonl"]), 0, ""),
        ]
        for ((name, python, swift), (item, code, message)) in zip(try PortedTool(script: "migrate-prop-id-to-uuid.py").outcomes(cases.map(\.0)), cases) {
            #expect(python.exit == 1, "\(name)")
            #expect(swift.stdout.isEmpty && swift.stderr == message && swift.exit == code, "\(name): \(swift.stderr)")
            if code == 0 { #expect(swift.files["out/a.jsonl"]?.contains("a\u{2028}b") == true) } else {
                #expect(swift.files == item.files.mapValues { String(decoding: $0, as: UTF8.self) }, "\(name): a file changed")
            }
        }
    }

    // spec-example: ledger-migration / every field that holds an id
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Every field that holds an id gets the new one`() throws {
        func id(_ file: String, _ old: String) -> String { UUIDv7.migrated(file: file, id: old) }
        func retired(_ list: String) -> String { ", \"retired\": {\"since\": \"2026-01-01\", \"replaced_by\": \(list), \"reason\": \"P002\"}" }
        let files = [
            "l/main.jsonl": Self.row("\"P001\"", retired("[\"P002\", {\"ledger\": \"../s/pilot.jsonl\", \"id\": \"P001\"}, {\"ledger\": \"gone/x.jsonl\", \"id\": \"P009\"}]"))
                + Self.row("\"P002\"", ", \"cites\": [\"P001\"], \"cited_by_inferred\": [\"C001\", \"P001\"]") + Self.row("\"P003\"", retired("[]")),
            "s/pilot.jsonl": Self.row("\"C001\"", ", \"cites\": [\"P002\", \"P001\"], \"cited_by_inferred\": [\"P001\"]" + retired("[\"P001\"]")) + Self.row("\"P001\""),
            "l/_meta.json": "{\"axioms\": [\"P002\", {\"note\": \"P001\", \"id\": \"P001\", \"n\": 1.50}], \"n\": 1.50}", "s/pilot_meta.json": "{\"schema_version\": \"1.1\"}",
        ]
        let (_, python, swift) = try PortedTool(script: "migrate-prop-id-to-uuid.py").outcomes([Self.ids("", files, ["l/main.jsonl", "s/pilot.jsonl"])])[0]
        #expect(python.files["out/main.jsonl"]?.contains("\"replaced_by\": [\"P002\"") == true, "the script leaves the old ids")
        #expect(swift.exit == 0 && swift.stderr.isEmpty)
        #expect(swift.stdout == "l/main.jsonl:1: replaced_by names gone/x.jsonl#P009, in a ledger that was not given; the id stays, and the path is now ../l/gone/x.jsonl\n")
        let main = id("main.jsonl", "P002"), pilot = id("pilot.jsonl", "P001")
        #expect(swift.files["out/main.jsonl"] == """
            {"text": "é 漢", "id": "\(id("main.jsonl", "P001"))", "retired": {"since": "2026-01-01", "replaced_by": ["\(main)", {"ledger": "pilot.jsonl", "id": "\(pilot)"}, {"ledger": "../l/gone/x.jsonl", "id": "P009"}], "reason": "P002"}}
            {"text": "é 漢", "id": "\(main)", "cites": ["\(id("main.jsonl", "P001"))"], "cited_by_inferred": ["\(id("pilot.jsonl", "C001"))", "\(id("main.jsonl", "P001"))"]}
            {"text": "é 漢", "id": "\(id("main.jsonl", "P003"))", "retired": {"since": "2026-01-01", "replaced_by": [], "reason": "P002"}}

            """)
        // An id without a ledger is one of the ledger it stands in, whichever was given first.
        #expect(swift.files["out/pilot.jsonl"]?.contains("\"cites\": [\"\(main)\", \"\(pilot)\"], \"cited_by_inferred\": [\"\(pilot)\"], \"retired\": {\"since\": \"2026-01-01\", \"replaced_by\": [\"\(pilot)\"]") == true)
        #expect(python.files["out/pilot.jsonl"]?.contains("\"cites\": [\"\(main)\", \"\(id("main.jsonl", "P001"))\"]") == true, "the script takes the first ledger that has the id")
        #expect(swift.files["out/_meta.json"] == """
            {
              "axioms": [
                "\(main)",
                {
                  "note": "P001",
                  "id": "\(id("main.jsonl", "P001"))",
                  "n": 1.5
                }
              ],
              "n": 1.5
            }

            """)
        #expect(swift.files["out/pilot_meta.json"] == nil, "metadata without axioms have no id")
        #expect(swift.files["l/main.jsonl"] == files["l/main.jsonl"] && swift.files["l/_meta.json"] == files["l/_meta.json"])
    }

    // spec-example: ledger-migration / every field that holds an id
    @Test func `An id that no ledger has stops the command in every field`() throws {
        func retired(_ list: String) -> String { ", \"retired\": {\"replaced_by\": \(list)}" }
        let cases: [(String, String, Int32, String)] = [
            (", \"cited_by_inferred\": [\"P009\"]", "{}", 1, "b.jsonl:1: cited_by_inferred 'P009' does not resolve to any prop id"),
            (retired("[\"P009\"]"), "{}", 1, "b.jsonl:1: replaced_by 'P009' does not resolve to any prop id"),
            (retired("[{\"ledger\": \"./a.jsonl\", \"id\": \"P009\"}]"), "{}", 1, "b.jsonl:1: replaced_by './a.jsonl#P009' does not resolve to any prop id"),
            (retired("\"P001\""), "{}", 2, "b.jsonl:1: `replaced_by` is not a list of ids"),
            (retired("[5]"), "{}", 2, "b.jsonl:1: `replaced_by` holds a value that is neither an id nor {\"ledger\", \"id\"}"),
            ("", "{\"axioms\": [\"P009\"]}", 1, "b_meta.json: axiom 'P009' does not resolve to any prop id"),
            ("", "{\"axioms\": [{\"id\": \"P001\"}]}", 1, "b_meta.json: axiom 'P001' does not resolve to any prop id"),
            ("", "{\"axioms\": [{\"note\": \"P003\"}]}", 2, "b_meta.json: an item of `axioms` has no id"),
            ("", "{\"axioms\": 5}", 2, "b_meta.json: `axioms` is not a list of ids"), ("", "{oops", 1, "b_meta.json is not JSON"),
        ]
        for (more, meta, code, message) in cases {
            let place = try Place(["a.jsonl": Self.one, "b.jsonl": Self.row("\"P003\"", more), "b_meta.json": meta])
            let before = try place.files()
            #expect(place.run("ids", "a.jsonl", "b.jsonl", "--out-dir", ".", "--emit-map", "map.json", "--write") == CommandResult(stderr: ["ERROR: " + message], exitCode: code))
            #expect(try place.files() == before)
        }
        // In place, the metadata are an input as the ledger is, and need no --replace.
        let place = try Place(["main.jsonl": Self.one, "_meta.json": "{\"axioms\": [\"P001\"]}"])
        #expect(place.run("ids", "main.jsonl", "--out-dir", ".", "--emit-map", "map.json").stdout.dropFirst().first == "would write _meta.json (axioms: 1), in the place of the input")
        #expect(place.run("ids", "main.jsonl", "--out-dir", ".", "--emit-map", "map.json", "--write") == CommandResult(exitCode: 0))
        #expect(try place.files()["_meta.json"]?.contains(UUIDv7.migrated(file: "main.jsonl", id: "P001")) == true)
    }

    // spec-example: ledger-migration / an id of several ledgers
    @Test(arguments: [", \"cites\": [\"P002\", \"P001\"]", ", \"cited_by_inferred\": [\"P001\"]", ", \"retired\": {\"replaced_by\": [\"P001\"]}"])
    func `An id that two other ledgers have stops the command`(_ field: String) throws {
        let place = try Place(["a.jsonl": Self.one, "b.jsonl": Self.row("\"P001\""), "c.jsonl": Self.row("\"P003\"", field)])
        let before = try place.files(), word = field.contains("replaced_by") ? "replaced_by" : field.contains("cites") ? "cite" : "cited_by_inferred"
        for more in [[], ["--write"]] {
            #expect(PropositionsCLI.run(["migrate", "ids", "a.jsonl", "b.jsonl", "c.jsonl", "--out-dir", "out", "--emit-map", "map.json"] + more, workingDirectory: place.box.root)
                == CommandResult(stderr: ["ERROR: c.jsonl:1: \(word) 'P001' is an id of several ledgers: a.jsonl, b.jsonl"], exitCode: 1))
        }
        #expect(try place.files() == before)
        // The ledger that holds the field is asked first.
        #expect(place.run("ids", "b.jsonl", "c.jsonl", "--out-dir", "out", "--emit-map", "map.json").exitCode == (field.contains("P002") ? 1 : 0))
    }

    // spec-example: ledger-migration / the way to a ledger that was not given
    @Test func `The path to another ledger leads to the same file from the new place`() throws {
        let item = { (path: String) in Self.row("\"P001\"", ", \"retired\": {\"replaced_by\": [{\"ledger\": \"\(path)\", \"id\": \"Q\"}]}") }
        for (path, out, new) in [("x.jsonl", "l", "x.jsonl"), ("./x.jsonl", "l/.", "./x.jsonl"), ("x.jsonl", "l/v7", "../x.jsonl"), ("../s/x.jsonl", "l/v7", "../../s/x.jsonl"),
                                 ("../s/x.jsonl", "k", "../s/x.jsonl"), ("../s/x.jsonl", "s", "../s/x.jsonl"), ("../l/x.jsonl", "link", "../../l/x.jsonl"), ("x.jsonl", "link", "../../l/x.jsonl"), ("gone/../x.jsonl", "k", "../l/x.jsonl")] {
            let place = try Place(["l/main.jsonl": item(path), "l/x.jsonl": "", "s/x.jsonl": "", "deep/er/y": ""])
            try place.link("link", to: "deep/er")
            let result = place.run("ids", "l/main.jsonl", "--out-dir", out, "--emit-map", "map.json", "--write")
            let note = "l/main.jsonl:1: replaced_by names \(path)#Q, in a ledger that was not given; the id stays" + (new == path ? "" : ", and the path is now \(new)")
            #expect(result == CommandResult(stdout: [note], exitCode: 0), "\(path) \(out)")
            let written = try String(contentsOfFile: place.root + "/" + out + "/main.jsonl", encoding: .utf8)
            #expect(written.contains("{\"ledger\": \"\(new)\", \"id\": \"Q\"}"), "\(path) \(out): \(written)")
        }
    }

    // MARK: - What is not written

    /// A directory with files, a run in it, and what it holds afterwards.
    private final class Place {
        let box: Manuscript
        init(_ files: [String: String]) throws { box = try Manuscript(files.merging([".git/HEAD": ""]) { $1 }) }
        var root: String { box.root.path }
        func run(_ arguments: String...) -> CommandResult { PropositionsCLI.run(["migrate"] + arguments, workingDirectory: box.root) }
        func files() throws -> [String: String] { try PortedTool.files(below: box.root) }
        func link(_ name: String, to target: String) throws { try FileManager.default.createSymbolicLink(atPath: root + "/" + name, withDestinationPath: target) }
        func hardLink(_ name: String, to target: String) throws { try FileManager.default.linkItem(atPath: root + "/" + target, toPath: root + "/" + name) }
    }

    private static let one = Self.row("\"P001\"") + Self.row("\"P002\"", ", \"cites\": [\"P001\"]")

    // spec-example: ledger-migration / a run without --write
    @Test func `Without --write the commands only say what they would write`() throws {
        let place = try Place(["main.json": Self.old, "_meta.json": "old\n", "a.jsonl": Self.one, "out/b.jsonl": "old\n", "b.jsonl": Self.one])
        let before = try place.files()
        #expect(place.run("json-to-jsonl", "main.json", "--delete-input") == CommandResult(stdout: [
            "would write main.jsonl (propositions: 6)", "would write _meta.json (metadata keys: 5), in the place of the file that is there (only with --replace)",
            "would delete main.json", "nothing was written; --write writes"], exitCode: 0))
        #expect(place.run("ids", "a.jsonl", "b.jsonl", "--out-dir", "out", "--emit-map", "maps/map.json") == CommandResult(stdout: [
            "would write out/a.jsonl (propositions: 2)", "would write out/b.jsonl (propositions: 2), in the place of the file that is there (only with --replace)",
            "would write maps/map.json (the list of old and new ids)", "nothing was written; --write writes"], exitCode: 0))
        #expect(place.run("ids", "a.jsonl", "--out-dir", ".", "--emit-map", "map.json").stdout.first == "would write a.jsonl (propositions: 2), in the place of the input")
        #expect(try place.files() == before)
        #expect(PythonFiles.kind(place.root + "/maps") == nil, "no directory either")
        // The input is checked all the same.
        #expect(place.run("ids", "a.jsonl", "_meta.json", "--out-dir", "new", "--emit-map", "map.json").exitCode == 1)
    }

    // spec-example: ledger-migration / a file that is there
    @Test func `A file that is there is replaced only with --replace`() throws {
        let place = try Place(["main.json": Self.old, "main.jsonl": "old\n", "a.jsonl": Self.one, "out/a.jsonl": "old\n", "map.json": "old\n"])
        let before = try place.files()
        #expect(place.run("json-to-jsonl", "main.json", "--write", "--delete-input") == CommandResult(stderr: ["error: already there: main.jsonl; only --replace writes over a file"], exitCode: 2))
        #expect(place.run("ids", "a.jsonl", "--out-dir", "out", "--emit-map", "map.json", "--write")
            == CommandResult(stderr: ["ERROR: already there: out/a.jsonl, map.json; only --replace writes over a file"], exitCode: 2))
        #expect(try place.files() == before)
        // Its own place is the one that a ledger may take without being asked.
        #expect(place.run("ids", "a.jsonl", "--out-dir", ".", "--emit-map", "new.json", "--write").exitCode == 0)
        #expect(try place.files()["a.jsonl"]?.contains("P001") == false)
        // The input is deleted after the others were written.
        #expect(place.run("json-to-jsonl", "main.json", "--write", "--replace", "--delete-input").stdout.last == "✓ deleted main.json")
        let after = try place.files()
        #expect(after["main.json"] == nil && after["main.jsonl"]?.components(separatedBy: "\n").count == 7 && after["_meta.json"] != nil)
    }

    // spec-example: ledger-migration / one file under two names
    @Test func `A ledger is not written over under another name`() throws {
        let place = try Place(["main.json": Self.old, "a.jsonl": Self.one, "b.jsonl": Self.row("\"P003\""), "s/A.jsonl": Self.row("\"P004\""), "out/x": "", "two/a.jsonl": "", "own/x": ""])
        try place.hardLink("hard.json", to: "main.json")
        try place.link("soft.json", to: "main.json")
        try place.hardLink("out/a.jsonl", to: "b.jsonl")
        try place.hardLink("own/map.json", to: "a.jsonl")
        try place.link("again", to: "new")
        let before = try place.files(), three = "error: the input, --meta-out and --jsonl-out have to be three files"
        let ignores = Self.ignoresCase(place.box.root)
        var names = [("hard.json", "m.json"), ("soft.json", "m.json"), ("x.jsonl", "hard.json"), ("x.jsonl", "x.jsonl"), ("x.jsonl", "X.jsonl"), ("New/x.jsonl", "new/X.jsonl")]
        if ignores { names += [("Main.json", "m.json"), ("x.jsonl", "MAIN.json")] }
        for (jsonl, meta) in names {
            #expect(place.run("json-to-jsonl", "main.json", "--jsonl-out", jsonl, "--meta-out", meta, "--write", "--replace", "--delete-input") == CommandResult(stderr: [three], exitCode: 2), "\(jsonl) \(meta)")
        }
        func ids(_ inputs: [String], _ out: String, _ map: String) -> [String] {
            let result = PropositionsCLI.run(["migrate", "ids"] + inputs + ["--out-dir", out, "--emit-map", map, "--write", "--replace"], workingDirectory: place.box.root)
            return result.exitCode == 2 && result.stdout.isEmpty ? result.stderr : ["\(result.exitCode)"]
        }
        #expect(ids(["a.jsonl", "s/A.jsonl"], "new", "map.json") == ["ERROR: a.jsonl and s/A.jsonl would be written to one file, new/A.jsonl"])
        #expect(ids(["a.jsonl", "b.jsonl"], "out", "map.json") == ["ERROR: a.jsonl would be written over the input b.jsonl"])
        let map = { (path: String) in ["ERROR: --emit-map names a file that the command reads or writes: \(path)"] }
        #expect(ids(["a.jsonl"], "new", "a.jsonl") == map("a.jsonl"))
        #expect(ids(["a.jsonl"], "new", "own/map.json") == map("a.jsonl"))
        #expect(ids(["a.jsonl"], "new", "new/a.jsonl") == map("new/a.jsonl"))
        #expect(ids(["a.jsonl"], "new", "again/A.JSONL") == map("new/a.jsonl"))
        #expect(try place.files() == before)
        #expect(PythonFiles.kind(place.root + "/new") == nil)
    }

    // spec-example: ledger-migration / a destination that is a link
    @Test func `Nothing is written through a link`() throws {
        let place = try Place(["repo/.git/HEAD": "", "repo/main.json": Self.old, "repo/deep/x": "", "repo/a.jsonl": Self.one, "away/kept.jsonl": "kept\n", "away/a": ""])
        try place.link("repo/main.jsonl", to: "../away/kept.jsonl")
        try place.link("repo/deep/main.jsonl", to: "nowhere.jsonl")
        try place.link("away/main.json", to: "../repo/main.json")
        try place.link("repo/out", to: "../away")
        try place.link("away/a.jsonl", to: "kept.jsonl")
        let before = try place.files()
        func run(_ arguments: String...) -> CommandResult {
            PropositionsCLI.run(["migrate"] + arguments + ["--write", "--replace"], workingDirectory: place.box.root.appendingPathComponent("repo"))
        }
        // The default output is a link that leads out of the repository.
        #expect(run("json-to-jsonl", "main.json").stderr.first?.hasPrefix("error: main.jsonl leads out of the repository ") == true)
        #expect(run("json-to-jsonl", "main.json", "--jsonl-out", "deep/main.jsonl").stderr == ["error: cannot write deep/main.jsonl: it is a symbolic link"])
        #expect(run("json-to-jsonl", "main.json", "--jsonl-out", "main.jsonl").stderr == ["error: cannot write main.jsonl: it is a symbolic link"])
        // The input is a link into the repository, and its directory is not in it.
        #expect(run("json-to-jsonl", "../away/main.json", "--delete-input").stderr.first?.hasPrefix("error: ../away/_meta.json leads out of the repository ") == true)
        #expect(run("ids", "a.jsonl", "--out-dir", "out", "--emit-map", "map.json").stderr == ["ERROR: cannot write out/a.jsonl: it is a symbolic link"])
        #expect(run("ids", "a.jsonl", "--out-dir", "new", "--emit-map", "main.jsonl").stderr == ["ERROR: cannot write main.jsonl: it is a symbolic link"])
        #expect(try place.files() == before)
    }

    // spec-example: ledger-migration / a run without --write finds what would stop the writing
    @Test func `The run without --write refuses what cannot be written`() throws {
        let place = try Place(["a.jsonl": Self.one, "shut/x": "", "full/a.jsonl": Self.one, "file": "", "main.json": Self.old, "shut/main.json": Self.old])
        try place.link("nowhere", to: "none/at/all")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: place.root + "/shut")
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.root + "/shut") }
        let before = try place.files()
        let refused: [(String, String, String)] = [
            ("new", "new", "cannot write new: another file is to be written below it"),
            ("new/v7", "new", "cannot write new: another file is to be written below it"),
            ("new", "new/a.jsonl/map.json", "cannot write new/a.jsonl: another file is to be written below it"),
            ("full", "full", "cannot write full: Is a directory"),
            ("full", "full/a.jsonl/map.json", "cannot write full/a.jsonl/map.json: Not a directory"),
            ("new", "file/map.json", "cannot write file/map.json: Not a directory"),
            ("shut", "map.json", "cannot write shut/a.jsonl: Permission denied"), ("shut/new", "map.json", "cannot write shut/new/a.jsonl: Permission denied"),
            ("new", "shut/map.json", "cannot write shut/map.json: Permission denied"), ("new", "shut/deep/map.json", "cannot write shut/deep/map.json: Permission denied"),
        ]
        for (out, map, message) in refused {
            for more in [[], ["--write"], ["--write", "--replace"]] {
                let result = PropositionsCLI.run(["migrate", "ids", "a.jsonl", "--out-dir", out, "--emit-map", map] + more, workingDirectory: place.box.root)
                #expect(result == CommandResult(stderr: ["ERROR: " + message], exitCode: 2), "\(out) \(map) \(more)")
            }
        }
        for more in [[], ["--write", "--replace"]] {
            func first(_ arguments: [String]) -> CommandResult { PropositionsCLI.run(["migrate", "json-to-jsonl"] + arguments + more, workingDirectory: place.box.root) }
            #expect(first(["main.json", "--jsonl-out", "shut/main.jsonl"]) == CommandResult(stderr: ["error: cannot write shut/main.jsonl: Permission denied"], exitCode: 2))
            #expect(first(["main.json", "--jsonl-out", "new/main.jsonl"]) == CommandResult(stderr: ["error: cannot write new/main.jsonl: No such file or directory"], exitCode: 2))
            #expect(first(["shut/main.json", "--jsonl-out", "m.jsonl", "--meta-out", "m.json", "--delete-input"]) == CommandResult(stderr: ["error: cannot delete shut/main.json: Permission denied"], exitCode: 2))
        }
        #expect(try place.files() == before)
        #expect(PythonFiles.kind(place.root + "/new") == nil, "no directory was made")
        #expect(place.run("ids", "a.jsonl", "--out-dir", "nowhere/deep", "--emit-map", "map.json", "--write").exitCode == 0, "a link to a directory that is made")
        #expect(PythonFiles.kind(place.root + "/none/at/all/deep/a.jsonl") == .file)
    }

    // spec-example: ledger-migration / a file that cannot be put in place
    @Test func `When a later file cannot be put in place, the earlier ones are put back`() throws {
        let place = try Place(["map.json": "old map\n", "a.jsonl": "old a\n", "b.jsonl": "old b\n"]), before = try place.files()
        func files() throws -> [(target: ToolFiles.Target, text: String)] {
            var found: [(target: ToolFiles.Target, text: String)] = []
            for name in ["map.json", "new.jsonl", "a.jsonl", "b.jsonl"] { found.append((try ToolFiles.target(name, place.box.root), "new \(name)\n")) }
            return found
        }
        func message(_ rename: ToolFiles.Rename) throws -> String {
            let files = try files()
            do throws(ToolStop) { try ToolFiles.write(files, rename: rename); return "" } catch { return error.message }
        }
        for stop in ["/map.json", "/new.jsonl", "/a.jsonl", "/b.jsonl"] {
            var stopped = false
            let found = try message { from, to in
                if to.hasSuffix(stop), !stopped { stopped = true; return ENOSPC }
                return rename(from, to) == 0 ? nil : errno
            }
            #expect(found == "cannot write \(stop.dropFirst()): No space left on device; nothing was changed")
            #expect(try place.files() == before, "\(stop)")
        }
        // When it cannot be put back either, the message says where the earlier file is, and that file stays.
        let found = try message { from, to in to.hasSuffix("/b.jsonl") || (to.hasSuffix("/map.json") && (try? String(contentsOfFile: from, encoding: .utf8)) == "old map\n") ? EIO : rename(from, to) == 0 ? nil : errno }
        let kept = try #require(found.components(separatedBy: " ").last)
        #expect(found == "cannot write b.jsonl: Input/output error; map.json is the new one, and the one before it is \(kept)")
        #expect(try String(contentsOfFile: kept, encoding: .utf8) == "old map\n")
        let after = try place.files()
        #expect(after["map.json"] == "new map.json\n" && after["a.jsonl"] == "old a\n" && after["new.jsonl"] == nil && after.count == before.count + 1)
    }

    private static let binary = repositoryRoot.appendingPathComponent(".build/debug/propositions").path

    // spec-example: ledger-migration / a write that the disk refuses
    @Test(.enabled(if: FileManager.default.isExecutableFile(atPath: binary))) func `A write that fails leaves every file as it was`() throws {
        let rows = (1...200).map { "{\"id\": \"P\(String($0 + 1000).dropFirst())\", \"text\": \"\(String(repeating: "x", count: 200))\"}" }
        let place = try Place(["main.json": "{\"m\": 1, \"propositions\": [\(rows.joined(separator: ", "))]}", "main.jsonl": "old\n", "_meta.json": "old\n",
                               "a.jsonl": rows.joined(separator: "\n") + "\n", "new.jsonl": "", "main.tex": "Text.\n"])
        let before = try place.files()
        for arguments in [["migrate", "json-to-jsonl", "main.json", "--write", "--replace", "--delete-input"], ["migrate", "ids", "a.jsonl", "--out-dir", ".", "--emit-map", "map.json", "--write"],
                          ["extract", "merge", "--jsonl", "a.jsonl", "--new", "new.jsonl", "--out", "main.jsonl", "--tex", "main.tex", "--line", "1"], ["assign-ids", "a.jsonl", "--out", "b.jsonl"]] {
            let process = Process(), errors = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            // No file may grow beyond 4 KiB.
            process.arguments = ["-c", "trap '' XFSZ; ulimit -f 8; exec \"$@\"", "limit", Self.binary] + arguments
            process.currentDirectoryURL = place.box.root
            process.standardOutput = FileHandle.nullDevice
            process.standardError = errors
            try process.run()
            let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            #expect(process.terminationStatus == 2 && message.contains("the system could not write it whole, and nothing was changed"), "\(arguments): \(message)")
            #expect(try place.files() == before, "\(arguments)")
        }
    }

    @Test func `The ids are of version 7`() {
        #expect(TschemaCheck.isUUID7(UUIDv7.migrated(file: "main.jsonl", id: "P001")))
    }
}
