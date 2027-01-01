import Foundation
import Testing
@testable import PropositionsKit

/// `propositions structure state`, `explain`, `links` and `metrics`: what they answer, and that the Python
/// scripts they are ported from answer the same (issue 328).
struct StructureReadingTests {
    typealias Runs = StructureToolRuns
    private static let beside = ["--jsonl", "main.jsonl"]
    private static func id(_ number: Int) -> String { StructureCase.id(number) }

    /// The calls of the four commands on one article: every order, format and choice.
    private static func calls(at places: [String], vocabulary: String, compare: Bool = false) -> [[String]] {
        let labels = ["--vocabulary", vocabulary]
        var calls: [[String]] = []
        for format in [[], ["--format", "json"]] {
            for place in places {
                for order in [[], ["--order", "kind"]] { calls.append(["state"] + beside + ["--at", Int(place).map(id) ?? place] + order + format) }
                calls.append(["links", "sentence"] + beside + ["--at", place] + labels + format)
            }
            calls += [["--all"], ["--section", "sec-2"], ["--paragraph", "p-2"], ["--all", "--no-text"]].map { ["explain"] + beside + $0 + labels + format }
            calls.append(["links", "sentence"] + beside + ["--at", "1", "--no-text"] + labels + format)
            calls.append(["metrics"] + beside + format)
            if compare { calls.append(["metrics"] + beside + ["--compare-moves", "other"] + format) }
        }
        return calls
    }

    // MARK: - Both languages

