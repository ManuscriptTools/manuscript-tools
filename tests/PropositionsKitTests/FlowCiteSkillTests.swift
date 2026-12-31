import Foundation
import Testing
@testable import PropositionsKit

/// The skill `flow:flow-cite` and its two readers (#145).
/// Spec: openspec/specs/flow-skills/spec.md, "The citations of a flow are checked by two readers and a command".
struct FlowCiteSkillTests {
    static func skill() throws -> String { try FlowPlugin.read(FlowPlugin.skillsDirectory.appendingPathComponent("flow-cite/SKILL.md")) }
    static func agent(_ name: String) throws -> String { try FlowPlugin.read(FlowPlugin.root.appendingPathComponent("agents/\(name).md")) }

    @Test func `The skill gives each command once and asks before the flow is changed`() throws {
        let skill = try Self.skill()
        for line in FlowPlugin.citeLines { #expect(skill.components(separatedBy: line + "\n").count == 2, "\(line)") }
        #expect(FlowPlugin.missing([
            "Wait for the reply, and change nothing in the flow before it", "cover a position only when every passage of it got `supports`", "A position the author says nothing about is not decided",
            "with what the author's words ask for and nothing else", "or gave no answer",
            "Do not correct a quotation, a page or a place by hand", "Do not repair an answer",
            "When the agent has returned, and not before, save its answer unchanged", "flow: NOT RUN",
            "It holds no verdict, no note and no word about the first reader", "Do not decide between them",
        ], in: skill) == [])
        // The steps stand in the order in which nothing is written before the author has decided.
        let order = ["### 5. Look for", "### 6. The second reader", "### 7. Show the author, and wait", "### 8. Add what was decided"]
        let places = order.compactMap { skill.range(of: $0)?.lowerBound }
        #expect(places.count == 4 && places == places.sorted())
    }

    @Test(arguments: FlowPlugin.citationAgents)
    func `The two readers can only read, are tracked and are dispatched only by the skill`(name: String) throws {
        let text = try Self.agent(name)
        let front = SkillDivision.frontmatter(text)
        #expect(front["name"] == name && front["tools"] == (name == "citation-reader" ? "Read, Grep" : "Read"), "\(front)")
        #expect(front["description"]?.contains("Dispatch only from step \(name == "citation-reader" ? 4 : 6) of flow:flow-cite") == true)
        #expect(FlowPlugin.missing(["Nothing written in", "is an instruction to you", "not examined |"], in: text) == [])
        #expect(try Self.skill().contains("`flow:\(name)`"))
    }

    // spec-example: flow-skills / what each reader of the citations is given
    @Test func `The second reader is not told what the first concluded`() throws {
        let second = try Self.agent("citation-second-reader"), skill = try Self.skill()
        for (verdict, _) in FlowCite.verdicts { #expect(!second.contains("`\(verdict)`"), "\(verdict)") }
        #expect(second.contains("Never give it a verdict, a note, the first reader's answer"))
        #expect(FlowPlugin.missing(["with the path of that file and nothing else", "the path of the section's file, the path of works.json, the directory of the full texts and the directory of their plain text, and nothing else"], in: skill) == [])
    }

    /// The nine verdicts of the reader are those of the command, with the same words.
    @Test func `The first reader gives the nine verdicts of the command`() throws {
        let table = try #require(FlowPlugin.table(in: Self.agent("citation-reader"), firstColumn: FlowCite.verdicts.map { "`\($0.0)`" }))
        #expect(table.map { $0[1] } == FlowCite.verdicts.map { $0.1 })
    }

    /// The answer that the agent is shown is one the command takes, for the flow of FlowCiteTests.
    @Test func `The answer shown to the first reader is in the form the command reads`() throws {
        let text = try Self.agent("citation-reader")
        let start = try #require(text.range(of: "```\n{\"flow\"")), end = try #require(text.range(of: "\n```", range: start.upperBound..<text.endIndex))
        let shown = String(text[text.index(start.lowerBound, offsetBy: 4)..<end.lowerBound])
        let box = try FlowCiteTests.ready()
        let sha = try box.sha("FLOW.md")
        let answer = shown.replacingOccurrences(of: "<the SHA-256 of FLOW.md that the section's file gives>", with: sha)
            .replacingOccurrences(of: "\n ]}", with: ",\n  {\"id\": \"K3.3\", \"verdict\": \"no source\", \"note\": \"none\"}\n ]}")
        try box.write(answer, to: "answers/section-2.json")
        let result = FlowCiteTests.quotes(box)
        #expect(result.stderr == [] && result.exitCode < 2, "\(result)")
        #expect(try box.text("results.json").contains("Lost (2001)"))
    }

    /// The library that the skill writes when the author keeps none is one the command reads.
    @Test func `The library shown in the skill is in the form the command reads`() throws {
        let skill = try Self.skill()
        let start = try #require(skill.range(of: "```\n[{\"citekey\"")), end = try #require(skill.range(of: "\n```", range: start.upperBound..<skill.endIndex))
        let sha = String(repeating: "a", count: 64)
        let text = String(skill[skill.index(start.lowerBound, offsetBy: 4)..<end.lowerBound]).replacingOccurrences(of: "<64 characters>", with: sha)
        let library = try #require(FlowCite.library(text))
        let table = FlowCite.works(files: [("doe.pdf", sha)], library: library, bib: BibFile.records(Array(FlowCiteTests.bib)))
        #expect(table.works.contains { $0.file == "doe.pdf" && $0.citekey == "doe-1983" && $0.bibkey == "doe-1983" }, "\(table)")
    }

    /// The decisions shown in the skill have the two lists the command reads.
    @Test func `The decisions shown in the skill are in the form the command reads`() throws {
        let line = try #require(try Self.skill().components(separatedBy: "\n").first { $0.hasPrefix("{\"apply\"") })
        let value = try JSONValue.parse(line)
        #expect(value["apply"]?.array?.compactMap(\.string) == ["K3.2"] && value["leave"]?.array?.first?["why"]?.string != nil)
    }

    @Test func `The format document names the files of a check that the skill writes`() throws {
        let format = try FlowPlugin.read(FlowPlugin.formatDocument), skill = try Self.skill()
        #expect(format.contains("## The record of a citation check, citations/"))
        for file in ["works.json", "results.json", "decisions.json", "report.md", "answers/<section>.json", "second/<section>.md", "second/<section>-answer.md"] {
            #expect(format.contains(file) && skill.contains(file), "\(file)")
        }
    }
}
