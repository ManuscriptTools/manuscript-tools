import Foundation
import Testing
@testable import PropositionsKit

/// Two documents that issue 170 brings up to the 0.24.x release: the README of the propositions
/// plugin names every agent the plugin ships, and step 3 of docs/RELEASE-FLOW.md says where the
/// release notes of a plugin version are.
struct ReleaseDocumentsTests {
    static func text(_ rel: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(rel), encoding: .utf8)
    }

    /// Issue 343: the tags with two hyphens have two uses, and the second needs one for the release before the limit.
    @Test func `The release document names both uses of the tag for version ranges`() throws {
        let paragraph = try LedgerSkill.section(try Self.text("docs/RELEASE-FLOW.md"), from: "**Tags for version ranges.**", to: "\n\n")
        for phrase in ["in two cases", "writes a version range for another", "with `engines` in its `plugin.json`", "Claude Code v2.1.323 or later",
                       "No plugin here has `engines`", "tag the last release before that change as well", "`claude plugin tag --push`"] {
            #expect(paragraph.contains(phrase), "\(phrase)")
        }
        for plugin in try FileManager.default.contentsOfDirectory(atPath: repositoryRoot.appendingPathComponent("plugins").path) where !plugin.hasPrefix(".") {
            #expect(!(try Self.text("plugins/\(plugin)/.claude-plugin/plugin.json")).contains("\"engines\""), "\(plugin) has `engines`: the document says that none has")
        }
    }

    /// The `name:` line of the frontmatter of each agent file of the propositions plugin.
    static func agentNames() throws -> [String] {
        let directory = repositoryRoot.appendingPathComponent("plugins/propositions/agents")
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".md") }.sorted()
        return try files.map { file in
            let lines = try text("plugins/propositions/agents/\(file)").feedLines
            let line = try #require(lines.first { $0.hasPrefix("name: ") }, "\(file) has no name line")
            return String(line.dropFirst("name: ".count)).trimmingCharacters(in: .whitespaces)
        }
    }

    @Test func `The propositions README names every agent of the plugin as its file names it`() throws {
        let readme = try Self.text("plugins/propositions/README.md")
        let names = try Self.agentNames()
        #expect(names.count == 6, "\(names)")
        for name in names {
            #expect(readme.contains("`\(name)`"), "README.md does not name the agent `\(name)`")
        }
        for needle in [
            "- **Agents** (`agents/`): six, each with Read as its only tool and dispatched only from the skill steps its file names; the skills call each one `propositions:<name>`.",
            "`flow-reader` reads a flow from the top for the sequential reading of `prop-proofread` (findings of eight kinds)",
            "`flow-sentence-checker` checks every point and position of a range of ideas against six items for the sentence check of `prop-proofread`",
            "`flow-agreement-checker` compares the text of a manuscript with the positions of a range of ideas for the agreement check of `prop-proofread`",
            "`flow-text-reader` reads the written text from the top for its text reading, without the flow",
        ] {
            #expect(readme.contains(needle), "README.md lacks \(needle)")
        }
    }

    @Test func `Step 3 of the release document says where the release notes of a plugin version are`() throws {
        let text = try Self.text("docs/RELEASE-FLOW.md")
        let start = try #require(text.range(of: "## 3. Release notes"))
        let end = try #require(text.range(of: "## 4. ", range: start.upperBound..<text.endIndex))
        let step = String(text[start.lowerBound..<end.lowerBound])
        for needle in [
            "The release notes of a plugin version are its section of `CHANGELOG.md` at the repository root, and the section of each new version MUST carry the statement above.",
            "A plugin version has an annotated tag only, `<plugin>-v<X.Y.Z>`",
            "is not published as a GitHub release, which this repository now makes for the command-line binary only",
            "Pinned entry-point contract unchanged",
        ] {
            #expect(step.contains(needle), "step 3 of docs/RELEASE-FLOW.md lacks \(needle)")
        }
    }
}
