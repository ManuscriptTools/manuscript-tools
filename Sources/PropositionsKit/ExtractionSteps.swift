import ArgumentParser
import Foundation

/// `propositions extract`: the two steps of the skill prop-extract that compare staged propositions with the
/// ledger before anything is written to it.
enum ExtractionSteps {
    /// A line of the ledger that is no comment and not empty.
    private struct Row {
        let line: Int
        let value: JSONValue
        let location: Location?
    }

    private static func rows(_ text: String, shown: String) throws(ToolStop) -> [Row] {
        var rows: [Row] = []
        for (index, raw) in ToolFiles.lines(text).enumerated() {
            let stripped = PythonText.stripped(raw)
            if stripped.utf8.isEmpty || stripped.utf8.starts(with: "//".utf8) { continue }
            func stop(_ problem: String) -> ToolStop { ToolStop("\(shown) line \(index + 1): \(problem)") }
            guard let value = try? JSONValue.parse(raw) else { throw stop("invalid JSON") }
            guard value.isObject else { throw stop("not a JSON object") }
            let written = value["location"]
            if let written, written.isTrue, written.string == nil { throw stop("`location` is not a string") }
            rows.append(Row(line: index + 1, value: value, location: written?.string.flatMap(Location.parse)))
        }
        return rows
    }

    private static func require(_ path: String, _ workingDirectory: URL) throws(ToolStop) -> String {
        let shown = PythonText.path(path)
        guard PythonFiles.kind(PythonFiles.url(shown, workingDirectory).path) == .file else { throw ToolStop("file not found: \(shown)") }
        return shown
    }

    // MARK: - Is the range free

    static func range(jsonl: String, tex: String, lines spec: String, main: String?, workingDirectory: URL) -> CommandResult {
        do throws(ToolStop) {
            let ledger = try require(jsonl, workingDirectory), file = try require(tex, workingDirectory)
            let mainFile = ToolFiles.resolved(try main.map { path throws(ToolStop) in try require(path, workingDirectory) } ?? file, workingDirectory)
            let count = LatexLine.splitLines(try ToolFiles.text(file, workingDirectory)).count, wanted: ClosedRange<Int>
            do throws(CoverageCheck.Failure) {
                let (first, last) = try CoverageCheck.ends(spec)
                if first > last { throw CoverageCheck.Failure(message: "invalid --lines \(PythonText.repr(.string(spec))): the range runs backwards") }
                wanted = try CoverageCheck.range(spec, lines: count)
            } catch { throw ToolStop(error.message) }
            let target = ToolFiles.resolved(file, workingDirectory), directory = URL(fileURLWithPath: PythonText.parent(mainFile))
            var hits: [String] = []
            for row in try rows(ToolFiles.text(ledger, workingDirectory), shown: ledger) {
                guard let location = row.location, !row.value.has("retired") else { continue }
                let named = location.file.map { $0 == "main.tex" ? mainFile : ToolFiles.resolved($0, directory) } ?? mainFile
                guard ToolFiles.same(named, target), location.start <= wanted.upperBound, location.end >= wanted.lowerBound else { continue }
                guard let id = row.value["id"] else { throw ToolStop("\(ledger) line \(row.line): it has no id") }
                guard let text = row.value["text"].map({ $0.string }) ?? "" else { throw ToolStop("\(ledger) line \(row.line): `text` is not a string") }
                hits.append("\(id.pythonText)  \(row.value["location"]?.string ?? "")  \(ToolFiles.prefix(text, 60))")
            }
            return CommandResult(stdout: hits.isEmpty ? ["range is free"] : hits, exitCode: 0)
        } catch { return error.result() }
    }

    // MARK: - The copy of the ledger with the new propositions

