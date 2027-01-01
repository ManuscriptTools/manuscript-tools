import Foundation
import Testing
@testable import PropositionsKit

/// What the Python tools of the plugins answered before they were deleted (issue 328). The answers were recorded
/// from the tools themselves on 2027-01-01, one file for each tool in `tests/fixtures/retired-python/`, and a case
/// finds its answer by the digest of what it asked: the arguments and every file of its directory. So a case that
/// is changed, or is new, has no answer here. What it should print has then to be written by hand in the test, or
/// the case is compared with nothing; an answer is never added to the files.
enum RecordedPython {
    typealias Run = PythonToolRuns.Run

    /// At the end of standard error of a tool that stopped with an error of its own, and exited with 1.
    static let traceback = "Traceback\n"

    struct NoAnswer: Error, CustomStringConvertible {
        let description: String
    }

    /// The run of a tool in a directory. The files that the tool wrote or removed are written and removed.
    /// `variables` are texts that are others on each run, such as the date, by the name they have in the record.
    static func run(_ tool: String, _ arguments: [String], in directory: URL, variables: [String: String] = [:], environment: [String: String] = [:]) throws -> Run {
        let named = names(directory).merging(variables) { $1 }
        let key = try digest(tool, arguments.map { hide($0, named) }, directory)
        // Where a directory has one path, which it has on Linux, the name for it can be either of the two.
        let other = try digest(tool, arguments.map { hide($0, named, plain: true) }, directory, plain: true)
        guard let answer = try (answers(tool)[key] ?? answers(tool)[other]) as? [String: Any] else { throw NoAnswer(description: "\(tool) \(arguments) in these files: no recorded answer \(key)") }
        for (name, text) in answer["files"] as? [String: String] ?? [:] {
            let url = directory.appendingPathComponent(show(name, named))
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(show(text, named).utf8).write(to: url)
        }
        for name in answer["removed"] as? [String] ?? [] { try FileManager.default.removeItem(at: directory.appendingPathComponent(show(name, named))) }
        return Run(stdout: show(answer["stdout"] as? String ?? "", named), stderr: show(answer["stderr"] as? String ?? "", named), exit: Int32(answer["exit"] as? Int ?? 0))
    }

    /// The runs in the order in which they were made.
    static func runs(_ tool: String, _ runs: [(directory: URL, arguments: [String])]) throws -> [Run] { try runs.map { try run(tool, $0.arguments, in: $0.directory) } }

    /// What a function of the tools gave for an input. `key` is the input without what is another on each run.
    static func value(_ function: String, _ input: Any = [String](), key: Any? = nil) throws -> Any {
        let asked = try JSONSerialization.data(withJSONObject: key ?? input, options: [.sortedKeys, .fragmentsAllowed])
        let digest = String(Platform.sha256Text(asked).prefix(20))
        return try #require(try answers("functions")["\(function) \(digest)"], "\(function): no recorded answer \(digest)")
    }

    /// The path of a file of the plugin's `catalog/` as it was when the answers were recorded: an answer about it
    /// does not hold for a later one.
    static func catalog(_ name: String) -> String { repositoryRoot.appendingPathComponent("tests/fixtures/retired-python/catalog/\(name)").path }

    // MARK: - The records

    private final class Store: @unchecked Sendable {
        private let lock = NSLock()
        private var files: [String: [String: Any]] = [:]
        func answers(_ tool: String) throws -> [String: Any] {
            lock.lock()
            defer { lock.unlock() }
            if let known = files[tool] { return known }
            let url = repositoryRoot.appendingPathComponent("tests/fixtures/retired-python/\(tool.components(separatedBy: ".")[0]).json")
            let read = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] ?? [:]
            files[tool] = read
            return read
        }
    }
    private static let store = Store()
    private static func answers(_ tool: String) throws -> [String: Any] { try store.answers(tool) }

    private static func digest(_ tool: String, _ arguments: [String], _ directory: URL, plain: Bool = false) throws -> String {
        var asked = Data()
        func add(_ data: Data) { asked += Data("\(data.count) ".utf8) + data }
        for text in [tool] + arguments { add(Data(text.utf8)) }
        let manager = FileManager.default
        // macOS gives the name of a file with the accent of "é" as a character of its own; Linux, as it was written.
        func named(_ path: String) -> String { path.decomposedStringWithCanonicalMapping }
        // Of a directory of this repository only the files that the arguments name.
        let own = directory.path.hasPrefix(repositoryRoot.path)
        let paths = own ? arguments.filter { PythonFiles.kind(directory.path + "/" + $0) == .file } : try manager.subpathsOfDirectory(atPath: directory.path).sorted { named($0).utf8.lexicographicallyPrecedes(named($1).utf8) }
        for path in paths {
            let place = directory.path + "/" + path
            add(Data(named(path).utf8))
            if let target = try? manager.destinationOfSymbolicLink(atPath: place) { add(Data("-> \(hide(target, names(directory), plain: plain))".utf8)) }
            else { add(PythonFiles.kind(place) == .file ? manager.contents(atPath: place) ?? Data() : Data("no file".utf8)) }
        }
        return String(Platform.sha256Text(asked).prefix(20))
    }

    // MARK: - Texts that are others on each run

    private static func names(_ directory: URL) -> [String: String] {
        var named = ["<repository>": repositoryRoot.path]
        guard !directory.path.hasPrefix(repositoryRoot.path) else { return named }
        for (path, kind) in [(directory.path, ""), (ReadingOrder.following(directory.path), "resolved ")] {
            let parent = (path as NSString).deletingLastPathComponent
            named["<\(kind)directory>"] = path
            named["<\(kind)parent>"] = parent
            named["<\(kind)parent of the parent>"] = (parent as NSString).deletingLastPathComponent
        }
        // The top directory is in every path, and no name for a place.
        return named.filter { $0.value != "/" }
    }

    /// The longer texts first, as one can hold another. Of two names for one text the "resolved" one, or with `plain` the other.
    static func hide(_ text: String, _ named: [String: String], plain: Bool = false) -> String {
        named.sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : plain ? $0.key < $1.key : $0.key > $1.key }.reduce(text) { $0.replacingOccurrences(of: $1.value, with: $1.key) }
    }

    static func show(_ text: String, _ named: [String: String]) -> String {
        named.reduce(text) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
    }
}
