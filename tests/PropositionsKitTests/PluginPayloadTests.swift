import Foundation
import Testing

@testable import PropositionsKit

/// What a user who installs a plugin gets: every entry of the marketplace is a plugin that ships
/// something, git tracks what it ships, and it holds no program but the scripts that fetch and run its
/// command (specifications `plugin-payload-integrity` and `umbrella-marketplace-layout`).
struct PluginPayloadTests {
    struct Entry: Decodable, CustomTestStringConvertible {
        var name: String, source: String, version: String
        var testDescription: String { name }
        /// The directory of the plugin, from the root of the repository.
        var directory: String {
            let path = source.hasPrefix("./") ? String(source.dropFirst(2)) : source
            return path.hasSuffix("/") ? String(path.dropLast()) : path
        }
    }
    private struct Manifest: Decodable { var plugins: [Entry] }
    private struct PluginManifest: Decodable { var version: String }

    static let entries: [Entry] = {
        let data = FileManager.default.contents(atPath: repositoryRoot.appending(path: ".claude-plugin/marketplace.json").path)
        return data.flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }?.plugins ?? []
    }()

    static let tracked = SkillDivisionTests.trackedFiles.map(Set.init)

    /// Every file below a directory of the repository, without what `.gitignore` leaves out.
    static func files(_ directory: String) throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: repositoryRoot.appending(path: directory).path)
            .filter { !$0.contains("__pycache__") && !$0.hasSuffix(".DS_Store") }.map { directory + "/" + $0 }.sorted()
    }

    static func skills(_ entry: Entry) throws -> [String] {
        try files(entry.directory).filter { $0.hasSuffix("/SKILL.md") && $0.split(separator: "/").count == 5 }
    }

    @Test func `The marketplace has the four plugins, each in a directory of its own`() {
        #expect(Self.entries.map(\.directory).sorted() == ["cite-check", "flow", "propositions", "tschema-check"].map { "plugins/\($0)" })
    }

    @Test(arguments: entries) func `An entry of the marketplace ships a skill and has the version of its plugin`(entry: Entry) throws {
        #expect(try !Self.skills(entry).isEmpty, "a plugin without a skill does nothing for the user who installs it")
        // `claude plugin update` compares versions, so that a wrong one keeps the old copy without a word.
        let manifest = try Data(contentsOf: repositoryRoot.appending(path: entry.directory + "/.claude-plugin/plugin.json"))
        #expect(try JSONDecoder().decode(PluginManifest.self, from: manifest).version == entry.version)
    }

    @Test(.enabled(if: tracked != nil, "git cannot say which files are tracked"), arguments: entries)
    func `Git tracks what a plugin ships`(entry: Entry) throws {
        let tracked = try #require(Self.tracked)
        #expect(tracked.contains(entry.directory + "/.claude-plugin/plugin.json"))
        for skill in try Self.skills(entry) { #expect(tracked.contains(skill), "\(skill) is on this disk only") }
        // `--no-index`: without it git does not name a rule for a file that is tracked in spite of the rule.
        let ignored = OutlineActionCommands.run("git check-ignore --no-index -v '\(entry.directory)'", in: repositoryRoot)
        #expect(ignored.status == 1, "an ignore rule matches the directory: \(ignored.out)")
    }

    @Test(.enabled(if: tracked != nil, "git cannot say which files are tracked"), arguments: entries)
    func `A relative link in a skill leads to a file of the plugin`(entry: Entry) throws {
        let tracked = try #require(Self.tracked), root = repositoryRoot.standardizedFileURL.path + "/"
        for skill in try Self.skills(entry) {
            let text = try String(contentsOf: repositoryRoot.appending(path: skill), encoding: .utf8)
            for match in text.matches(of: /\]\(([^)\s#]+)[^)]*\)/) where !match.1.contains("://") && !match.1.hasPrefix("mailto:") {
                let target = repositoryRoot.appending(path: skill).deletingLastPathComponent().appending(path: String(match.1)).standardizedFileURL.path
                let path = target.hasPrefix(root) ? String(target.dropFirst(root.count)) : target
                #expect(path.hasPrefix(entry.directory + "/"), "\(skill): \(match.1) leaves the plugin")
                #expect(tracked.contains(path), "\(skill): \(match.1) is not a file that git tracks")
            }
        }
    }

    @Test func `A skill has one definition, in a plugin of the marketplace`() throws {
        let found = try ["plugins", "skills"].filter { FileManager.default.fileExists(atPath: repositoryRoot.appending(path: $0).path) }
            .flatMap { try Self.files($0) }.filter { $0.hasSuffix("/SKILL.md") }
        #expect(try found.sorted() == Self.entries.flatMap { try Self.skills($0) }.sorted())
        var places: [String: [String]] = [:]
        for skill in found {
            let name = SkillDivision.frontmatter(try String(contentsOf: repositoryRoot.appending(path: skill), encoding: .utf8))["name"]
            places[try #require(name, "\(skill) has no name"), default: []].append(skill)
        }
        #expect(places.filter { $0.value.count > 1 }.isEmpty)
    }

    /// Everything else is Swift, in the package at the root (issue 328).
    @Test func `The only programs in the plugins are the scripts that fetch and run a command`() throws {
        let programs = try Self.files("plugins").filter { path in
            if [".py", ".sh", ".swift"].contains(where: path.hasSuffix) { return true }
            return FileManager.default.contents(atPath: repositoryRoot.appending(path: path).path)?.starts(with: Data("#!".utf8)) == true
        }
        #expect(programs == Self.entries.map(\.directory).sorted().flatMap { ["\($0)/hooks/fetch-cli.sh", "\($0)/hooks/run-cli.sh"] })
        #expect(try Self.files("plugins").filter { $0.split(separator: "/").contains("bin") } == [],
                "Claude Code puts the bin directory of a plugin on the path, and claude.ai does not install such a plugin")
    }

    // MARK: - Programs in the text

    /// The one file whose command blocks the rules file allows (`.claude/rules/swift-is-the-implementation-language.md`, exception 4).
    static let commandBlocks = "plugins/propositions/docs/skill-setup/outline-actions.md"

    /// The code texts of a Markdown file that hand a program to an interpreter, or that loop or branch in the
    /// shell, each with its line. In a document that is not a skill a `jq` filter on one line is a command line.
    static func programs(_ text: String, file: String) -> [String] {
        let skill = file.hasSuffix("/SKILL.md")
        return FlowPlugin.codeTexts(text).filter { code in
            let line = code.text
            if let language = code.language, ["python", "python3", "py", "perl", "ruby", "node", "js", "javascript", "jq", "awk", "applescript", "r"].contains(language) { return true }
            if line.contains(/<<[-~]?\s*["'\\]?[A-Za-z_]/) { return true }  // a heredoc
            if line.contains(/(?:^|[\s|;&(\/])(?:python[\d.]*|perl|ruby|node|osascript|php|Rscript|bash|sh|zsh|swift)\s+(?:-\w+\s+)*-(?:[A-Za-z]*[ce]\b|\s|$)/) { return true }
            if line.contains(/\|\s*(?:python[\d.]*|perl|ruby|node|osascript|php|Rscript|bash|sh|zsh)\s*(?:$|[;&|])/) { return true }
            if line.contains(/(?:^|[\s|;&(])awk\s+\S/) { return true }
            if line.contains(/(?:^|[;&(]\s*)(?:for|while|until|if)\s.*;\s*(?:do|then)\b/) { return true }
            guard line.contains(/(?:^|[\s|;&(])jq\s+\S/) else { return false }
            return skill || !line.filter { $0 == "'" }.count.isMultiple(of: 2)
        }.map { "\(file):\($0.line): \($0.text.trimmed)" }
    }

    /// A program belongs in the package at the root, where it is tested; a skill calls a tool (issues 328, 40).
    @Test func `The text of the plugins holds no program, except the command blocks of the outline actions`() throws {
        let texts = try Self.files("plugins").filter { $0.hasSuffix(".md") }
        #expect(texts.contains(Self.commandBlocks))
        for file in texts {
            let found = Self.programs(try String(contentsOf: repositoryRoot.appending(path: file), encoding: .utf8), file: file)
            if file == Self.commandBlocks {
                #expect(!found.isEmpty, "the exception is no longer needed")
            } else {
                #expect(found == [])
            }
        }
    }

    // spec-example: plugin-payload-integrity / text that is and is not a program
    @Test(arguments: [
        ("python3 - <<'PY'", "a/SKILL.md", true), ("python3 -c 'print(1)' x", "a/b.md", true), ("cat <<EOF", "a/b.md", true),
        ("echo x | bash", "a/b.md", true), ("bash -c 'ls'", "a/b.md", true), ("perl -ne 'print' x", "a/b.md", true), ("awk '{print $1}' x", "a/b.md", true),
        ("for f in a b; do echo $f; done", "a/SKILL.md", true), ("if [ -f x ]; then echo; fi", "a/b.md", true),
        ("jq -r '.a' x.json", "a/SKILL.md", true), ("jq -r '.a' x.json", "a/b.md", false), ("jq -r '", "a/b.md", true),
        ("bash \"$R/hooks/run-cli.sh\" \"$D\" validate ledger", "a/SKILL.md", false), ("swift build -c release --product propositions", "a/b.md", false),
        ("sed -n \"3,5p\" \"$FILE\" > x", "a/SKILL.md", false), ("python3 scripts/run.py --c", "a/b.md", false),
    ]) func `A line of code is a program or a command line`(line: String, file: String, program: Bool) {
        #expect(Self.programs("```bash\n\(line)\n```\n", file: file).isEmpty != program)
        #expect(!Self.programs("```python\nx = 1\n```\n", file: file).isEmpty)
    }

    // MARK: - What the text asks for

    /// Where the tool is not there, its launcher prints one line on standard output: it must not reach a file of the author.
    @Test func `No document appends the output of a command to a file`() throws {
        for file in try Self.files("plugins").filter({ $0.hasSuffix(".md") && $0 != Self.commandBlocks }) {
            let text = try String(contentsOf: repositoryRoot.appending(path: file), encoding: .utf8).replacing("\\\n", with: " ")
            for code in FlowPlugin.codeTexts(text) where code.text.contains(">>") {
                #expect(code.text.contains(/^\s*cat "[^"]+" >>\s/), "\(file):\(code.line): \(code.text)")
            }
        }
    }

    /// The four places that say how to build the tool on Linux give the same lines but for the names.
    @Test func `The lines that build a tool are the same in the four plugins`() throws {
        for (file, product) in [("propositions/docs/skill-setup/scripts-and-paths.md", "propositions"), ("flow/docs/COMMAND-LINE-TOOL.md", "propositions"),
                                ("cite-check/README.md", "cite-check"), ("tschema-check/skills/tschema-check/SKILL.md", "tschema-check")] {
            let codes = FlowPlugin.codeTexts(try String(contentsOf: repositoryRoot.appending(path: "plugins/" + file), encoding: .utf8))
            let block = try #require(codes.first { $0.text.contains("git clone") }?.block)
            let lines = codes.filter { $0.block == block }.map(\.text.trimmed)
            // A new directory each time: a clone of an earlier release is not built again, and none lands in the author's repository.
            #expect(lines.dropFirst(2).map { $0.replacing(product, with: "propositions") } == FlowPlugin.buildLines.dropFirst(2).map { $0 }, "\(file)")
            #expect(lines.count == FlowPlugin.buildLines.count && lines.first?.hasPrefix("VERSION='<") == true && lines.dropFirst().first?.hasPrefix("OWN='<") == true)
        }
    }
}
