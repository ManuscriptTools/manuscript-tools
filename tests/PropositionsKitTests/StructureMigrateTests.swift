import Foundation
import Testing
@testable import PropositionsKit

/// `propositions structure migrate`, the port of `migrate-structure-v2.py` (issue 328).
struct StructureMigrateTests {
    typealias Runs = StructureToolRuns
    typealias Case = StructureCase
    private static let call = ["migrate", "--jsonl", "main.jsonl", "--tex", "main.tex", "--out-dir", "out"]
    private static func id(_ number: Int) -> String { Case.id(number) }

    private static func json(_ value: Any) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .fragmentsAllowed]), as: UTF8.self) }

    /// Sidecars of version 1.0 and a manuscript of one file: each part may be replaced.
    struct Old {
        var rows: [[String: Any]]
        var records: [[String: Any]]
        var structure: [String: Any]
        var tex: String

        var files: [String: String] {
            ["main.jsonl": rows.map(StructureMigrateTests.json).joined(separator: "\n") + "\n", "discourse.jsonl": records.map(StructureMigrateTests.json).joined(separator: "\n") + "\n",
             "structure.json": StructureMigrateTests.json(structure), "main.tex": tex]
        }
    }

    /// Two sections, the second with a subsection; the lines 4, 5, 7, 10, 13 and 14 have the sentences.
    private static func old(_ change: (inout Old) -> Void = { _ in }) -> Old {
        var old = Old(
            rows: [4, 5, 7, 10, 13, 14].enumerated().map { ["id": id($0 + 1), "text": "S", "location": "L\($1)"] },
            records: [("start", nil), ("reason", nil), ("contrast", nil), ("shift", nil), ("return", 2), ("elaboration", nil)].enumerated().map { index, old in
                var record: [String: Any] = ["prop_id": id(index + 1), "relation": old.0]
                if let target = old.1 { record["refers_to"] = id(target) }
                return record
            },
            structure: ["structure_version": "1.0", "thesis": [id(2)], "sections": [
                Case.section("sec-1", 1), Case.section("sec-2", 4, role: "method"), Case.section("sec-2-1", 5, role: "method"),
            ]],
            tex: ["", "\\section{One}", "", "a", "b", "", "c", "", "\\section*{Two}", "d", "", "\\subsection [x]{Three} % \\section{no}", "e", "f", ""].joined(separator: "\n"))
        change(&old)
        return old
    }

    private static func migrated(_ old: Old) throws -> (answer: Runs.Answer, structure: JSONValue, records: [JSONValue], review: [JSONValue]) {
        let box = try Manuscript(old.files)
        let answer = Runs.swift(call, in: box.root)
        func text(_ name: String) throws -> String { try String(contentsOf: box.root.appendingPathComponent("out/" + name), encoding: .utf8) }
        return (answer, try JSONValue.parse(text("structure.json")), try text("discourse.jsonl").split(separator: "\n").map { try JSONValue.parse(String($0)) },
                try JSONValue.parse(text("migration-review.json"))["items"]?.array ?? [])
    }

    // MARK: - Both languages

    // spec-example: article-structure / the two migrations
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `Generated sidecars of version one migrate alike in both languages`() throws {
        let runs = try Runs.compare((0..<(ProcessInfo.processInfo.environment["STRUCTURE_CASES"].flatMap(Int.init) ?? 200)).map { Runs.Case(name: "seed \($0)", files: Self.generated($0).files, calls: [Self.call]) })
        #expect(runs.filter { $0.python.exit == 0 }.count > 100 && runs.filter { $0.python.exit == 2 }.count > 10 && runs.contains { $0.python.exit == nil })
    }

    private static func generated(_ seed: Int) -> Old {
        var random = Case.Random(state: UInt64(seed) &* 101 &+ 3)
        let faults = [0, 0, 4][random.next(3)], n = 1 + random.next(12)
        var lines = random.chance(50) ? ["\\documentclass{article}", ""] : [], places: [Int] = [], starts: [Int] = [1], text = 1
        let headings = ["\\section{A}", "\\subsection{B}", "\\subsubsection*{C}", "\\chapter[x]{D}", "text \\section  {E} \\subsection{F}", "\\sectionmark{G}", "% \\section{H}", "\\section", "\\paragraph{I}", "\\section*\u{A0}{\u{E9}}"]
        for number in 1...n {
            if random.chance(35) { lines += random.chance(70) ? ["", random.pick(headings), ""] : [random.pick(headings)] }
            else if random.chance(35) { lines.append(random.pick(["", "  \t", "\u{3000}", "%", "\u{1F}"])) }
            if number > 1, random.chance(30) { starts.append(number) }
            if random.chance(80) || places.isEmpty { text = PythonText.lines(lines.joined(separator: "\n") + "\n").count + 1; lines.append("line \(number)\(random.pick(["", "", " \u{E9}", "\u{2028}x", "\u{0B}"]))") }
            places.append(text)
        }
        let relations = ["start", "shift", "return", "elaboration"] + StructureVocabulary.relations
        var old = Old(
            rows: places.enumerated().map { ["id": id($0 + 1), "text": "S", "location": random.chance(20) ? " main.tex:L\($1)-L\($1 + 2)" : "L\($1)"] },
            records: (1...n).map { number in
                var record: [String: Any] = ["prop_id": id(number), "relation": random.pick(relations)]
                if record["relation"] as? String == "return" { record["refers_to"] = id(1 + random.next(n)) }
                if random.chance(20) { record["opens"] = [["id": "c-\(number)", "kind": "aim", "n": random.pick([1.10, 2, 1e20, -0.5])]] }
                if random.chance(15) { record["note"] = random.pick(["\u{E9} \"x\"\n", "\u{1F}", 7, NSNull(), true] as [Any]) }
                if random.chance(5) { record["head"] = "old" }
                return record
            },
            structure: ["structure_version": "1.0", "thesis": [id(1)], "sections": starts.enumerated().map { index, first -> [String: Any] in
                var section = Case.section("sec-\(index + 1)", first)
                if random.chance(20) { section["extra"] = 1 }
                if random.chance(10) { section["role"] = nil }
                return section
            }], tex: lines.joined(separator: random.pick(["\n", "\n", "\r\n", "\r"])) + (random.chance(50) ? "\n" : ""))
        if random.chance(faults * 5) { old.rows[random.next(n)]["location"] = random.pick(["L999", "x", "other.tex:L1", "L3-L1", "L\u{666}", NSNull(), ""] as [Any]) }
        if random.chance(faults * 3) { old.rows[random.next(n)]["retired"] = Case.retired }
        if random.chance(faults * 3) { old.records[random.next(n)]["relation"] = random.pick([7, NSNull(), ["a"], "it's"] as [Any]) }
        if random.chance(faults * 3) { old.records[random.next(n)]["prop_id"] = random.pick(["stray", NSNull(), 7] as [Any]) }
        if random.chance(faults * 3) { old.records.remove(at: random.next(n)) }
        if random.chance(faults * 3) { old.structure["structure_version"] = random.pick(["2.0", 1.0, NSNull(), "1"] as [Any]) }
        if random.chance(faults * 3) { old.structure["thesis"] = random.pick([nil, NSNull(), "x", [1.50]] as [Any?]) }
        if random.chance(faults * 3) { old.structure["sections"] = random.pick([nil, [Any](), [["id": "s", "first_prop": "unknown"]], [["id": "", "first_prop": id(1)], ["id": "b", "first_prop": id(n)]], [["id": "s"]], [7]] as [Any?]) }
        return old
    }

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The fixture, the directories and the refusals are alike in both languages`() throws {
        let fixture = try Runs.files(repositoryRoot.appendingPathComponent("tests/fixtures/structure-v1")).mapValues { String(decoding: $0, as: UTF8.self) }
        let old = Self.old(), files = old.files
        func call(_ out: String, _ jsonl: String = "main.jsonl", _ tex: String = "main.tex") -> [String] { ["migrate", "--jsonl", jsonl, "--tex", tex, "--out-dir", out] }
        func with(_ name: String, _ text: String) -> [String: String] { files.merging([name: text]) { $1 } }
        func below(_ out: String) -> [String] { call(out, "sub/main.jsonl", "sub/main.tex") }
        let numbers = """
            {"relation": "start", "prop_id": "\(Self.id(1))", "n": 1.10, "m": 1E3, "k": -0, "j": 1e-7, "n": 2.50}
            {"note": {"b": [1.0, 10000000000000000000000], "a": "\\u00e9\\u2028\\/"}, "head": "kept", "prop_id": "\(Self.id(2))", "relation": "reason"}

            """
        let directories: [[String]] = ["a/b//c", "./d/", ".", "./x/..", "a/b/c"].map { call($0) } + [call("e", "./main.jsonl", "./none.tex"), call("f", "main.jsonl", "a")]
        var cases = [
            Runs.Case(name: "fixture", files: fixture, calls: [Self.call, Self.call]),
            Runs.Case(name: "directories", files: files, calls: directories),
            Runs.Case(name: "below", files: Dictionary(uniqueKeysWithValues: files.map { ("sub/" + $0.key, $0.value) }), calls: [below("sub"), below("./sub/../sub/"), below(".")]),
            Runs.Case(name: "one file is there", files: with("out/migration-review.json", "x"), calls: [Self.call]),
        ]
        for name in ["main.jsonl", "main.tex", "structure.json", "discourse.jsonl"] {
            cases.append(Runs.Case(name: "without \(name)", files: files.filter { $0.key != name }, calls: [Self.call]))
        }
        let empty = ["main.jsonl": "", "discourse.jsonl": "", "main.tex": "", "structure.json": "{\"structure_version\": \"1.0\"}"]
        cases.append(Runs.Case(name: "nothing in the files", files: empty, calls: [Self.call]))
        cases.append(Runs.Case(name: "version 2.0", files: Runs.article().files.merging(["main.tex": old.tex]) { $1 }, calls: [Self.call]))
        cases.append(Runs.Case(name: "numbers and keys", files: with("discourse.jsonl", numbers), calls: [Self.call]))
        let runs = try Runs.compare(cases)
        #expect(runs.allSatisfy { $0.python.exit != nil })
        #expect(runs.filter { $0.python.exit == 0 }.map(\.name) == ["fixture", "directories", "directories", "below", "nothing in the files", "numbers and keys"])
    }

    // MARK: - What it makes

    // spec-example: article-structure / the sidecars that migration makes
    @Test func `Each sentence hangs on the one before it and the sections nest by their headings`() throws {
        let (answer, structure, records, review) = try Self.migrated(Self.old())
        #expect(answer.stdout == "about to write out/structure.json, discourse.jsonl and migration-review.json; no file is replaced\nwrote out/structure.json, discourse.jsonl and migration-review.json\nreview: 3 record(s), 0 paragraph(s), 0 section(s)\n")
        for row in try SecondReading.specExample("article-structure", "the sidecars that migration makes") {
            let index = try #require(Int(row[0])) - 1
            #expect(records[index]["head"]?.string == (row[1] == "none" ? nil : Self.id(Int(row[1])!)) && (records[index]["relation"]?.string ?? "none") == row[2], "\(row)")
        }
        #expect((structure["sections"]?.array ?? []).map { $0["parent"]?.string } == [nil, nil, "sec-2"])
        #expect((structure["paragraphs"]?.array ?? []).map { [$0["first_prop"]?.string, $0["head"]?.string, $0["relation"]?.string] } == [
            [Self.id(1), nil, nil], [Self.id(3), "p-1", "contrast"], [Self.id(4), nil, nil], [Self.id(5), nil, nil],
        ])
        #expect(review.map { $0["kind"]?.string } == ["record", "record", "record"])
        #expect(review.last?["refers_to"]?.string == Self.id(2))
    }
}
