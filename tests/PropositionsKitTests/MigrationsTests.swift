import Foundation
import Testing
@testable import PropositionsKit

/// `propositions migrate json-to-jsonl` and `migrate ids`, the ports of migrate-json-to-jsonl.py and
/// migrate-prop-id-to-uuid.py (issue 328).
struct MigrationsTests {
    // MARK: - From one object to lines

    private static let script = "tools/scripts/migrate-json-to-jsonl.py"

    /// The script judges by the repository that it stands in, the command by the one of the working directory:
    /// here both are the directory of the case.
    private static func item(_ name: String, _ json: String, _ arguments: [String] = ["main.json"], at path: String = "main.json", more: [String: String] = [:]) throws -> PortedTool.Case {
        let code = try String(contentsOfFile: PortedTool.scripts + "/migrate-json-to-jsonl.py", encoding: .utf8)
        return .init(name, [path: json, script: code, ".git/HEAD": "ref: refs/heads/main\n"].merging(more) { $1 }, python: arguments, swift: ["migrate", "json-to-jsonl"] + arguments)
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
        let migrate = { (path: String, place: String) in PropositionsCLI.run(["migrate", "json-to-jsonl", path], workingDirectory: box.root.appendingPathComponent(place)) }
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
        .init(name, files, python: inputs + more, swift: ["migrate", "ids"] + inputs + more)
    }

    private static func row(_ id: String, _ rest: String = "") -> String { "{\"text\": \"é \\u6f22\", \"id\": \(id)\(rest)}\n" }

    // spec-example: ledger-migration / the two versions of the second step write the same
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The two versions give ids alike`() throws {
        let main = Self.row("\"P001\"", ", \"cites\": []") + "\n" + Self.row("\"P0102\"", ", \"n\": 1.50, \"cites\": [\"P001\", \"C001\", \"P001\"], \"z\": 1e3") + Self.row("\"P0011\"", ", \"cites\": null")
        let pilot = Self.row("\"C001\"", ", \"cites\": [\"P0102\"]") + Self.row("\"P001\"", ", \"cites\": [\"P001\", \"C001\"]")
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
            Self.ids("a citation of nothing, in the second ledger", ["a.jsonl": Self.row("\"P001\""), "b.jsonl": Self.row("\"P001\"") + Self.row("\"P002\"", ", \"cites\": [\"P999\"]")], ["a.jsonl", "b.jsonl"]),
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
            (Self.ids("two of one name", ["a.jsonl": Self.row("\"P001\""), "b/a.jsonl": Self.row("\"P002\"")], ["a.jsonl", "b/a.jsonl"]), 2, "ERROR: two ledgers have the name a.jsonl\n"),
            (Self.ids("a file in the place of the directory", ["a.jsonl": "", "out": ""], ["a.jsonl"]), 2, "ERROR: cannot make the directory out\n"),
        ]
        for ((name, python, swift), (_, code, message)) in zip(try PortedTool(script: "migrate-prop-id-to-uuid.py").outcomes(cases.map(\.0)), cases) {
            #expect(python.exit == 1, "\(name)")
            #expect(swift.stdout.isEmpty && swift.stderr == message && swift.exit == code, "\(name): \(swift.stderr)")
        }
    }

    @Test func `The ids are of version 7`() {
        #expect(TschemaCheck.isUUID7(UUIDv7.migrated(file: "main.jsonl", id: "P001")))
    }
}
