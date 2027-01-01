import Foundation
import Testing
@testable import PropositionsKit

/// `propositions assign-ids`, the port of assign-prop-ids.py (issue 328).
struct AssignIDsTests {
    private static let existing = "0190a000-0000-7000-8000-000000000001"

    // spec-example: proposition-extraction / a volume that cannot rename without replacing
    @Test func `Where a file cannot be moved without replacing another, it is made under its name`() throws {
        let box = try Manuscript(["there.jsonl": "old\n"])
        func create(_ name: String, _ text: String = "new\n", _ code: Int32 = ENOTSUP) throws(ToolStop) -> Bool {
            try ToolFiles.create(text, at: name, box.root) { _, _ in code }
        }
        // exFAT and FAT32 answer so.
        #expect(try create("out.jsonl"))
        #expect(try create("there.jsonl") == false)
        #expect(throws: ToolStop.self) { try create("other.jsonl", "new\n", EIO) }
        #expect(try PortedTool.files(below: box.root) == ["there.jsonl": "old\n", "out.jsonl": "new\n"])
    }

    private static func item(_ name: String, _ text: String, _ arguments: [String] = ["in.jsonl"], more: [String: String] = [:]) -> PortedTool.Case {
        .init(name, ["in.jsonl": text].merging(more) { $1 }, python: arguments, swift: ["assign-ids"] + arguments)
    }

