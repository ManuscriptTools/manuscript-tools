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

    static let names = ["reading", "refusals", "catalog", "questions", "migration"]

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
