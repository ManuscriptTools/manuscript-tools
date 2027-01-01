import Foundation
import Testing

/// What the recorded answers hold (`RecordedPython`, issue 328). A record in which most runs were refusals would not
/// notice a changed answer, so each tool is asked for answers of each format and option, and of every kind of finding.
struct RecordedPythonTests {
    struct Kind: Sendable, CustomTestStringConvertible {
        let tool: String
        /// Each stands in the arguments; one that starts with `no ` does not.
        var options: [String] = []
        let exit: Int
        /// At least so many runs.
        let runs: Int
        /// Each stands in the output of at least one of the runs.
        var shown: [String] = []
        /// At least so many files written by the runs together.
        var files = 0
        var testDescription: String { "\(tool) \(options.joined(separator: " ")) \(exit)" }
    }

    static let ledgerRules = ["R1] ", "R1-retired] ", "R1.5] ", "R2] ", "R3] ", "R4] ", "R7] ", "R8] ", "R9] ", "R10] ", "R11] ", "R12] ", "R13] "].map { "  [" + $0 }
    static let structureRules = ["[FAIL] S1", "[FAIL] S2", "[FAIL] S3", "[FAIL] S4", "[FAIL] S5", "[FAIL] S9", "[WARN] S2", "[WARN] S4", "[WARN] S6", "[WARN] S7", "[WARN] S8"]
    static let structureJSON = ["\"S1\"", "\"S2\"", "\"S3\"", "\"S4\"", "\"S5\"", "\"S6\"", "\"S7\"", "\"S8\"", "\"S9\""]

