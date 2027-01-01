import Foundation
import Testing
@testable import PropositionsKit

/// `propositions structure summary`, which does what a Python block of the skill prop-annotate does (issue 328).
struct StructureSummaryTests {
    private static func item(_ name: String, _ files: [String: String]) -> PortedTool.Case {
        .init(name, files, python: ["l/main.jsonl", "s"], swift: ["structure", "summary", "--jsonl", "l/main.jsonl", "--stage", "s"])
    }

    private static func item(_ name: String, ledger: [String], records: [String], article: String) -> PortedTool.Case {
        func text(_ rows: [String]) -> String { rows.map { $0 + "\n" }.joined() }
        return item(name, ["l/main.jsonl": text(ledger), "s/discourse.jsonl": text(records), "s/structure.json": article])
    }

    private static let ledger = ["{\"id\": \"a\"}", "{\"id\": \"old\", \"retired\": null}", "", "{\"id\": \"b\"}", "{\"id\": \"c\"}", "{\"id\": \"d\"}"]
    private static let records = [
        "{\"prop_id\": \"a\", \"move\": \"claim\", \"opens\": [{\"id\": \"q-é\", \"kind\": \"question\"}, {\"id\": \"never\", \"kind\": \"a-kind-longer-than-its-column\"}]}",
        "{\"prop_id\": \"b\", \"head\": \"a\", \"relation\": \"elaborate\", \"move\": \"it's\", \"note\": \"x\"}",
        "{\"prop_id\": \"c\", \"head\": \"d\", \"relation\": \"cause\", \"discharges\": [\"q-é\"], \"note\": \"\"}",
        "{\"prop_id\": \"d\", \"head\": \"pending\", \"relation\": \"elaborate\", \"move\": \"claim\", \"discharges\": [\"q-é\"], \"head\": \"pending\"}",
        "{\"prop_id\": \"d\", \"head\": null}",
    ]
    private static let article = """
        {"sections": [{"first_prop": "a", "role": "introduction", "heading": "One \\"é\\""}, {"first_prop": "c", "role": "a-role-longer-than-it", "heading": null, "parent": "sec-1"}, {"first_prop": "d", "role": "x", "heading": "T", "parent": ""}],
         "paragraphs": [{"type": "t"}, {"head": null, "type": "u"}, {"head": "p"}, {"type": "u"}], "thesis": ["a", "d"]}
        """

    // spec-example: paragraph-moves / the block and the command print the same summary
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `The block and the command print the same summary`() throws {
        let fixtures = repositoryRoot.appendingPathComponent("tests/fixtures/structure")
        var cases = [
            Self.item("every line", ledger: Self.ledger, records: Self.records, article: Self.article),
            Self.item("nothing", ledger: [], records: [], article: "{\"sections\": [], \"paragraphs\": [], \"thesis\": []}"),
            Self.item("a commitment opened twice", ledger: Self.ledger, records: Self.records + ["{\"prop_id\": \"b\", \"opens\": [{\"id\": \"q-é\", \"kind\": \"k\"}]}"], article: Self.article),
        ]
        // The articles of the fixtures, each with a ledger beside its sidecars.
        for place in try FileManager.default.subpathsOfDirectory(atPath: fixtures.path) where place.hasSuffix("structure.json") {
            let directory = fixtures.appendingPathComponent(place).deletingLastPathComponent()
            guard let ledger = try? String(contentsOf: directory.appendingPathComponent("main.jsonl"), encoding: .utf8),
                  let records = try? String(contentsOf: directory.appendingPathComponent("discourse.jsonl"), encoding: .utf8) else { continue }
            cases.append(Self.item(place, ["l/main.jsonl": ledger, "s/discourse.jsonl": records, "s/structure.json": try String(contentsOf: fixtures.appendingPathComponent(place), encoding: .utf8)]))
        }
        var dice = PythonToolRuns.Dice(state: 5)
        for index in 0..<100 {
            let ids = (1...dice.number(1...9)).map { "p\($0)" }, opened = ids.filter { _ in dice.hits(3) }
            let records = ids.map { id in
                "{\"prop_id\": \"\(id)\", \"relation\": \"\(dice.one(of: ["r", "s", "t"]))\"" + dice.one(of: ["", ", \"move\": \"m\"", ", \"move\": \"n\""])
                    + dice.one(of: ["", ", \"head\": \"\(dice.one(of: ids))\"", ", \"head\": \"pending\""]) + (opened.contains(id) ? ", \"opens\": [{\"id\": \"c-\(id)\", \"kind\": \"plan\"}]" : "")
                    + (opened.isEmpty || dice.hits(2) ? "" : ", \"discharges\": [\"c-\(dice.one(of: opened))\"]") + "}"
            }
            let paragraphs = ids.map { _ in dice.one(of: ["{}", "{\"type\": \"x\"}", "{\"type\": \"y\", \"head\": \"q\"}"]) }.joined(separator: ", ")
            cases.append(Self.item("\(index)", ledger: ids.map { "{\"id\": \"\($0)\"}" }, records: records,
                                   article: "{\"sections\": [{\"first_prop\": \"p1\", \"role\": \"method\", \"heading\": \"H\"}], \"paragraphs\": [\(paragraphs)], \"thesis\": [\"\(dice.one(of: ids))\"]}"))
        }
        let block = try PortedTool.Block(skill: "prop-annotate", mark: "without a move")
        try PortedTool(program: block.url.path).expectSame(cases, codes: [0])
        #expect(cases.count == 104, "the article of the fixtures was not read")
    }

