import Foundation
import Testing

@testable import PropositionsKit

/// What the text of some skills and documents has to say. The pytest suite held these until issue 328.
struct SkillPromisesTests {
    private static func document(_ path: String) throws -> String {
        try String(contentsOf: repositoryRoot.appending(path: "plugins/propositions/docs/" + path), encoding: .utf8)
    }
    private static func section(_ text: String, _ heading: String) throws -> String {
        try LedgerSkill.section(text, from: "\n## \(heading)\n", to: "\n## ")
    }

    // MARK: - Onboarding

    /// Every later skill opens `main.jsonl`.
    @Test func `Onboarding creates an empty ledger and lists it first`() throws {
        let text = try LedgerSkill.text("prop-onboard")
        #expect(try LedgerSkill.section(text, from: "**Dry-run listing.**", to: "**Scaffold on confirm.**").contains("`main.jsonl`"))
        #expect(try LedgerSkill.section(text, from: "**Scaffold on confirm.**", to: "**Hand off.**").contains("empty `main.jsonl`"))
    }

    // MARK: - The whole article

    @Test func `The whole-article skill keeps no progress, writes nothing and answers nothing for the author`() throws {
        let text = LedgerSkill.flat(try LedgerSkill.text("prop-all"))
        for phrase in ["no progress file", "determine the state again", "writes nothing", "never answers a confirmation"] {
            #expect(text.contains(phrase), "\(phrase)")
        }
        #expect(try CompositionSkill.sharedText().contains("shasum -a 256"))
        let front = SkillDivision.frontmatter(try LedgerSkill.text("prop-all"))
        for skill in ["prop-extract", "prop-next", "prop-clarify", "prop-validate"] {
            #expect(front["description"]?.contains("/propositions:\(skill)") == true, "\(skill)")
        }
    }

    @Test func `The coverage of a ledger is judged from the uncovered runs`() throws {
        let text = LedgerSkill.flat(try Self.section(try CompositionSkill.sharedText(), "Determine the state"))
        for phrase in ["\\begin{document}", "\\end{document}", "exit code", "LaTeX commands", "headings", "front matter",
                       "author statements", "appendix instruments", "bibliography", "location", "Pass these runs"] {
            #expect(text.contains(phrase), "\(phrase)")
        }
    }

    @Test func `Three steps run only on request, and the skill stops where it cannot go on`() throws {
        let text = try LedgerSkill.text("prop-all")
        let steps = try Self.section(text, "Steps that run only on request")
        #expect(SkillDivision.tableRows(steps).compactMap(\.first).filter { $0.contains("/propositions:") }
                == ["`/propositions:prop-proofread`", "`/propositions:prop-audit`", "`/propositions:prop-clarify`"])
        #expect(LedgerSkill.flat(steps).contains("only when the user asks"))
        let stop = LedgerSkill.flat(try Self.section(text, "When to stop"))
        for phrase in ["declines", "exit 2", "Do not retry", "work around", "again resumes"] { #expect(stop.contains(phrase), "\(phrase)") }
    }

