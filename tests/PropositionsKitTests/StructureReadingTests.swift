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

    @Test
    func `The statistics round as the Python rounds`() throws {
        var random = StructureCase.Random(state: 328)
        let labels = ["a", "b", "c", "d", "\u{E9}", "e\u{301}"]
        let samples: [[[Any]]] = (0..<150).map { _ in
            let size = random.next(random.pick([2, 9, 40, 400])), kinds = 1 + random.next(labels.count)
            return (0..<size).map { _ in [random.next(4), labels[random.next(kinds)], random.chance(50) ? "a" : labels[random.next(kinds)]] }
        }
        let answer = try RecordedPython.value("move_metrics", samples)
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
