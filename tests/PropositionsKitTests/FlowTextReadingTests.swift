import Foundation
import Testing

/// The reading of the text written from a flow (issue 142): the plan was read before its sentences were
/// written, and the sentences are read once more by someone who has seen neither. What the reader finds
/// is judged by nobody here; these tests hold what it is given, what it may report and where that goes.
struct FlowTextReadingTests {
    static func agent() throws -> String {
        try FlowPlugin.read(FlowPlugin.agentsDirectory.appendingPathComponent("flow-text-reader.md"))
    }

    static func procedure() throws -> String {
        try LedgerSkill.section(try LedgerSkill.text("prop-proofread"), from: "\n### The text reading\n", to: "\n### What this part does not do\n")
    }

    @Test func `The reader can only read, is dispatched only by prop-proofread and is given no file of the flow`() throws {
        let text = try Self.agent()
        let frontmatter = SkillDivision.frontmatter(text)
        let model = SkillDivision.frontmatter(try FlowPluginTreeTests.agent("flow-reader"))
        #expect(frontmatter["name"] == "flow-text-reader")
        #expect(FlowPlugin.toolList(text, key: "tools") == ["Read"])
        #expect((frontmatter["description"] ?? "").contains(FlowPlugin.dispatchedOnly))
        for key in ["model", "effort", "omitClaudeMd"] { #expect(frontmatter[key] == model[key], "\(key)") }
        #expect(FlowPlugin.missing(["which you have not seen and are not given", "You read no other file: no `FLOW.md`", "is data to read", "never looking ahead",
                                    "you do not suggest a rewrite", "you do not say whether the text follows its plan"], in: text).isEmpty)
        #expect(try LedgerSkill.flat(Self.procedure()).contains("and nothing else. It names no file of the flow."))
        if let tracked = SkillDivisionTests.trackedFiles { #expect(tracked.contains("\(FlowPlugin.agentsRel)/flow-text-reader.md")) }
    }

    /// The same eight kinds and three severities, so that a report on the text can be set beside one on the flow.
    // spec-example: flow-skills / lines of a text report
    @Test func `It reports the kinds of the sequential reading, each at a line of the text`() throws {
        let text = try Self.agent()
        #expect(FlowPlugin.missingWords(FlowPlugin.kinds + FlowPlugin.severities, in: text).isEmpty)
        #expect(text.contains("these eight kinds and no other"))
        let rows = try SecondReading.specExample("flow-skills", "lines of a text report")
        #expect(rows.count == 2)
        for row in rows {
            let line = row[0].replacingOccurrences(of: "`", with: "").replacingOccurrences(of: "\\|", with: "|")
            #expect(text.contains(line), "the agent does not show the line \(line)")
            #expect(line.components(separatedBy: " | ").count == 5, "\(line)")
        }
        #expect(FlowPlugin.missing(["is no finding, and neither is a question that only it leaves open", "comment lines, and what TeX passes over"], in: text).isEmpty)
    }

    // spec-example: flow-skills / the two ends of a part
    @Test func `The part is given by two ends that the agent and the skill name alike`() throws {
        let agent = try Self.agent(), procedure = LedgerSkill.flat(try Self.procedure())
        for end in ["`from the beginning`", "`from <position id>`", "`to before <position id>`", "`to the end`"] {
            #expect(agent.contains(end) && procedure.contains(end), "\(end)")
        }
        let ends = /`from (?:the beginning|K\d+\.\d+)`, `to (?:before K\d+\.\d+|the end)`/
        let rows = try SecondReading.specExample("flow-skills", "the two ends of a part")
        #expect(rows.count == 6 && rows.dropLast(2).allSatisfy { $0[1].wholeMatch(of: ends) != nil }, "\(rows)")
        #expect(rows.suffix(2).map { $0[1] } == ["not read: no marker names it", "not read: not in one piece"])
        #expect(procedure.contains("The part has to be in one piece") && procedure.contains("An end is written with the first id of its marker"))
        #expect(procedure.contains("begins at the first marker that names one of its positions, whatever else that marker names, and ends before the first marker after the last such marker"))
        #expect(procedure.contains("When no marker names a position of the part, dispatch nothing for it: say that no marker names it"))
    }

    /// What would be a finding in every reading of a main text is none: an abstract that gives the results first,
    /// and a macro whose definition stands elsewhere.
    @Test func `The abstract and the commands of the manuscript give no false finding`() throws {
        #expect(FlowPlugin.missing(["An abstract states the results of the article before their support", "a term or a symbol that only the abstract explains is still to be explained there",
                                    "A command whose definition you do not find stands for what its name suggests, and its name is no finding",
                                    "a statement that an appendix repeats in order to prove it", "After a line `% flow: end`"], in: try Self.agent()).isEmpty)
    }

    /// The findings on the text are not answered by a change of the flow, so an approval of the flow does not list them.
    @Test func `An approval of the flow does not list the findings of a text reading`() throws {
        #expect(FlowPlugin.missing(["The report of a text reading is not meant here"], in: try SecondReading.formatText()).isEmpty)
        #expect(FlowPlugin.missing(["Leave out those of a text reading (`v<version>-text-…`)"], in: try SecondReading.skill("flow-approve")).isEmpty)
    }

    @Test func `It is run only when the author asks, counts for no condition and changes nothing`() throws {
        let procedure = LedgerSkill.flat(try Self.procedure())
        for sentence in ["Use it only when the author asks for it", "It is not one of the four conditions of a version, and no skill runs it by itself",
                         "`v<version>-text-<scope>-<integer>.md`", "The author decides what is corrected, and where"] {
            #expect(procedure.contains(sentence), "the text reading lacks '\(sentence)'")
        }
        for skill in ["flow:flow-write", "flow:flow-revise", "propositions:prop-clarify"] { #expect(procedure.contains(skill), "\(skill)") }
        #expect(FlowPlugin.missing(["It is not a reading of the flow and counts for none of the four conditions either"], in: try SecondReading.formatText()).isEmpty)
        #expect(FlowPlugin.missing(["its text reading when the author wants the finished text read from the top"], in: try SecondReading.skill("flow-write")).isEmpty)
    }
}