    static func merge(jsonl: String, new: String, out: String, tex: String, line: Int, main: String?, workingDirectory: URL) -> CommandResult {
        do throws(ToolStop) {
            let ledger = try require(jsonl, workingDirectory), staged = try require(new, workingDirectory), file = try require(tex, workingDirectory)
            let mainFile = try main.map { path throws(ToolStop) in try require(path, workingDirectory) } ?? file
            let order: ReadingOrder
            do { order = try ReadingOrder(mainFile: PythonFiles.url(mainFile, workingDirectory)) } catch { throw ToolStop("\(error)") }
            let directory = PythonText.parent(ToolFiles.resolved(mainFile, workingDirectory)), wanted = ToolFiles.resolved(file, workingDirectory)
            func place(_ index: Int) -> String { index == 0 ? ToolFiles.resolved(mainFile, workingDirectory) : ReadingOrder.following(directory + order.files[index]) }
            guard let index = order.files.indices.first(where: { ToolFiles.same(place($0), wanted) }) else {
                throw ToolStop("\(file) is not a file of the manuscript \(mainFile)")
            }
            // How many lines each file has, by its name in the tree.
            var counts: [String: Int] = [:]
            for index in order.files.indices {
                counts[index == 0 ? "main.tex" : order.files[index]] = LatexLine.splitLines(try ToolFiles.text(place(index), workingDirectory)).count
            }
            let held = index == 0 ? counts["main.tex"]! : counts[order.files[index]]!
            guard line >= 1, line <= held else { throw ToolStop("\(file) has \(held) lines, and --line is \(line)") }
            let start = order.position(ofFileAt: index, line: line)

            for input in [ledger, staged] + order.files.indices.map(place) where ToolFiles.isOneFile(out, input, workingDirectory) {
                throw ToolStop("--out names a file that the command reads: \(PythonText.path(out))")
            }
            let text = try ToolFiles.text(ledger, workingDirectory)
            var lines = ToolFiles.lines(text)
            if lines.last?.utf8.isEmpty == true { lines.removeLast() }
            let after = try rows(text, shown: ledger).first { row in
                guard let location = row.location, let name = order.name(of: location.file), location.start <= counts[name] ?? 0,
                      let position = order.position(file: location.file, line: location.start) else { return false }
                return ReadingOrder.precedes(start, position)
            }
            let at = after.map { $0.line - 1 } ?? lines.count
            var block = try ToolFiles.text(staged, workingDirectory)
            if block.utf8.last != UInt8(ascii: "\n") { block += "\n" }
            try ToolFiles.write(lines[..<at].map { $0 + "\n" }.joined() + block + lines[at...].map { $0 + "\n" }.joined(), to: out, workingDirectory)
            return CommandResult(stdout: ["insert before ledger line \(at + 1) of \(lines.count)"], exitCode: 0)
        } catch { return error.result() }
    }
}

struct ExtractOptions: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "extract",
        abstract: "Steps of extracting a passage into propositions, before the ledger is written.",
        subcommands: [ExtractRangeOptions.self, ExtractMergeOptions.self])
}

struct ExtractRangeOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "range",
        abstract: "List the propositions that already stand in a range of lines.",
        discussion: """
            Prints the id, the location and the first 60 characters of the text of each proposition \
            whose location has a line of the range, or `range is free`. A proposition with the key \
            retired no longer describes the manuscript and is left out. A location without a file, or \
            with main.tex, names the main file.
            Exit codes: 0 listed, or free; 2 a file cannot be read, a line of the ledger is not a JSON \
            object, or an argument is wrong.
            """)

    @Option(help: "The ledger.")
    var jsonl: String

    @Option(help: "The file that holds the range.")
    var tex: String

    @Option(help: "The first and the last line of the range, as START-END.")
    var lines: String

    @Option(help: "The manuscript's main file (default: the file of --tex).")
    var main: String?

    func result(workingDirectory: URL) -> CommandResult {
        ExtractionSteps.range(jsonl: jsonl, tex: tex, lines: lines, main: main, workingDirectory: workingDirectory)
    }
}

struct ExtractMergeOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "merge",
        abstract: "Write a copy of a ledger with new propositions at their place in reading order.",
        discussion: """
            The new propositions go before the first one of the ledger that starts after --line, in the \
            order in which the manuscript is read: an included file stands where its \\input is. Without \
            such a proposition they go to the end. The ledger is not changed; --out is replaced when it \
            is there, and must not be a symbolic link.
            Exit codes: 0 written; 2 a file cannot be read or written, a line of the ledger is not a \
            JSON object, or an argument is wrong.
            """)

    @Option(help: "The ledger.")
    var jsonl: String

    @Option(help: "The file with the new propositions, one to a line.")
    var new: String

    @Option(help: "The copy to write.")
    var out: String

    @Option(help: "The file that the new propositions were taken from.")
    var tex: String

    @Option(help: "The first line of the passage in that file.")
    var line: Int

    @Option(help: "The manuscript's main file (default: the file of --tex).")
    var main: String?

    func result(workingDirectory: URL) -> CommandResult {
        ExtractionSteps.merge(jsonl: jsonl, new: new, out: out, tex: tex, line: line, main: main, workingDirectory: workingDirectory)
    }
}
