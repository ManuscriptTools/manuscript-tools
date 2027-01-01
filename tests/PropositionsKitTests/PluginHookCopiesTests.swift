import Foundation
import Testing
@testable import PropositionsKit

/// The hooks of the plugins `tschema-check` and `cite-check` (issues 239 and 220). They are those of
/// `propositions` with another name, so FetchHookTests holds what they do; here are the comparison
/// and one run of each script. The copy in `flow` is compared in FlowRenumberSkillTests.
struct PluginHookCopiesTests {
    /// Each plugin has the name of its command, and says what its scripts decide nothing about.
    static let subjects = ["tschema-check": "a document", "cite-check": "a manuscript"]
    static let plugins = subjects.keys.sorted()
    /// What `cli.lock` holds until a release has the command: a form both scripts refuse.
    static let waiting = "version=unreleased\nsha256=\nteam=6W377FS7BS\n"

    static func text(_ path: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(path), encoding: .utf8)
    }

    // spec-example: citation-order / the copies of the hook
    @Test(arguments: plugins) func `The scripts are those of propositions with the name changed`(plugin: String) throws {
        let release = "propositions-cli-v"
        for script in ["fetch-cli.sh", "run-cli.sh"] {
            let expected = try Self.text("plugins/propositions/hooks/\(script)")
                .replacingOccurrences(of: "a ledger or an outline", with: try #require(Self.subjects[plugin]))
                .components(separatedBy: release).map { $0.replacingOccurrences(of: "propositions", with: plugin) }.joined(separator: release)
            #expect(try Self.text("plugins/\(plugin)/hooks/\(script)") == expected, "\(script)")
        }
        #expect(try Self.text("plugins/\(plugin)/hooks/hooks.json") == Self.text("plugins/propositions/hooks/hooks.json"))
    }

    // spec-example: citation-order / the copies fetch and run their own command
    @Test(arguments: plugins) func `Each fetches and runs its own command, from the release of all three`(plugin: String) throws {
        let hook = FetchHookTests()
        let fetched = try hook.run(plugin: plugin, dataName: "\(plugin)-test")
        #expect(fetched.exitCode == 0 && fetched.others.isEmpty)
        #expect(fetched.binary == .file(content: FetchHookTests.payload, executable: true))
        #expect(try FetchHookTests.told(fetched.output) == "\(plugin): installed the command-line tool v9.9.9")
        let download = try #require(fetched.calls.first { $0.hasPrefix("curl") })
        #expect(download.hasSuffix("/releases/download/propositions-cli-v9.9.9/\(plugin)]"), "\(download)")

        let present = FetchHookTests.Existing.file(FetchHookTests.payload, mode: 0o755)
        let ran = try hook.run(plugin: plugin, script: "run-cli.sh", arguments: ["--version"], dataName: "\(plugin)-test", existing: present)
        #expect(ran.exitCode == 0 && ran.output == "1\n[--version]\n")
        let elsewhere = try hook.run(plugin: plugin, script: "run-cli.sh", arguments: ["--version"], dataName: "propositions-test", existing: present)
        #expect(elsewhere.exitCode == 3 && !elsewhere.ran && elsewhere.output.hasPrefix("\(plugin): NOT RUN ("))
    }

    // spec-example: citation-order / a lock that waits for a release
    @Test(arguments: plugins) func `A lock that waits for a release downloads nothing and runs nothing`(plugin: String) throws {
        let hook = FetchHookTests()
        let fetched = try hook.run(plugin: plugin, dataName: "\(plugin)-test", lock: Self.waiting)
        #expect(fetched.exitCode == 0 && fetched.calls.isEmpty && fetched.binary == .nothing && fetched.others.isEmpty)
        #expect(try FetchHookTests.told(fetched.output) == "\(plugin): cli.lock has no usable version; the command-line tool was not fetched")
        let ran = try hook.run(plugin: plugin, script: "run-cli.sh", arguments: ["--version"], dataName: "\(plugin)-test", lock: Self.waiting)
        #expect(ran.exitCode == 3 && ran.output == "\(plugin): NOT RUN (cli.lock is unusable)\n")
    }

    /// The version each plugin has while its lock waits: a release of the plugin fills the lock first.
    // spec-example: citation-order / the locks of the repository
    @Test(arguments: [("cite-check", "0.0.0"), ("tschema-check", "0.1.1")])
    func `The lock names a release, or waits for the first one`(plugin: String, version: String) throws {
        let lock = try Self.text("plugins/\(plugin)/hooks/cli.lock")
        if lock == Self.waiting {
            let manifest = try JSONValue.parse(Self.text("plugins/\(plugin)/.claude-plugin/plugin.json"))
            #expect(manifest["version"]?.string == version, "\(plugin) is released with a lock that names no release")
        } else {
            #expect(lock.wholeMatch(of: /version=[0-9]+\.[0-9]+\.[0-9]+\nsha256=[0-9a-f]{64}\nteam=6W377FS7BS\n/) != nil, "\(lock)")
        }
    }

    // spec-example: tschema-check / the skill without the command
    @Test func `The skill tschema-check calls the command first and the Python version after it`() throws {
        let skill = try Self.text("plugins/tschema-check/skills/tschema-check/SKILL.md")
        let arguments = "--records tschema.jsonl --document minutes.md"
        let calls = SkillShellTests.blocks(skill).map { $0.code.trimmingCharacters(in: .newlines) }
        #expect(calls == [#"bash "${CLAUDE_PLUGIN_ROOT}/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}" "# + arguments,
                          #"python3 "${CLAUDE_PLUGIN_ROOT}/scripts/validate-tschema.py" "# + arguments])
        #expect(skill.contains("`tschema-check: NOT RUN`") && skill.contains("報告裡寫明是哪一個跑的"))
        #expect(skill.contains("**結束碼 0 或 1**：查核的結果") && skill.contains("**結束碼 2**：參數寫錯，或有檔案讀不到，什麼都沒有查核"))
    }

    @Test func `The skill cite-check says what it does without the command`() throws {
        let skill = try CiteCheckPluginTests.skill()
        #expect(!skill.contains("command -v"))
        #expect(skill.contains("one line that begins `cite-check: NOT RUN`") && skill.contains("the command is not installed here"))
        // The launcher's line goes to standard output, so it can land in a file that the skill writes.
        for call in SkillShellTests.blocks(skill).map(\.code).filter({ $0.contains("run-cli.sh") && $0.contains(" > ") }) {
            let after = try #require(skill.components(separatedBy: call + "```").last?.components(separatedBy: "\n").first { !$0.isEmpty })
            #expect(after.contains("When the exit code") && after.contains("Delete the file just written"), "\(call)")
        }
        #expect(skill.components(separatedBy: "Delete the file just written").count == 3)
        #expect(skill.components(separatedBy: "Exit code 2 means").count == 3)
    }
}
