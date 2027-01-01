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
}
