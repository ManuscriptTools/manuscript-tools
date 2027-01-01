import Foundation
import Testing
@testable import PropositionsKit

/// What the Python scripts on the structure sidecars answered and wrote, recorded on 2027-01-01 from the
/// scripts themselves, so that the commands stay compared with them where there is no `python3` and once the
/// scripts are gone (tests/fixtures/retired-python/structure-sidecars, issue 328).
struct StructureRecordsTests {
    typealias Runs = StructureToolRuns

    /// A file of records. Each text of an input file is written once, and a case names it by its number.
    struct Records: Decodable {
        struct Call: Decodable {
            let call: [String]
            /// Nil for a traceback.
            let exit: Int?
            let stdout: String
            /// Of a message about a wrong argument only `usage: `.
            let stderr: String
        }

        struct Case: Decodable {
            let name: String
            let files: [String: Int]
            let runs: [Call]
            /// The files that are new or changed after the last call.
            let written: [String: String]
        }

        let cases: [Case]
        let texts: [String]

        static func load(_ name: String) throws -> Records {
            try JSONDecoder().decode(Records.self, from: Data(contentsOf: repositoryRoot.appendingPathComponent("tests/fixtures/retired-python/structure-sidecars/\(name).json")))
        }

        func files(_ item: Case) -> [String: String] { item.files.mapValues { texts[$0] } }
    }

    static let names = ["answers", "reading", "refusals", "catalog", "questions", "migration"]

    // spec-example: article-structure / what the scripts answered
    @Test(arguments: names)
    func `The commands answer as the scripts did`(name: String) throws {
        let records = try Records.load(name)
        for item in records.cases {
            let files = records.files(item), box = try Manuscript(files)
            for run in item.runs {
                Runs.judge(.init(name: "\(name), \(item.name)", call: run.call, python: .init(stdout: run.stdout, stderr: run.stderr, exit: run.exit), swift: Runs.swift(run.call, in: box.root)))
            }
            let expected = files.merging(item.written) { $1 }.mapValues { Data($0.utf8) }
            #expect(try Runs.files(box.root) == expected, "\(name), \(item.name)")
        }
    }

