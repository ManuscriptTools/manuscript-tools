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