    /// The text without what is random and without the words of Python's JSON reader: each new id is named by the
    /// order in which the new ids first occur.
    private static func masked(_ text: String) -> String {
        var names: [String: String] = [:]
        return text.replacing(#/[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}/#) { match in
            let id = String(match.output)
            if id.hasPrefix("0190a000") { return id }
            if names[id] == nil { names[id] = "<new \(names.count + 1)>" }
            return names[id]!
        }.replacing(#/(invalid JSON) \(.*\)/#) { String($0.output.1) }
    }

    private static func row(_ id: String, cites: String? = nil, more: String = "") -> String {
        "{\"id\": \(id)" + (cites.map { ", \"cites\": \($0)" } ?? "") + more + "}"
    }

    // spec-example: proposition-extraction / the two versions give ids alike
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The two versions print and write the same`() throws {
        let three = [Self.row("\"tmp:a\""), Self.row("\"tmp:b\""), Self.row("\"tmp:c\"", cites: "[\"tmp:a\", \"\(Self.existing)\", 5, null, [\"tmp:a\"]]")].joined(separator: "\n") + "\n"
        let known = Self.row("\"\(Self.existing)\"", more: ", \"text\": \"漢字 \\\\citep{x}\",  \"n\": 1.50")
        let cases: [PortedTool.Case] = [
            Self.item("three", three),
            Self.item("three, to a file", three, ["in.jsonl", "--out", "out.jsonl"]),
            Self.item("no line end at the end", String(three.dropLast())),
            Self.item("an empty file", ""),
            Self.item("an empty file, to a file", "", ["in.jsonl", "--out", "out.jsonl"]),
            Self.item("empty lines only", "\n  \n"),
            Self.item("comments and empty lines", "// head\n\n" + Self.row("\"tmp:a\"") + "\n   \n\u{3000}// tail\n"),
            Self.item("carriage returns", three.replacingOccurrences(of: "\n", with: "\r\n") + "// x\r\r\n"),
            Self.item("no temporary id", known + "\n"),
            Self.item("numbers, letters and the order of keys", Self.row("\"tmp:a\"", more: ", \"z\": [1.50, 1e3, -0, -0.0, 1E-7, 12345678901234567890123, 1e400, true, null], \"a\": {\"é\": \"漢\\u00e9\\u2028\\u007f\\/\\u0001\\ud83d\\ude00\"}, \"b\": {}, \"c\": []")),
            Self.item("a key written twice", "{\"id\": \"tmp:a\", \"x\": 1, \"id\": \"tmp:b\", \"x\": 2}\n"),
            Self.item("a citation of a later line", Self.row("\"tmp:a\"", cites: "[\"tmp:b\"]") + "\n" + Self.row("\"tmp:b\"")),
            Self.item("ids that are not strings", "{\"x\": 1}\n{\"id\": 5}\n{\"id\": null, \"cites\": []}\n{\"id\": [\"tmp:a\"]}\n"),
            Self.item("another separator of Unicode inside a line", Self.row("\"tmp:a\"", more: ", \"text\": \"a\u{2028}b\"")),
            Self.item("a citation that resolves to nothing", Self.row("\"tmp:a\"", cites: "[\"tmp:z\"]"), ["in.jsonl", "--out", "out.jsonl"]),
            Self.item("an id twice", Self.row("\"tmp:a\"") + "\n" + Self.row("\"tmp:a\"")),
            Self.item("no name", Self.row("\"tmp:\"")),
            Self.item("a space in the name", Self.row("\"tmp:a b\\n\"")),
            Self.item("a letter outside ASCII, cited", Self.row("\"tmp:a\"", cites: "[\"tmp:é'\"]")),
            Self.item("not JSON", "\n{not json}\n"),
            Self.item("white space that JSON does not know", "\u{A0}{}\n"),
            Self.item("a byte-order mark", "\u{FEFF}{}\n"),
            Self.item("a list", "[1, 2]\n"),
            Self.item("citations that are no list", Self.row("\"tmp:a\"", cites: "\"tmp:a\"")),
            Self.item("citations that are null", Self.row("\"tmp:a\"", cites: "null")),
            Self.item("no input", "", ["no/./such.jsonl"]),
            Self.item("the input is a directory", "", ["."]),
            Self.item("the output is there", three, ["in.jsonl", "--out", "old.jsonl"], more: ["old.jsonl": "old\n"]),
            Self.item("the output is the input", three, ["in.jsonl", "--out", "./x/../in.jsonl"], more: ["x/y": ""]),
        ]
        try PortedTool(script: "assign-prop-ids.py").expectSame(cases, codes: [0, 1, 2], Self.masked)
    }

    // spec-example: proposition-extraction / the two versions give ids alike
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The two versions print the same for generated files`() throws {
        var dice = PythonToolRuns.Dice(state: 328)
        let cases = (0..<200).map { index in
            let names = (0..<6).map { "\"tmp:\("abcdef".dropFirst($0).prefix(1))\"" } + ["\"\(Self.existing)\"", "\"é\"", "7"]
            let wrong = dice.hits(4)
            let rows = (0..<dice.number(0...6)).map { line in
                if dice.hits(6) { return dice.one(of: ["", " ", "// tmp:a", "\t//"]) }
                let id = wrong ? dice.one(of: names) : names[line]
                let cites = (0..<dice.number(0...3)).map { _ in dice.one(of: wrong ? names : Array(names.suffix(3))) }.joined(separator: ", ")
                return Self.row(id, cites: dice.hits(3) ? nil : "[\(cites)]", more: dice.one(of: ["", ", \"text\": \"a \\\"b\\\" é\"", ",\"n\":1.0", ", \"o\": {\"k\": [1, {}]}"]))
            }
            return Self.item("\(index): \(rows)", rows.joined(separator: dice.one(of: ["\n", "\r\n"])) + dice.one(of: ["", "\n"]))
        }
        try PortedTool(script: "assign-prop-ids.py").expectSame(cases, codes: [0, 1], Self.masked)
    }

    // spec-example: proposition-extraction / the same numbers give the same ids
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The same clock and the same random numbers give the same ids`() throws {
        // The clock stands still, goes on, and is set back; the counter starts near its end, so that it overflows.
        let times: [UInt64] = Array(repeating: 1_800_000_000_000, count: 5000) + [1_800_000_000_003, 1_800_000_000_001, 1_800_000_000_900, 281_474_976_710_655]
        let starts: [UInt64] = [0x7FF, 0, 5, 0x123, 9, 77], bits: [UInt64] = [0, 1, 1 << 62 - 1, 0x0123_4567_89AB_CDEF]
        let python = try #require(try ParityTests().python("""
            import importlib.util, itertools
            spec = importlib.util.spec_from_file_location('a', 'plugins/propositions/scripts/assign-prop-ids.py')
            a = importlib.util.module_from_spec(spec); spec.loader.exec_module(a)
            times, starts, bits = json.load(sys.stdin)
            clock, start, bit = iter(times), itertools.cycle(starts), itertools.cycle(map(int, bits))
            a.time = type('T', (), {'time_ns': staticmethod(lambda: next(clock) * 1_000_000)})
            a.secrets = type('S', (), {'randbelow': staticmethod(lambda n: next(start)), 'randbits': staticmethod(lambda n: next(bit))})
            made = a.UuidV7Generator()
            print(json.dumps([made.next() for _ in times]))
            """, input: [times, starts, bits.map(String.init)]) as? [String])
        var source = UUIDv7.Source(), clock = times.makeIterator(), start = 0, bit = 0
        source.clock = { clock.next()! }
        source.start = { start += 1; return starts[(start - 1) % starts.count] }
        source.random = { bit += 1; return bits[(bit - 1) % bits.count] }
        let swift = times.map { _ in source.next() }
        #expect(swift == python)
        #expect(zip(swift, swift.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test func `The ids of one run increase and are of version 7`() {
        var source = UUIDv7.Source()
        let ids = (0..<5000).map { _ in source.next() }
        #expect(ids.allSatisfy(TschemaCheck.isUUID7))
        #expect(zip(ids, ids.dropFirst()).allSatisfy { $0 < $1 })
    }

    // spec-example: proposition-extraction / where the two versions of the ids differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Where Python stops with an error of its own, the command says what is wrong`() throws {
        var bytes = Self.item("not UTF-8", "")
        bytes.files["in.jsonl"] = Data([0x7B, 0xFF])
        let cases: [(PortedTool.Case, Int32, String)] = [
            (bytes, 2, "error: cannot read in.jsonl: 'utf-8' codec can't decode byte 0xff in position 1: invalid start byte\n"),
            (Self.item("no directory", Self.row("\"tmp:a\""), ["in.jsonl", "--out", "no/out.jsonl"]), 2, "error: cannot write no/out.jsonl: No such file or directory\n"),
        ]
        for ((_, python, swift), (_, code, message)) in zip(try PortedTool(script: "assign-prop-ids.py").outcomes(cases.map(\.0)), cases) {
            #expect(python.stderr == PortedTool.traceback && python.exit == 1)
            #expect(swift.stdout.isEmpty && swift.stderr == message && swift.exit == code && swift.files == python.files)
        }
        for text in ["{\"id\": \"tmp:a\", \"x\": NaN}", "{\"id\": \"tmp:a\", \"x\": \"\\ud800\"}", "{\"x\": 1e9999999999999999}"] {
            let box = try Manuscript(["in.jsonl": text])
            #expect(PropositionsCLI.run(["assign-ids", "in.jsonl"], workingDirectory: box.root) == CommandResult(stderr: ["error: line 1: invalid JSON"], exitCode: 1))
        }
    }

    @Test func `A link to nothing is taken for a file that is there`() throws {
        let box = try Manuscript(["in.jsonl": "{}\n"])
        try FileManager.default.createSymbolicLink(atPath: box.root.path + "/out.jsonl", withDestinationPath: "nowhere")
        #expect(PropositionsCLI.run(["assign-ids", "in.jsonl", "--out", "out.jsonl"], workingDirectory: box.root)
            == CommandResult(stderr: ["error: --out already exists: out.jsonl"], exitCode: 2))
        #expect(PythonFiles.kind(box.root.path + "/nowhere") == nil)
    }
}
