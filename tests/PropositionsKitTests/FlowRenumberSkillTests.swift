import Foundation
import Testing
@testable import PropositionsKit

/// The skill `flow:flow-renumber` and what the format says about records of an earlier numbering
/// (#184). The commands themselves are tested in FlowRenumberTests, FlowRenumberCheckTests and
/// FlowIDTests; the runs here put the skill's steps one after another.
struct FlowRenumberSkillTests {
    static func text(_ rel: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(rel), encoding: .utf8)
    }

    // spec-example: flow-skills / text that is and is not allowed in the flow plugin
    @Test func `The two scripts are those of propositions with the name changed, and the lock is the same`() throws {
        let names = [("of the propositions plugin", "of the flow plugin"), ("(propositions-<marketplace>)", "(flow-<marketplace>)"),
                     ("propositions|propositions-*", "flow|flow-*"), ("say \"propositions: ", "say \"flow: "),
                     ("propositions: NOT RUN", "flow: NOT RUN"), ("propositions: YOUR OWN BUILD", "flow: YOUR OWN BUILD"), ("a ledger or an outline", "a flow")]
        for script in ["fetch-cli.sh", "run-cli.sh"] {
            let expected = names.reduce(try Self.text("plugins/propositions/hooks/\(script)")) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
            #expect(try Self.text("plugins/flow/hooks/\(script)") == expected, "\(script)")
            // What the plugin says of itself and where it writes: the binary and its release keep their name.
            #expect(!expected.contains("propositions: ") && !expected.contains("propositions-*"), "\(script)")
        }
        for file in ["cli.lock", "hooks.json"] {
            #expect(try Self.text("plugins/flow/hooks/\(file)") == Self.text("plugins/propositions/hooks/\(file)"), "\(file)")
        }
        let line = "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/run-cli.sh\" \"${CLAUDE_PLUGIN_DATA}\" flow "
        #expect(FlowPlugin.commandProblems("```bash\n\(line)renumber-check \"<directory>\"\n```\n", file: "x.md") == [])
        for refused in ["\(line)id \"<directory>\" K3.4", "\(line)renumber \"<directory>\" --write --all", "propositions flow renumber x"] {
            #expect(FlowPlugin.commandProblems("```bash\n\(refused)\n```\n", file: "x.md").count == 1, "\(refused)")
        }
    }

    @Test(arguments: [("flow-test", nil), ("flow", nil), ("propositions-test", "the plugin's data directory is not known here"), ("flowers", "the plugin's data directory is not known here")] as [(String, String?)])
    func `The launcher of flow runs the pinned binary from its own data directory only`(data: String, refusal: String?) throws {
        let box = FileManager.default.temporaryDirectory.appendingPathComponent("flow-hook-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: box) }
        let hooks = box.appendingPathComponent("hooks"), bin = box.appendingPathComponent("\(data)/bin")
        for directory in [hooks, bin] { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        try FileManager.default.copyItem(at: FlowPlugin.root.appendingPathComponent("hooks/run-cli.sh"), to: hooks.appendingPathComponent("run-cli.sh"))
        try FetchHookTests.goodLock.write(to: hooks.appendingPathComponent("cli.lock"), atomically: true, encoding: .utf8)
        let binary = bin.appendingPathComponent("propositions-\(FetchHookTests.hash)")
        try FetchHookTests.payload.write(to: binary, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [hooks.appendingPathComponent("run-cli.sh").path, bin.deletingLastPathComponent().path, "flow", "check"]
        process.standardOutput = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        #expect(output == (refusal.map { "flow: NOT RUN (\($0))\n" } ?? "2\n[flow]\n[check]\n") && process.terminationStatus == (refusal == nil ? 0 : 3))
    }

    // spec-example: flow-skills / what a run does
    @Test func `The skill asks first, checks directly after the write, and stops where it has to`() throws {
        let skill = try Self.text("plugins/flow/skills/flow-renumber/SKILL.md")
        #expect(FlowPlugin.missing([
            "every id is in order. Say so and stop", "list them, name `flow:flow-revise`, and stop",
            "directly after it, before anything else is changed, `flow renumber-check`",
            "The check ends with any other code: stop. Change nothing more",
            "stop: the markers have to be put right first", "Do not write the entry while a difference is left", "Do not change `FLOW.md`",
            "leave it, and name it in the report", "ids in those words are those of the version before", "do not guess from a marker whether it was changed",
            "When the author wants the order changed first, that is `flow:flow-revise`",
            "then change nothing, say so, say what the author can do",
            "The ids inside a tag `v<integer>: …` stay",
        ], in: skill) == [])
        let write = try #require(skill.range(of: "### 4. Renumber and check")), change = try #require(skill.range(of: "### 5. The other places"))
        #expect(write.lowerBound < change.lowerBound)
        for line in FlowPlugin.toolLines { #expect(skill.components(separatedBy: line + "\n").count == 2, "\(line)") }
        // The skills that read records say how an id of an earlier version is read.
        for reader in ["flow-approve", "flow-status", "flow-revise", "flow-write"] {
            #expect(FlowPlugin.missing(["read through the mapping files", "\"Renumbering the positions\""], in: try Self.text("plugins/flow/skills/\(reader)/SKILL.md")) == [], "\(reader)")
        }
        // A renumbering without its entry is finished before anything else is done, and a change after one is read again.
        for stops in ["flow-approve", "flow-status", "flow-revise", "flow-sync", "flow-write"] {
            #expect(FlowPlugin.missing(["renumbering is unfinished"], in: try Self.text("plugins/flow/skills/\(stops)/SKILL.md")) == [], "\(stops)")
        }
        #expect(FlowPlugin.missing(["the renumbering of the flow is unfinished"], in: try FlowPlugin.read(FlowPlugin.proofread)) == [])
        #expect(FlowPlugin.missing(["in a version made by renumbering, from the renumbering on"], in: try Self.text("plugins/flow/skills/flow-revise/SKILL.md")) == [])
        #expect(FlowPlugin.missing(["or the version was made by renumbering, add the lines"], in: try Self.text("plugins/flow/skills/flow-sync/SKILL.md")) == [])
        for writer in ["flow-revise", "flow-sync"] {
            #expect(FlowPlugin.missing(["from before it do not count"], in: try Self.text("plugins/flow/skills/\(writer)/SKILL.md")) == [], "\(writer)")
        }
        #expect(FlowPlugin.missing(["Read an id in an entry of version `v` through every mapping file whose version is greater than `v`"],
                                   in: try Self.text("plugins/propositions/agents/flow-sentence-checker.md")) == [])
    }

    // spec-example: flow-file / which position a record names
    @Test func `The table of the format document is what the command answers`() throws {
        let document = try Self.text("plugins/flow/docs/FLOW.md")
        #expect(FlowPlugin.missing(["read through every mapping file `RENUMBER_v<M>.tsv` with `M` greater than `v`, in the order of `M`",
                                    "These records are not rewritten", "count as readings of version `N+1`"], in: document) == [])
        let box = try FlowBox()
        try box.write("""
            # A ferry study: the flow
            # Section 2. Setting
            ## K3 Why the timetable changed
            > point: The timetable changed because a ferry was withdrawn.
            - K3.1 | question | Why did the timetable change?
            - K3.2 | claim | The second ferry was withdrawn in March.
            ## K4 What replaced it
            > point: Two crossings remained.
            - K4.1 | claim | Two crossings remained.

            """, to: "FLOW.md")
        try box.write("> version: 4\n# Section 2. Setting\n- K3.1 | new\n- K3.2 | new\n- K4.1 | new\n", to: "SOURCES.md")
        try box.write("K3.1\tK3.1\nK3.9\tK3.2\nK3.2\tK4.1\n", to: "RENUMBER_v4.tsv")
        for (id, version, now) in [("K3.9", 3, "K3.2"), ("K3.2", 4, "K3.2"), ("K3.2", 2, "K4.1"), ("K3.5", 3, nil)] as [(String, Int, String?)] {
            let result = box.run(["id", ".", id, "--from-version", "\(version)"])
            #expect(result.exitCode == (now == nil ? 1 : 0), "\(id) of version \(version): \(result)")
            if let now { #expect(result.stdout.first?.contains(now) == true, "\(id) of version \(version): \(result)") }
        }
    }

    /// A manuscript with the text of some positions only: a marker with its earlier id can name another position and stand
    /// in order, so that the markers alone show nothing; the positions without a marker do (review of #184).
    // spec-example: flow-skills / what a run does
    @Test func `The positions without a marker show an earlier id that names another position now`() throws {
        let box = try FlowBox()
        func flow(_ ids: [String]) -> String {
            "# A ferry study: the flow\n# Section 2. Setting\n## K3 An idea\n> point: A point.\n" + ids.map { "- \($0) | claim | A claim.\n" }.joined()
        }
        func missing(_ ids: [String], _ marker: String) throws -> (exit: Int32, lines: [String]) {
            try box.lay(flow(ids), version: 3)
            try box.write("% flow: \(marker)\nA claim.\n% flow: end\n", to: "main.tex")
            let result = box.run(["markers", ".", "--tex", "main.tex", "--ideas", "K3-K3"])
            return (result.exitCode, result.stdout.filter { !$0.hasPrefix("outside") && !$0.hasPrefix("flow markers") })
        }
        // Before: K3.4 is second and has text. The mapping makes it K3.2, and K3.2, third, becomes K3.3.
        let before = try missing(["K3.1", "K3.4", "K3.2"], "K3.2")
        #expect(before.lines == ["no marker | K3.1", "no marker | K3.4"])
        let mapping = ["K3.1": "K3.1", "K3.4": "K3.2", "K3.2": "K3.3"]
        let expected = before.lines.map { line in "no marker | \(mapping[String(line.dropFirst(12))]!)" }
        #expect(try missing(["K3.1", "K3.2", "K3.3"], "K3.3").lines == expected)
        // The marker left as it was is no marker problem and in order: only the comparison shows it.
        let left = try missing(["K3.1", "K3.2", "K3.3"], "K3.2").lines
        #expect(left.allSatisfy { $0.hasPrefix("no marker") } && left != expected)
    }
}
