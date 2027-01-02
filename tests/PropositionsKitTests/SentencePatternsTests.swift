import Foundation
import Testing
@testable import PropositionsKit

/// The table of the extraction prompt that settles recurring sentence patterns (issue 345, specification
/// `proposition-extraction`): its rows, and that each names values a ledger accepts.
struct SentencePatternsTests {
    static let title = "Claim types for sentence patterns that recur"

    /// The cells of each row: number, pattern, claim type, evidence class, cites, reason.
    static func rows() throws -> [[String]] {
        let prompt = try ReleaseDocumentsTests.text("plugins/propositions/docs/EXTRACTION-PROMPT.md")
        return try LedgerSkill.section(prompt, from: "\n## \(title)\n", to: "\n## ").split(separator: "\n")
            .filter { $0.hasPrefix("| ") && !$0.hasPrefix("| #") }
            .map { $0.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) } }
    }

    // spec-example: proposition-extraction / the table of the recurring patterns
    @Test func `The table has its rows, each with values that a ledger accepts`() throws {
        let rows = try Self.rows()
        #expect(rows.map { $0[0] } == ["1", "1a", "2", "2a", "3", "3a", "4", "5", "6", "7", "7a", "8", "8a", "9"])
        let decided = Dictionary(uniqueKeysWithValues: rows.map { ($0[0], $0[2].split(separator: "`").first.map(String.init) ?? "") })
        #expect(decided == ["1": "claim", "1a": "commentary", "2": "claim", "2a": "commentary", "3": "claim", "3a": "commentary", "4": "claim", "5": "claim",
                            "6": "definition", "7": "restatement", "7a": "claim", "8": "claim", "8a": "commentary", "9": "claim"])
        let profiles = Dictionary(uniqueKeysWithValues: LedgerVocabulary.profiles.map { ($0.name, $0) })
        let profile = try #require(profiles["default"]), empirical = try #require(profiles["empirical"])
        for row in rows {
            try #require(row.count == 6, "\(row)")
            let types = row[2].matches(of: #/`([a-z_]+)`/#).map { String($0.1) }.filter { $0 != "introduces" }
            #expect(!types.isEmpty && types.allSatisfy { profile.claimTypes.contains($0) }, "row \(row[0]): \(types)")
            let classes = row[3].matches(of: #/`([a-z_]+)`/#).map { String($0.1) }.filter { !["empirical", "default"].contains($0) }
            #expect((!classes.isEmpty || row[3] == "omit") && classes.allSatisfy { name in
                profile.evidenceClasses.contains(name) || empirical.evidenceClasses.contains(name) && row[3].contains("`\(name)` under the profile `empirical`")
            }, "row \(row[0]): \(classes)")
            // What asserts nothing has no evidence.
            if types.first == "commentary" { #expect(row[3] == "omit" && row[4] == "none", "row \(row[0])") }
        }
    }

    @Test func `The skill and its references point to the table, and the skill fills in what is pending`() throws {
        let skill = LedgerSkill.flat(try LedgerSkill.text("prop-extract"))
        for phrase in [Self.title, "for the new propositions only", "cites pending: <label>", "those of earlier parts included", "every proposition that was already in the ledger and is changed", "One that uses it as a reason (rows 5 and 7a) is cited", "the citations filled in and those still pending"] {
            #expect(skill.contains(phrase), "\(phrase)")
        }
        for name in ["math", "empirical"] {
            let reference = LedgerSkill.flat(try ReleaseDocumentsTests.text("plugins/propositions/skills/prop-extract/references/\(name).md"))
            #expect(reference.contains(Self.title), "\(name)")
        }
        let prompt = try ReleaseDocumentsTests.text("plugins/propositions/docs/EXTRACTION-PROMPT.md")
        #expect(prompt.components(separatedBy: "=== SENTENCE PATTERNS ===").count == 4)
        #expect(!prompt.contains(#""evidence_class":"definitional""#))
    }
}