    // spec-example: article-structure / the tools on generated articles
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `Generated articles read the same in both languages`() throws {
        let count = ProcessInfo.processInfo.environment["STRUCTURE_CASES"].flatMap(Int.init) ?? 240
        let runs = try Runs.compare((0..<count).map { seed in
            let moves = ["define", "rule-out", "raise-objection", "state-goal", "no-such-move", "Z", "\u{E9}"]
            var test = seed % 3 == 0 ? StructureCase.generated(seed) : Runs.sound(seed, moves: moves, types: ["discussion", "illustration", "no-such-type"], draft: seed % 3 == 1)
            var random = StructureCase.Random(state: UInt64(seed) &+ 99)
            let n = test.rows.count
            for index in test.rows.indices {
                if random.chance(40) { test.rows[index]["text"] = random.pick(["", " a \n\t b\u{A0}c ", "\u{E9}\u{3000}e\u{301} $x$", 7, 1.5, NSNull(), ["a": [true]], "a\u{1F}b\u{200B}"] as [Any]) }
                if random.chance(80) { test.rows[index]["claim_type"] = random.pick(["claim", "definition", "connective", 1, true, NSNull()] as [Any]) }
            }
            var other = test
            for index in other.records.indices where random.chance(30) { other.records[index]["move"] = random.pick(["define", "rule-out", 7, nil] as [Any?]) }
            var files = test.files
            for (name, text) in other.files where name != "main.jsonl" { files["other/" + name] = text }
            let calls = Self.calls(at: ["end", "\(1 + random.next(n))", random.pick(["0", "\(n + 1)", Self.id(n), "unknown", "٢", ""])],
                                   vocabulary: StructureCase.shippedVocabulary, compare: true)
            return Runs.Case(name: "seed \(seed)", files: files, calls: calls.filter { _ in random.chance(33) })
        })
        // Every command answers on many of them, and refuses many.
        for (command, unfit) in [("state", 1), ("explain", 2), ("links", 2), ("metrics", 1)] {
            let exits = runs.filter { $0.call[0] == command }.map(\.python.exit)
            #expect(exits.filter { $0 == 0 }.count > count / 2 && exits.filter { $0 == unfit }.count > count / 8, "\(command)")
        }
        // The articles have what the numbers and the lists are about.
        for shown in [", crossing 2 (", "pending (the next", "ordering scope: 1/", "agreement on moves: n ", "  另：", "（不在詞彙裡）", "\"level\": \"section\"", "承諾種類"] {
            #expect(runs.contains { $0.swift.stdout.contains(shown) }, "\(shown)")
        }
    }

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The fixture and the article of every link read the same in both languages`() throws {
        let fixture = try Runs.files(repositoryRoot.appendingPathComponent("tests/fixtures/structure")).mapValues { String(decoding: $0, as: UTF8.self) }
        let test = Runs.article(), all = (1...7).map(String.init) + ["end", Self.id(3)]
        func crlf(_ files: [String: String]) -> [String: String] { files.mapValues { $0.replacingOccurrences(of: "\n", with: "\r\n") } }
        var pending = Runs.article { $0.record(3, ["head": "pending", "relation": nil]) }.files
        pending["main.jsonl"] = try #require(pending["main.jsonl"]).replacingOccurrences(of: "Sentence 2.", with: "Ein \u{E9} 句子")
        let runs = try Runs.compare([
            Runs.Case(name: "fixture", files: fixture, calls: Self.calls(at: (1...12).map(String.init) + ["end"], vocabulary: StructureCase.shippedVocabulary)),
            Runs.Case(name: "every link", files: test.files, calls: Self.calls(at: all, vocabulary: "vocabulary.yaml")),
            Runs.Case(name: "CRLF", files: crlf(test.files), calls: Self.calls(at: all, vocabulary: "vocabulary.yaml")),
            Runs.Case(name: "pending", files: pending, calls: Self.calls(at: all, vocabulary: "vocabulary.yaml")),
        ])
        #expect(runs.allSatisfy { $0.python.exit != nil } && runs.filter { $0.python.exit == 0 }.count > 150)
    }

    /// Calls that are refused, or that answer from files that are missing, empty or named in another way.
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `Errors and paths are written the same in both languages`() throws {
        let test = Runs.article(), labels = ["--vocabulary", "vocabulary.yaml"]
        let moved = ["sub/a.jsonl": test.files["main.jsonl"]!, "sub/structure.json": test.files["structure.json"]!, "s.json": test.files["structure.json"]!,
                     "d.jsonl": test.files["discourse.jsonl"]!, "sub/discourse.jsonl": test.files["discourse.jsonl"]!, "vocabulary.yaml": Runs.vocabulary]
        let places: [[String]] = [["--jsonl", "./sub//a.jsonl"], ["--jsonl", "sub/a.jsonl", "--structure", "s.json", "--discourse", "./d.jsonl"],
                                  ["--jsonl", "none.jsonl"], ["--jsonl", "sub"], ["--jsonl", "sub/a.jsonl", "--structure", "./none.json"],
                                  ["--jsonl", "sub/a.jsonl", "--discourse", "none//d.jsonl"]]
        let commands: [[String]] = [["state", "--at", "end"], ["explain", "--all"] + labels, ["links", "sentence", "--at", "2"] + labels, ["metrics"]]
        func without(_ key: String) -> [String: String] { test.files.filter { $0.key != key } }
        let whole = commands.map { $0 + Self.beside }
        var version = test
        version.structure["structure_version"] = "1.0"
        let empty = ["main.jsonl": "", "discourse.jsonl": "", "structure.json": "{\"structure_version\": \"2.0\", \"thesis\": [], \"sections\": [], \"paragraphs\": []}"]
        let runs = try Runs.compare([
            Runs.Case(name: "paths", files: moved, calls: commands.flatMap { command in places.map { command + $0 } }),
            Runs.Case(name: "no discourse", files: without("discourse.jsonl"), calls: whole),
            Runs.Case(name: "no structure", files: without("structure.json"), calls: whole),
            Runs.Case(name: "no vocabulary", files: without("vocabulary.yaml"), calls: whole + [["metrics", "--compare-moves", "none"] + Self.beside, ["explain", "--paragraph", "p-9"] + Self.beside + labels,
                                                                                                 ["links", "sentence", "--at", "99"] + Self.beside + labels]),
            Runs.Case(name: "version 1.0", files: version.files, calls: whole),
            Runs.Case(name: "nothing in the files", files: empty, calls: whole),
            Runs.Case(name: "no such unit", files: test.files, calls: [
                ["explain", "--section", "sec-9"] + Self.beside + labels, ["explain", "--paragraph", "e\u{301}`"] + Self.beside + labels,
                ["state", "--at", "4"] + Self.beside, ["links", "sentence", "--at", "²"] + Self.beside + labels,
            ]),
            Runs.Case(name: "no labels", files: StructureCase("", 3).files, calls: whole.map { $0.filter { !labels.contains($0) } } + [["explain", "--all", "--vocabulary", "absent.yaml"] + Self.beside]),
        ])
        #expect(runs.filter { $0.python.exit == nil }.map(\.call) == [["links", "sentence", "--at", "²"] + Self.beside + labels])
    }

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `A wrong argument ends with exit code 2 in both languages`() throws {
        let base = Self.beside
        let calls: [[String]] = [
            ["state"], ["state"] + base, ["state", "--at", "end"], ["state", "--at", "end", "--order", "age"] + base, ["state", "--at", "end", "--format", "xml"] + base,
            ["state", "--at", "end", "x"] + base, ["explain"] + base, ["explain", "--all", "--section", "s"] + base, ["explain", "--section", "s", "--paragraph", "p"] + base,
            ["links"], ["links", "sentence"] + base, ["links", "nothing"], ["links", "catalog"], ["links", "catalog", "--from", "a", "--to", "b"], ["links", "catalog", "--from", "a", "--kind", "x"],
            ["metrics"], ["metrics", "--compare-moves"] + base, ["catalog"], ["catalog", "--out", "x"], ["catalog", "--sidecars", "a=b"], ["migrate"], ["migrate"] + base, ["migrate", "--tex", "a", "--out-dir", "b"],
        ]
        let runs = try Runs.compare([Runs.Case(name: "arguments", files: Runs.article().files, calls: calls)])
        #expect(runs.allSatisfy { $0.python.stderr.hasPrefix("usage: ") })
    }

    // MARK: - What they answer

    private func lines(_ test: StructureCase, _ call: [String]) throws -> [String] {
        let box = try Manuscript(test.files)
        let result = PropositionsCLI.run(["structure"] + call + Self.beside, workingDirectory: box.root)
        try #require(result.exitCode == 0, "\(result)")
        return result.stdout
    }

    // spec-example: article-structure / what is owed at a position
    @Test func `The state names what is owed at a position`() throws {
        // Ten sentences; the fourth, in the second paragraph, is the last one of another section than the position.
        let test = StructureCase("", 10, starts: [1, 4, 6]) { test in
            test.structure["sections"] = [StructureCase.section("sec-1", 1), StructureCase.section("sec-2", 4, role: "method"), StructureCase.section("sec-3", 6, role: "results")]
            test.structure["paragraphs"] = [["id": "p-1", "first_prop": Self.id(1)], ["id": "p-2", "first_prop": Self.id(4)], ["id": "p-3", "first_prop": Self.id(6)]]
            test.record(2, ["opens": [["id": "c-aim", "kind": "aim"]]])
            test.record(3, ["opens": [["id": "c-far", "kind": "announcement"]]])
            test.record(5, ["opens": [["id": "c-later", "kind": "future_work"]]])
            test.record(6, ["opens": [["id": "c-near", "kind": "announcement"]]])
            test.record(7, ["head": "pending", "relation": nil])
            test.record(8, ["head": Self.id(6), "relation": "reason", "discharges": ["c-aim"]])
        }
        func commitments(_ order: String) throws -> [String] {
            try lines(test, ["state", "--at", Self.id(7), "--order", order]).filter { $0.hasPrefix("  ") && !$0.hasPrefix("  -") }.map { PythonText.oneLine($0) }
        }
        for row in try SecondReading.specExample("article-structure", "what is owed at a position") {
            #expect(try commitments(row[0]) == row[1].split(separator: ";").map { PythonText.oneLine(String($0)) })
        }
        let shown = try lines(test, ["state", "--at", Self.id(7)])
        #expect(shown.contains("pending (the next proposition is usually their head): #7") && shown.contains("right frontier: #7 > #6 | p-3 > sec-3"))
        #expect(shown.suffix(2) == ["  - c-later  opened at #5", "thesis: stated"])
    }

    @Test func `A paragraph is read out from its root`() throws {
        let test = Runs.article { $0.rows[1]["text"] = "  In two\n\tlines. " }
        #expect(try lines(test, ["explain", "--paragraph", "p-1", "--vocabulary", "vocabulary.yaml"]) == [
            "== sec-1  Heading（introduction）", "p-1  目的總結段", "#1  預告  段根  Sentence 1.", "  #2  說目的  具體說明 #1（specification）  In two lines.",
            "    另：對照 #3（contrast）", "    #3  說對照基準  接續 #2（continue）  Sentence 3.", "",
        ])
    }

    @Test func `A sentence has its links of every kind in both directions`() throws {
        let shown = try lines(Runs.article(), ["links", "sentence", "--at", "4", "--no-text", "--vocabulary", "vocabulary.yaml"])
        #expect(shown == [
            "#4  定義（define）  p-2 指出缺口段（gap）  sec-1", "連出（下一句，以及本句依賴的）：", "  next      下一句  #5  說關注點（state-concern）  它以換句話說（restatement）相接  同一段",
            "連入（上一句，以及依賴本句的）：", "  next      上一句  段落開頭  本句是段根  同一段", "  head      掛在本句  #5  說關注點（state-concern）  換句話說（restatement）  同一段",
            "  cites     引用本句  #5  說關注點（state-concern）  同一段", "  cites     引用本句  #6  陳述結果（state-result）  他節",
        ])
    }

    // spec-example: article-structure / the numbers of an article
    @Test func `The metrics count the arcs that cross and the orders that hit`() throws {
        // 2 hangs on 4, 3 on 1, 4 on 1, 5 on 4: the arcs (2, 4) and (1, 3) cross.
        let test = StructureCase("", 5) { test in
            for (number, head) in [(2, 4), (3, 1), (4, 1), (5, 4)] { test.record(number, ["head": Self.id(head), "relation": "reason"]) }
        }
        let shown = try lines(test, ["metrics"])
        for row in try SecondReading.specExample("article-structure", "the numbers of an article") { #expect(shown.contains(row[0]), "\(row[0])\n\(shown)") }
    }

    // MARK: - The statistics

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The statistics round as the Python rounds`() throws {
        var random = StructureCase.Random(state: 328)
        let labels = ["a", "b", "c", "d", "\u{E9}", "e\u{301}"]
        let samples: [[[Any]]] = (0..<400).map { _ in
            let size = random.next(random.pick([2, 9, 40, 400])), kinds = 1 + random.next(labels.count)
            return (0..<size).map { _ in [random.next(4), labels[random.next(kinds)], random.chance(50) ? "a" : labels[random.next(kinds)]] }
        }
        let answer = try ParityTests().python("""
            from _lib.move_metrics import agreement, cramers_v, leave_one_group_out
            out = []
            for rows in json.load(sys.stdin):
                pairs = [(a, b) for _, a, b in rows]
                found = agreement(pairs)
                out.append([json.dumps(v) for v in (cramers_v(pairs), found['raw'], found['kappa'], leave_one_group_out([tuple(r) for r in rows]))])
            print(json.dumps(out))
            """, input: samples)
        let python = try #require(answer as? [[String]])
        try #require(python.count == samples.count)
        for (rows, expected) in zip(samples, python) {
            let pairs = rows.map { ($0[1] as! String, $0[2] as! String) }, agreement = MoveMetrics.agreement(pairs)
            let found = [MoveMetrics.cramersV(pairs.map { (PythonKey($0.0), PythonKey($0.1)) }), agreement.raw, agreement.kappa,
                         MoveMetrics.leavingOneGroupOut(rows.map { .init(group: $0[0] as! Int, condition: $0[1] as! String, target: $0[2] as! String) })]
            #expect(found.map { PythonText.jsonScalar(.decimal($0)) } == expected)
        }
    }
}