    // spec-example: paragraph-moves / where the block and the command differ
    @Test(.enabled(if: ParityTests.interpreter != nil)) func `Where the block stops with an error of Python, the command says what is wrong`() throws {
        func changed(_ name: String, ledger: [String] = Self.ledger, record: String? = nil, article: String = Self.article) -> PortedTool.Case {
            Self.item(name, ledger: ledger, records: Self.records + (record.map { [$0] } ?? []), article: article)
        }
        let cases: [(PortedTool.Case, String)] = [
            (changed("an unknown head", record: "{\"prop_id\": \"a\", \"head\": \"old\"}"), "line 6 of s/discourse.jsonl: 'old' is not a proposition of the ledger that is not retired"),
            (changed("nothing was opened", record: "{\"prop_id\": \"a\", \"discharges\": [\"z\"]}"), "line 6 of s/discourse.jsonl: 'z' is discharged and never opened"),
            (changed("not JSON", record: "{oops"), "line 6 of s/discourse.jsonl is not JSON"),
            (changed("a list", record: "[]"), "line 6 of s/discourse.jsonl is not a JSON object"),
            (changed("no thesis", article: "{\"sections\": [], \"paragraphs\": []}"), "s/structure.json has no `thesis`"),
            (changed("no heading", article: "{\"sections\": [{\"first_prop\": \"a\", \"role\": \"x\"}], \"paragraphs\": [], \"thesis\": []}"), "section 1 of s/structure.json has no `heading`"),
            (changed("a row without an id", ledger: ["{}"] + Self.ledger), "line 1 of l/main.jsonl: `id` is not a string"),
            (Self.item("no file", ["l/main.jsonl": ""]), "cannot read s/discourse.jsonl: [Errno 2] No such file or directory: 's/discourse.jsonl'"),
        ]
        let block = try PortedTool.Block(skill: "prop-annotate", mark: "without a move")
        for ((name, python, swift), (_, message)) in zip(try PortedTool(program: block.url.path).outcomes(cases.map(\.0)), cases) {
            #expect(python.stderr == PortedTool.traceback && python.exit == 1, "\(name)")
            #expect(swift.stdout.isEmpty && swift.stderr == "error: \(message)\n" && swift.exit == 2, "\(name): \(swift.stderr)")
        }
        // U+2028 inside a text: the block ends the line there.
        let separated = [Self.item("the ledger", ledger: ["{\"id\": \"a\", \"text\": \"x\u{2028}y\"}"] + Self.ledger.dropFirst(), records: Self.records, article: Self.article),
                         Self.item("the records", ledger: Self.ledger, records: Self.records + ["{\"prop_id\": \"a\", \"why\": \"x\u{2028}y\"}"], article: Self.article)]
        for (name, python, swift) in try PortedTool(program: block.url.path).outcomes(separated) {
            #expect(python.stderr == PortedTool.traceback && python.exit == 1, "\(name)")
            #expect(swift.exit == 0 && swift.stderr.isEmpty && !swift.stdout.isEmpty, "\(name)")
        }
        // A comment line of the ledger, and a move that is no word.
        func run(_ item: PortedTool.Case) throws -> CommandResult {
            let box = try Manuscript(item.files.mapValues { String(decoding: $0, as: UTF8.self) })
            return PropositionsCLI.run(item.swift, workingDirectory: box.root)
        }
        #expect(try run(changed("a comment", ledger: ["// head"] + Self.ledger)) == run(changed("none")))
        #expect(try run(changed("a number", record: "{\"prop_id\": \"a\", \"move\": 5}")).stderr == ["error: line 6 of s/discourse.jsonl: `move` is not a string"])
    }
}