    static let kinds: [Kind] = [
        Kind(tool: "validate-propositions", options: ["no --strict"], exit: 0, runs: 20, shown: ["[PASS] R1 ", "[PASS] R13", "[WARN] R1.5", "[WARN] source.parts", "  [R13]", "  [R3]"]),
        Kind(tool: "validate-propositions", options: ["no --strict"], exit: 1, runs: 100, shown: ledgerRules),
        Kind(tool: "validate-propositions", options: ["--strict"], exit: 0, runs: 3),
        Kind(tool: "validate-propositions", options: ["--strict"], exit: 1, runs: 20, shown: ledgerRules.filter { !$0.contains("R7]") && !$0.contains("R9]") }),
        Kind(tool: "validate-propositions", options: ["view-ordinal"], exit: 0, runs: 2),
        Kind(tool: "validate-structure", options: ["text", "no --partial"], exit: 1, runs: 50, shown: structureRules),
        Kind(tool: "validate-structure", options: ["json", "no --partial"], exit: 1, runs: 50, shown: structureJSON),
        Kind(tool: "validate-structure", options: ["text", "--partial"], exit: 1, runs: 30, shown: ["[FAIL] S2", "[INFO] S4", "[INFO] S5"]),
        Kind(tool: "validate-structure", options: ["json", "--partial"], exit: 1, runs: 30, shown: structureJSON),
        Kind(tool: "validate-structure", options: ["text"], exit: 0, runs: 15, shown: ["[PASS] S1", "[WARN] S6", "[WARN] S8"]),
        Kind(tool: "validate-structure", options: ["json"], exit: 0, runs: 15, shown: structureJSON),
        Kind(tool: "validate-verification", exit: 0, runs: 40, shown: ["[WARN] disagreement"]),
        Kind(tool: "validate-verification", exit: 1, runs: 100, shown: (1...6).map { "[V\($0)] " }),
        Kind(tool: "proofread-to-verification", options: ["no --allow-unmatched", "no --checker"], exit: 0, runs: 20, shown: ["\"supported\"", "\"partial\"", "\"not_attempted\""]),
        Kind(tool: "proofread-to-verification", options: ["--allow-unmatched"], exit: 0, runs: 30, shown: ["— skipped", "gives only an id prefix"]),
        Kind(tool: "proofread-to-verification", options: ["--checker"], exit: 0, runs: 20, shown: ["\"checker\""]),
        Kind(tool: "proofread-to-verification", exit: 1, runs: 100, shown: ["unknown checklist mark", "matches no ledger proposition", "has no quoted text snippet", "which ends no line"]),
        Kind(tool: "check-extraction-coverage", options: ["json"], exit: 0, runs: 15, shown: ["\"excluded\": [\n", "\"warnings\": [\n"]),
        Kind(tool: "check-extraction-coverage", options: ["json"], exit: 1, runs: 25, shown: ["\"uncovered\": [\n"]),
        Kind(tool: "check-extraction-coverage", options: ["no json"], exit: 0, runs: 12, shown: ["OK", "  excluded", "  WARNING"]),
        Kind(tool: "check-extraction-coverage", options: ["no json"], exit: 1, runs: 50, shown: ["  UNCOVERED", "FAIL: "]),
        Kind(tool: "audit-code-manuscript", options: ["md"], exit: 1, runs: 40, shown: ["## Definite", "## Fyi"]),
        Kind(tool: "audit-code-manuscript", options: ["json"], exit: 1, runs: 40, shown: ["\"severity\": \"definite\"", "\"severity\": \"FYI\""]),
        Kind(tool: "audit-code-manuscript", options: ["md"], exit: 0, runs: 8),
        Kind(tool: "audit-code-manuscript", options: ["json"], exit: 0, runs: 8),
        Kind(tool: "audit-theorem-boundaries", options: ["no --jsonl", "no md", "no json", "no text"], exit: 0, runs: 15, shown: ["theorem", "proof", "WARN: "]),
        Kind(tool: "audit-theorem-boundaries", options: ["text"], exit: 0, runs: 5, shown: ["theorem", "proof", "WARN: "]),
        Kind(tool: "audit-theorem-boundaries", options: ["md"], exit: 0, runs: 15, shown: ["| theorem", "| proof"]),
        Kind(tool: "audit-theorem-boundaries", options: ["json"], exit: 0, runs: 15, shown: ["\"theorem\"", "\"proof\""]),
        Kind(tool: "audit-theorem-boundaries", options: ["--jsonl"], exit: 0, runs: 20, shown: ["[summary]", "OK: "]),
        Kind(tool: "audit-theorem-boundaries", options: ["--jsonl"], exit: 1, runs: 4, shown: ["FAIL: ", "  - prop "]),
        Kind(tool: "refresh-prop-locations", options: ["no --dry-run"], exit: 0, runs: 30, shown: ["✓ ", "updated: "], files: 20),
        Kind(tool: "refresh-prop-locations", options: ["no --dry-run"], exit: 1, runs: 40, shown: ["✓ ", "⚠ ", "R1 match failed: 1", "anchor failed: 1"], files: 20),
        Kind(tool: "refresh-prop-locations", options: ["--dry-run"], exit: 0, runs: 5, shown: ["✓ ", "(dry-run"]),
        Kind(tool: "structure-batch", options: ["split", "no --moves-only"], exit: 0, runs: 20, files: 60),
        Kind(tool: "structure-batch", options: ["split", "--moves-only"], exit: 0, runs: 20, files: 60),
        Kind(tool: "structure-batch", options: ["merge", "no --moves-only"], exit: 0, runs: 10, files: 20),
        Kind(tool: "structure-batch", options: ["merge", "--moves-only"], exit: 0, runs: 10, files: 20),
        Kind(tool: "assign-prop-ids", options: ["no --out"], exit: 0, runs: 60),
        Kind(tool: "assign-prop-ids", options: ["--out"], exit: 0, runs: 2, files: 1),
        Kind(tool: "assign-prop-ids", exit: 1, runs: 20),
        Kind(tool: "migrate-json-to-jsonl", options: ["no --delete-input", "no --jsonl-out"], exit: 0, runs: 4, files: 8),
        Kind(tool: "migrate-json-to-jsonl", options: ["--delete-input"], exit: 0, runs: 1, files: 2),
        Kind(tool: "migrate-json-to-jsonl", options: ["--jsonl-out"], exit: 0, runs: 1, files: 2),
        Kind(tool: "migrate-prop-id-to-uuid", exit: 0, runs: 8, files: 16),
        Kind(tool: "validate-tschema", exit: 1, runs: 25, shown: [1, 2, 4, 5, 6].map { "[T\($0)] " }),
        Kind(tool: "validate-tschema", exit: 0, runs: 15, shown: ["NO ERRORS", "[T3] ", "[T7] "]),
        Kind(tool: "run-audit", exit: 0, runs: 8, files: 8),
        Kind(tool: "run-audit", exit: 1, runs: 6, files: 6),
        Kind(tool: "prop-extract-range-block", exit: 0, runs: 30, shown: ["range is free"]),
        Kind(tool: "prop-extract-merge-block", exit: 0, runs: 20, files: 20),
        Kind(tool: "prop-annotate-summary-block", exit: 0, runs: 50),
    ]

    @Test(arguments: kinds) func `A tool has answers of each kind`(kind: Kind) throws {
        let url = repositoryRoot.appendingPathComponent("tests/fixtures/retired-python/\(kind.tool).json")
        let answers = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: Any]])
        let runs = answers.values.filter { answer in
            let arguments = (answer["arguments"] as? [String] ?? []).joined(separator: " ").replacingOccurrences(of: "=", with: " ").split(separator: " ").map(String.init)
            return answer["exit"] as? Int == kind.exit && !(answer["stderr"] as? String ?? "").hasSuffix(RecordedPython.traceback)
                && kind.options.allSatisfy { $0.hasPrefix("no ") ? !arguments.contains(String($0.dropFirst(3))) : arguments.contains($0) }
        }
        #expect(runs.count >= kind.runs, "\(runs.count) runs")
        let printed = runs.map { ($0["stdout"] as? String ?? "") + ($0["stderr"] as? String ?? "") }
        #expect(kind.shown.filter { text in !printed.contains { $0.contains(text) } } == [])
        #expect(runs.reduce(0) { $0 + ($1["files"] as? [String: String] ?? [:]).count } >= kind.files)
    }
}
