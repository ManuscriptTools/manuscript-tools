import Foundation
import Testing
@testable import PropositionsKit

/// A run of a command or of the Python tool that it is the port of, and what tests of several commands use.
enum PythonToolRuns {
    struct Run: Equatable {
        let stdout: String
        let stderr: String
        let exit: Int32

        init(stdout: String, stderr: String, exit: Int32) { (self.stdout, self.stderr, self.exit) = (stdout, stderr, exit) }

        init(_ result: CommandResult) {
            self.init(stdout: result.stdout.map { $0 + "\n" }.joined(), stderr: result.stderr.map { $0 + "\n" }.joined(), exit: result.exitCode)
        }
    }

    /// Random numbers that are the same on every run (SplitMix64), so that a case that fails can be found again.
    struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        mutating func one<T>(of items: [T]) -> T { items[Int(next() % UInt64(items.count))] }
        mutating func number(_ range: ClosedRange<Int>) -> Int { range.lowerBound + Int(next() % UInt64(range.count)) }
        /// True once in `times`.
        mutating func hits(_ times: Int) -> Bool { next() % UInt64(times) == 0 }
    }

    /// A report file, whose lists name each unit of each rule once.
    static func report(_ url: URL) throws -> JSONValue {
        let report = try JSONValue.parse(String(contentsOf: url, encoding: .utf8))
        for rule in try #require(report["rules"]?.array) {
            let units = units(rule, "examined") + units(rule, "nothing_to_compare") + units(rule, "skipped")
            #expect(Set(units.map { JSONKey($0) }).count == units.count, "\(rule["id"]?.string ?? ""): \(units)")
            let examined = Set(keys(rule, "examined"))
            for finding in rule["findings"]?.array ?? [] { #expect(examined.contains(JSONKey(finding["unit"]!.string!))) }
        }
        return report
    }

    private static func keys(_ rule: JSONValue, _ list: String) -> [JSONKey] { units(rule, list).map { JSONKey($0) } }

    static func units(_ rule: JSONValue, _ list: String) -> [String] {
        (rule[list]?.array ?? []).map { $0.string ?? $0["unit"]!.string! }
    }

    static func rule(_ report: JSONValue, _ id: String) throws -> JSONValue {
        try #require(report["rules"]?.array?.first { $0["id"]?.string == id })
    }
}