    @Test func `The read-out reports what the article owes, and the report has ten items`() throws {
        let text = try CompositionSkill.sharedText()
        let reading = LedgerSkill.flat(try Self.section(text, "Read-out"))
        #expect(reading.contains("without `--partial`") && reading.contains("finding"))
        let items = try Self.section(text + "\n## ", "Report").matches(of: /(?m)^\d+\. (.+)$/).map { String($0.1) }
        let words = ["state", "validator", "uncovered", "roles", "moves", "findings", "read-out", "files written", "optional", "next step"]
        try #require(items.count == words.count, "\(items)")
        for (item, word) in zip(items, words) { #expect(item.contains(word), "\(item)") }
    }

    // MARK: - The hint of prop-next

    @Test func `The skill for the next sentence takes its hint from the list of links`() throws {
        let raw = try LedgerSkill.section(try LedgerSkill.text("prop-next"), from: "### N1", to: "## Report"), text = LedgerSkill.flat(raw)
        let calls = raw.split(separator: "\n").filter { $0.contains("structure links catalog") && $0.contains("${CLI[@]}") }
        #expect(raw.contains("structure links sentence") && text.contains("--no-text --vocabulary=\"$VOCABULARY\" --format=json"))
        try #require(calls.count == 1)
        #expect(text.contains("--kind=next") && text.contains("neither `--type` nor `--label`"))
        #expect(!calls[0].contains("--type") && !calls[0].contains("--label"))
        for phrase in ["Add up the rows by `to`", "`END` counts as a value", "first appear in the listing", "observed paths, not a rule",
                       "does not change the order of the candidates", "does not choose the relation", "up to three", "top-level `position`",
                       "`END` is not a move", "a candidate that starts a new paragraph", "has no `move`", "no `next` path", "exits non-zero",
                       "**Does**", "`none fits`"] {
            #expect(text.contains(phrase), "\(phrase)")
        }
    }

    /// No annotated manuscript has these two yet, so nothing is seen; the query is not refused (issue 126).
    @Test(arguments: [("raise-objection", "next"), ("illustration", "paragraph")])
    func `The shipped list of links answers for a value that no manuscript has`(value: String, kind: String) throws {
        let catalog = repositoryRoot.appending(path: "plugins/propositions/catalog").path
        let result = PropositionsCLI.run(["structure", "links", "catalog", "--from", value, "--kind", kind, "--unseen", "--format", "json",
                                          "--vocabulary", catalog + "/vocabulary.yaml", "--catalog", catalog + "/links.csv"], workingDirectory: repositoryRoot)
        try #require(result.exitCode == 0, "\(result.stderr)")
        let answer = try JSONValue.parse(result.stdout.joined(separator: "\n"))
        #expect(answer["seen"]?.array?.isEmpty == true && answer["unseen"]?.array?.isEmpty == false)
    }

    // MARK: - Vocabularies and notes

    /// The first cell of each row of the table under a heading, without its backticks.
    private static func values(_ text: String, under heading: String) throws -> [String] {
        let lines = text.components(separatedBy: "\n")
        let start = try #require(lines.firstIndex { $0.hasPrefix("#") && $0.hasSuffix(heading) }, "\(heading)")
        return lines[(start + 1)...].prefix { !$0.hasPrefix("#") }.compactMap { $0.firstMatch(of: /^\|\s*`([^`]+)`\s*\|/).map { String($0.1) } }
    }

    @Test(arguments: ["STRUCTURE.md", "vocabulary.md"]) func `The documents list the vocabularies of the validator`(name: String) throws {
        let text = try Self.document(name)
        #expect(try Self.values(text, under: "Relations (10)") == StructureVocabulary.relations)
        #expect(try Self.values(text, under: "Commitment kinds (7)") == StructureVocabulary.kinds)
        #expect(try Self.values(text, under: "Section roles (10)") == StructureVocabulary.roles)
    }

    @Test func `The document on verification records lists every method and status`() throws {
        let text = try Self.document("VERIFICATION.md")
        for value in LedgerVocabulary.verificationMethods + VerificationRecord.statuses + ["x-"] { #expect(text.contains("`\(value)`"), "\(value)") }
    }

    /// The definitions that the hint and the annotator go by (issue 126).
    @Test func `The shipped vocabulary covers objections and worked examples`() throws {
        let text = try String(contentsOf: repositoryRoot.appending(path: "plugins/propositions/catalog/vocabulary.yaml"), encoding: .utf8)
        let data = try CatalogFile.parse(text)
        let moves = try #require(data["moves"]?.array), types = try #require(data["paragraph_types"]?.array)
        func words(_ list: [JSONValue], _ id: String) throws -> (does: String, not: String) {
            let entry = try #require(list.first { $0["id"]?.string == id }, "\(id)")
            return (entry["does"]?.string ?? "", entry["not"]?.string ?? "")
        }
        for entry in moves + types { #expect(entry["does"]?.string?.hasSuffix(".") == true && entry["zh"]?.string?.isEmpty == false, "\(entry)") }
        let raised = try words(moves, "raise-objection"), ruled = try words(moves, "rule-out"), illustration = try words(types, "illustration")
        #expect(raised.does.contains("objection") && raised.not.contains("rule-out") && raised.not.contains("qualify"))
        #expect(ruled.does.contains("competing explanation") && ruled.does.contains("objection"))
        #expect(illustration.not.contains("setup") && illustration.not.contains("give-example"))
        #expect(!moves.contains { $0["id"]?.string == "reply" } && !types.contains { $0["id"]?.string == "objection-reply" })
        #expect(try words(types, "discussion").does.contains("objection"))
    }

    /// A note names a choice that was close, and only then (issue 34).
    @Test func `A note has one form and four occasions`() throws {
        let form = "runner-up: <the other choice>; lost because <reason>"
        for text in [try Self.document("vocabulary.md"), try Self.document("STRUCTURE.md"), try LedgerSkill.text("prop-annotate")] {
            #expect(LedgerSkill.flat(text).contains(form))
        }
        let guide = try LedgerSkill.section(try Self.document("vocabulary.md") + "\n## ", from: "## Recording the decision", to: "\n## ")
        #expect(LedgerSkill.flat(guide).contains("exactly these four cases, and in no other") && guide.contains("--moves-only"))
        #expect(guide.matches(of: #/(?m)^(\d+)\. /#).map { String($0.1) } == ["1", "2", "3", "4"])
        let fixture = try String(contentsOf: repositoryRoot.appending(path: "tests/fixtures/structure/discourse.jsonl"), encoding: .utf8)
        let records = try fixture.split(separator: "\n").map { try JSONValue.parse(String($0)) }
        let notes = records.compactMap { $0["note"]?.string }.filter { !$0.isEmpty }
        #expect(!notes.isEmpty && notes.count * 2 < records.count)
        #expect(notes.allSatisfy { $0.hasPrefix("runner-up: ") && $0.contains("lost because") })
    }
}
