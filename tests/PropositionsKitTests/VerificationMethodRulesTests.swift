import Foundation
import Testing

/// The rules of `docs/VERIFICATION.md` for the methods that have no checklist to convert (issue 21).
struct VerificationMethodRulesTests {
    static let methods = ["lean", "exact_certificate", "cas", "cross_model", "human"]

    func section() throws -> String {
        let text = try String(contentsOf: repositoryRoot.appending(path: "plugins/propositions/docs/VERIFICATION.md"), encoding: .utf8)
        let start = try #require(text.range(of: "\n### Other methods\n"))
        return String(text[start.lowerBound...])
    }

    @Test(arguments: VerificationMethodRulesTests.methods)
    func `Each method says when each status is given`(method: String) throws {
        let section = try self.section()
        let start = try #require(section.range(of: "\n#### \(method)\n"))
        let end = section.range(of: "\n#### ", range: start.upperBound..<section.endIndex)?.lowerBound ?? section.endIndex
        for status in ["supported", "partial", "refuted", "unresolved"] {
            #expect(section[start.upperBound..<end].contains("\n| `\(status)` | "), "\(method) has no rule for \(status)")
        }
        #expect(section[start.upperBound..<end].contains("`evidence_ref` is"))
        #expect(section[..<start.lowerBound].contains("**`not_attempted` is a decision, not a gap.**"))
    }
}