    @Test func `The records have every command and every exit code`() throws {
        let runs = try Self.names.flatMap { try Records.load($0).cases }.flatMap(\.runs)
        #expect(runs.count > 300 && Set(runs.map(\.call[0])) == Set(Runs.scripts.keys))
        for command in Runs.scripts.keys { #expect(Set(runs.filter { $0.call[0] == command }.map(\.exit)).isSuperset(of: [0, 2]), "\(command)") }
        #expect(runs.contains { $0.exit == nil } && runs.contains { $0.exit == 1 })
    }

    // MARK: - What the answers have in them

    /// The calls of one command in one format that were answered.
    private static func answered(_ command: [String], _ format: StructureFormat, _ name: String? = nil) throws -> [(call: [String], text: String)] {
        try (name.map { [$0] } ?? names).flatMap { try Records.load($0).cases }.flatMap(\.runs)
            .filter { $0.exit == 0 && Array($0.call.prefix(command.count)) == command && $0.call.contains("json") == (format == .json) }.map { ($0.call, $0.stdout) }
    }

    @Test(arguments: [(["state"], 12), (["explain"], 6), (["links", "sentence"], 12), (["links", "catalog"], 12), (["metrics"], 6)], StructureFormat.allCases)
    func `Each command has answers in each format`(command: (words: [String], count: Int), format: StructureFormat) throws {
        #expect(try Self.answered(command.words, format).count >= command.count, "\(command.words) \(format)")
    }

    /// The sixth kind, between paragraphs, is no link of a sentence; the answers about the catalog have it.
    @Test func `The links of a sentence are of every kind in both directions`() throws {
        for format in StructureFormat.allCases {
            let asked = try Self.answered(["links", "catalog"], format, "answers").filter { $0.call.contains("paragraph") }
            #expect(asked.contains { $0.text.contains(format == .json ? "\"kind\": \"paragraph\"" : "  paragraph  goal-summary") }, "\(format)")
        }
        let kinds = Set(LinkCatalog.Kind.allCases.filter { $0 != .paragraph }.flatMap { ["\($0.rawValue) out", "\($0.rawValue) in"] })
        let links = try Self.answered(["links", "sentence"], .json).flatMap { try JSONValue.parse($0.text)["links"]?.array ?? [] }
        #expect(Set(links.map { "\($0["kind"]?.string ?? "") \($0["direction"]?.string ?? "")" }) == kinds)
        var found: Set<String> = []
        for (_, text) in try Self.answered(["links", "sentence"], .text) {
            var direction = ""
            for line in text.split(separator: "\n") {
                if line.hasPrefix("連出") { direction = "out" } else if line.hasPrefix("連入") { direction = "in" }
                else if line.hasPrefix("  "), !direction.isEmpty, let kind = line.split(separator: " ").first { found.insert("\(kind) \(direction)") }
            }
        }
        #expect(found.isSuperset(of: kinds), "\(kinds.subtracting(found))")
    }

    /// The number after a word in a line of the text of `metrics`.
    private static func number(_ line: String, in text: String) -> Int? {
        text.components(separatedBy: line).dropFirst().first.flatMap { Int($0.prefix { $0.isNumber }) }
    }

    @Test func `The numbers are of articles on which each rule of counting shows`() throws {
        let json = try Self.answered(["metrics"], .json, "answers").map { try JSONValue.parse($0.text) }, text = try Self.answered(["metrics"], .text, "answers").map(\.text)
        #expect(json.count >= 6 && text.count >= 6)
        func whole(_ value: JSONValue?, _ path: String...) -> Int { path.reduce(value) { $0?[$1] }.flatMap { Int($0.pythonText) } ?? 0 }
        for value in json {
            #expect(whole(value, "arcs", "sentence", "crossing") > 2 && whole(value, "heads", "pending") > 0 && whole(value, "also") > 0)
            #expect(whole(value, "ordering", "kind", "hits") != whole(value, "ordering", "scope", "hits"))
        }
        for value in text {
            #expect(Self.number(", crossing ", in: value) ?? 0 > 2 && Self.number(", pending ", in: value) ?? 0 > 0)
            let hits = ["ordering kind: ", "ordering scope: "].map { Self.number($0, in: value) }
            #expect(hits[0] != nil && hits[1] != nil && hits[0] != hits[1])
        }
        #expect(json.filter { $0["moves"]?["agreement"] != nil }.count >= 3 && text.filter { $0.contains("agreement on moves: n ") }.count >= 3)
    }

    /// The scripts break a tie between targets by code points, and take three: with two, or with the ties broken the
    /// other way, the numbers of these articles are others.
    @Test func `The articles have targets of one count and a third that counts`() throws {
        let records = try Records.load("answers")
        for item in records.cases where item.name.hasPrefix("article") {
            let box = try Manuscript(records.files(item)), tree = try StructureTree(StructureInputs(box.root), jsonl: "main.jsonl")
            let rows = tree.firsts.indices.flatMap { paragraph in
                let places = tree.positions(paragraph)
                return places.compactMap { place -> MoveMetrics.Row? in
                    guard let move = tree.record(place)["move"]?.string else { return nil }
                    guard let target = place + 1 < places.upperBound ? tree.record(place + 1)["move"]?.string : "END" else { return nil }
                    return MoveMetrics.Row(group: paragraph, condition: move, target: target)
                }
            }
            func rate(_ count: Int, _ tie: (String, String) -> Bool) -> Int {
                rows.filter { row in
                    let others = rows.filter { $0.group != row.group }, alike = others.filter { $0.condition == row.condition }
                    let counts = Dictionary(grouping: alike.isEmpty ? others : alike, by: \.target).mapValues(\.count)
                    return counts.sorted { $0.value != $1.value ? $0.value > $1.value : tie($0.key, $1.key) }.prefix(count).contains { $0.key == row.target }
                }.count
            }
            #expect(rate(3, <) != rate(2, <) && rate(3, <) != rate(3, >), "\(item.name)")
            let pairs = StructureCheck.crossings(tree.check.sentenceArcs)
            #expect(pairs.count != Set(pairs.flatMap { [$0.0.owner, $0.1.owner] }).count, "\(item.name)")
        }
    }

    @Test func `The paragraphs have heads that are pending, moves and types`() throws {
        let json = try Self.answered(["explain"], .json).map(\.text), text = try Self.answered(["explain"], .text).map(\.text)
        #expect(json.filter { $0.contains("\"head\": \"pending\"") }.count >= 3 && text.filter { $0.contains("等待後面的句子當頭") }.count >= 3)
        #expect(json.filter { $0.contains("\"move_zh\": \"") && $0.contains("\"type_zh\": \"") }.count >= 3 && text.filter { $0.contains("目的總結段") || $0.contains("指出缺口段") }.count >= 3)
    }

    @Test(arguments: StructureFormat.allCases)
    func `What is owed is asked at one place in both orders, with two answers`(format: StructureFormat) throws {
        var answers: [[String]: [String: String]] = [:]
        for item in try Records.load("answers").cases {
            for run in item.runs where run.call[0] == "state" && run.exit == 0 && run.call.contains("json") == (format == .json) {
                let order = try #require(run.call.firstIndex(of: "--order").map { run.call[$0 + 1] })
                answers[[item.name] + run.call.filter { $0 != order }, default: [:]][order] = run.stdout
            }
        }
        #expect(answers.values.filter { $0["kind"] != nil && $0["scope"] != nil && $0["kind"] != $0["scope"] }.count >= 6)
    }

    // MARK: - The scripts

    /// As long as the scripts are there, the records are what they answer.
    @Test(.enabled(if: ParityTests.interpreter != nil && Runs.scripts.values.allSatisfy { FileManager.default.fileExists(atPath: PortedTool.scripts + "/\($0).py") }), arguments: names)
    func `The records are those of the scripts`(name: String) throws {
        let records = try Records.load(name), boxes = try records.cases.map { try Manuscript(records.files($0)) }
        var answers = try Runs.python(zip(records.cases, boxes).flatMap { item, box in item.runs.map { (box.root, $0.call) } })[...]
        for (item, box) in zip(records.cases, boxes) {
            for run in item.runs {
                var answer = answers.removeFirst()
                if answer.stderr.hasPrefix("usage: ") { answer.stderr = "usage: " }
                #expect(answer == .init(stdout: run.stdout, stderr: run.stderr, exit: run.exit), "\(item.name): \(run.call)")
            }
            #expect(try Runs.files(box.root) == records.files(item).merging(item.written) { $1 }.mapValues { Data($0.utf8) }, "\(item.name)")
        }
    }
}
