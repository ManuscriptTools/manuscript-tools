import ArgumentParser
import Foundation

/// `propositions migrate`, the ports of `migrate-json-to-jsonl.py` and `migrate-prop-id-to-uuid.py`: a ledger of
/// an old layout written in the one of today.
enum Migrations {
    private static func name(_ path: String) -> String { PythonText.parts(path).last ?? "" }

    /// The path of another file in the directory of a tidied path.
    private static func beside(_ path: String, _ name: String) -> String { PythonText.parent(path) + name }

    /// A value as `json.dumps(value, ensure_ascii=False)` writes it after Python has read it.
    private static func line(_ value: JSONValue) -> String { Revise.dumps(LocationRefresh.pythonNumbers(value)) }

    /// What a run without `--write` says of one file.
    private static func plan(_ target: ToolFiles.Target, _ held: String, isInput: Bool = false) -> String {
        let place = isInput ? ", in the place of the input" : target.mode == nil ? "" : ", in the place of the file that is there (only with --replace)"
        return "would write \(target.shown) (\(held))\(place)"
    }

    private static let planned = "nothing was written; --write writes"

    /// Refuses to write over files that are there, unless `--replace` was given.
    private static func requireFree(_ targets: [ToolFiles.Target], replace: Bool) throws(ToolStop) {
        let there = targets.filter { $0.mode != nil }.map(\.shown)
        if !replace, !there.isEmpty { throw ToolStop("already there: \(there.joined(separator: ", ")); only --replace writes over a file") }
    }

    // MARK: - From one object to a line for each proposition

    /// The nearest directory above the working directory that holds `.git`, or the working directory.
    private static func repository(_ workingDirectory: URL) -> String {
        let start = ReadingOrder.following(workingDirectory.path)
        var parts = PythonText.parts(start)
        while true {
            let directory = "/" + parts.joined(separator: "/")
            if PythonFiles.kind(directory + "/.git") != nil { return directory }
            if parts.isEmpty { return start }
            parts.removeLast()
        }
    }

    static func toJSONL(input: String, metaOut: String?, jsonlOut: String?, deleteInput: Bool, write: Bool, replace: Bool, workingDirectory: URL) -> CommandResult {
        let shown = PythonText.path(input), place = ToolFiles.resolved(shown, workingDirectory)
        do throws(ToolStop) {
            // Only a ledger of the repository is read, and deleted with --delete-input.
            let root = repository(workingDirectory)
            guard ToolFiles.same(place, root) || ToolFiles.isInside(place, root) else {
                throw ToolStop("input must be inside repo: \(root) (got \(place))")
            }
            let suffix = split(name(place)).suffix
            guard suffix == ".json" else { throw ToolStop("input must have .json suffix (got \(suffix.isEmpty ? "<no suffix>" : suffix))") }
            guard PythonFiles.kind(PythonFiles.url(shown, workingDirectory).path) != nil else { throw ToolStop("input not found: \(shown)") }
            // The names of the new files follow the name as it was given, which can be that of a link.
            let given = split(name(shown)).stem
            let jsonl = jsonlOut.map(PythonText.path) ?? beside(shown, given + ".jsonl")
            let meta = metaOut.map(PythonText.path) ?? beside(shown, ToolFiles.same(given, "main") ? "_meta.json" : given + "_meta.json")

            let text = try ToolFiles.text(shown, workingDirectory)
            func failed(_ problem: String) -> ToolStop { ToolStop("migration failed: \(problem)", code: 1) }
            guard let value = try? JSONValue.parse(text) else { throw failed("\(shown) is not JSON") }
            let missing = failed("\(shown): no 'propositions' key at root")
            guard let members = value.members else {
                // Python looks for the word in a list or a string as it does in an object.
                if value.array?.contains(.string("propositions")) == false || value.string.map({ PythonText.contains($0, "propositions") }) == false { throw missing }
                throw ToolStop("\(shown) is not a JSON object")
            }
            guard let list = value["propositions"] else { throw missing }
            guard let propositions = list.array else { throw failed("\(shown): 'propositions' must be a list") }
            let places = [shown, meta, jsonl]
            for (index, one) in places.enumerated() where places[..<index].contains(where: { ToolFiles.isOneFile($0, one, workingDirectory) }) {
                throw ToolStop("the input, --meta-out and --jsonl-out have to be three files")
            }
            // A file that nobody named must not be written outside the repository, through a link to the input or a directory.
            for (path, named) in [(meta, metaOut), (jsonl, jsonlOut)] where named == nil && !ToolFiles.isInside(ToolFiles.resolved(path, workingDirectory), root) {
                throw ToolStop("\(path) leads out of the repository \(root)")
            }
            let rest = Revise.deduplicated(members).filter { !ToolFiles.same($0.key, "propositions") }
            let metadata = PythonFiles.dumps(LocationRefresh.pythonNumbers(.object(rest)), indent: 2).joined(separator: "\n") + "\n"
            let files = [(target: try ToolFiles.target(meta, workingDirectory), text: metadata),
                         (target: try ToolFiles.target(jsonl, workingDirectory), text: propositions.map { line($0) + "\n" }.joined())]
            guard write else {
                return CommandResult(stdout: [plan(files[1].target, "propositions: \(propositions.count)"), plan(files[0].target, "metadata keys: \(rest.count)")]
                                        + (deleteInput ? ["would delete \(shown)"] : []) + [planned], exitCode: 0)
            }
            try requireFree(files.map(\.target), replace: replace)
            try ToolFiles.write(files)
            var out = ["✓ \(shown) → \(jsonl) (\(propositions.count) props)", "✓ \(shown) → \(meta) (\(rest.count) metadata keys)"]
            if deleteInput {
                func kept(_ reason: String) -> CommandResult { CommandResult(stdout: out, stderr: ["error: \(shown) was not deleted: \(reason)"], exitCode: 2) }
                // The input goes only when its content is known to stand in the new files.
                for file in files where FileManager.default.contents(atPath: file.target.place) != Data(file.text.utf8) {
                    return kept("\(file.target.shown) does not hold what was written to it")
                }
                guard (try? ToolFiles.text(shown, workingDirectory)).map({ ToolFiles.same($0, text) }) == true else { return kept("it changed while the command ran") }
                guard unlink(PythonFiles.url(shown, workingDirectory).path) == 0 else { return kept(String(cString: strerror(errno))) }
                out.append("✓ deleted \(shown)")
            }
            return CommandResult(stdout: out, exitCode: 0)
        } catch { return error.result() }
    }

    /// `Path.stem` and `Path.suffix` of a file name.
    private static func split(_ name: String) -> (stem: String, suffix: String) {
        let scalars = Array(name.unicodeScalars)
        guard let dot = scalars.lastIndex(of: "."), dot != 0, dot < scalars.count - 1 else { return (name, "") }
        return (PythonText.string(scalars[..<dot]), PythonText.string(scalars[dot...]))
    }

    // MARK: - From P001 to a UUID

    /// The propositions of one ledger, and the new identifier of each.
    private struct Ledger {
        let path: String
        let rows: [JSONValue]
        var ids: [(old: String, new: String)] = []
        var byOld: [JSONKey: String] = [:]

        func stop(_ index: Int, _ problem: String, code: Int32 = 1) -> ToolStop { ToolStop("\(path):\(index + 1): \(problem)", code: code) }
    }

    /// `^[PC]\d{3,}$`, which in Python also takes a line feed at the end.
    private static func isOldID(_ text: String) -> Bool {
        var scalars = Array(text.unicodeScalars)[...]
        if scalars.last == "\n" { scalars.removeLast() }
        guard scalars.first == "P" || scalars.first == "C" else { return false }
        return scalars.count >= 4 && scalars.dropFirst().allSatisfy { $0.properties.numericType == .decimal }
    }

    private static func read(_ path: String, _ workingDirectory: URL) throws(ToolStop) -> Ledger {
        var rows: [JSONValue] = []
        for (index, raw) in ToolFiles.lines(try ToolFiles.text(path, workingDirectory)).enumerated() where !PythonText.stripped(raw).utf8.isEmpty {
            guard let value = try? JSONValue.parse(raw) else { throw ToolStop("line \(index + 1) of \(path) is not JSON", code: 1) }
            rows.append(value)
        }
        var ledger = Ledger(path: path, rows: rows)
        for (index, row) in rows.enumerated() {
            guard row.isObject else { throw ledger.stop(index, "not a JSON object", code: 2) }
            let id = row["id"]
            guard let old = id?.string, isOldID(old) else {
                throw ledger.stop(index, "id field \(PythonText.repr(id)) does not match P/C-prefix regex")
            }
            guard ledger.byOld[JSONKey(old)] == nil else { throw ledger.stop(index, "duplicate id \(PythonText.repr(id)) within file") }
            let new = UUIDv7.migrated(file: name(path), id: old)
            ledger.ids.append((old, new))
            ledger.byOld[JSONKey(old)] = new
        }
        return ledger
    }

    /// The ledger with the new identifiers. A citation is looked up in every ledger, in the order given.
    private static func rewritten(_ ledger: Ledger, all: [Ledger]) throws(ToolStop) -> String {
        var lines: [String] = []
        for (index, row) in ledger.rows.enumerated() {
            var new = Revise.setting(row.members ?? [], "id", to: .string(ledger.ids[index].new))
            if row["cites"]?.isTrue == true {
                guard let items = try? LedgerRow(row, entry: index + 1, line: index + 1).items("cites"), items.allSatisfy({ $0.array == nil && !$0.isObject }) else {
                    throw ledger.stop(index, "`cites` is not a list of ids", code: 2)
                }
                var found: [JSONValue] = []
                for cite in items {
                    guard let id = cite.string, let target = all.lazy.compactMap({ $0.byOld[JSONKey(id)] }).first else {
                        throw ledger.stop(index, "cite \(PythonText.repr(cite)) does not resolve to any prop id")
                    }
                    found.append(.string(target))
                }
                new = Revise.setting(new, "cites", to: .array(found))
            }
            lines.append(line(.object(new)))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func toUUID(inputs: [String], outDir: String, emitMap: String, write: Bool, replace: Bool, workingDirectory: URL) -> CommandResult {
        func makeDirectory(_ path: String) throws(ToolStop) {
            do { try FileManager.default.createDirectory(at: PythonFiles.url(path, workingDirectory), withIntermediateDirectories: true) } catch {
                throw ToolStop("cannot make the directory \(path)")
            }
        }
        func isOneFile(_ a: String, _ b: String) -> Bool { ToolFiles.isOneFile(a, b, workingDirectory) }
        do throws(ToolStop) {
            let directory = PythonText.path(outDir), map = PythonText.path(emitMap)
            var ledgers: [Ledger] = []
            for input in inputs { ledgers.append(try read(PythonText.path(input), workingDirectory)) }
            let places = ledgers.map { FilesRead.under(directory, name($0.path)) }
            for (index, one) in places.enumerated() {
                if let other = places[..<index].firstIndex(where: { isOneFile($0, one) }) {
                    throw ToolStop("\(ledgers[other].path) and \(ledgers[index].path) would be written to one file, \(one)")
                }
                for other in ledgers.indices where other != index && isOneFile(ledgers[other].path, one) {
                    throw ToolStop("\(ledgers[index].path) would be written over the input \(ledgers[other].path)")
                }
            }
            for path in ledgers.map(\.path) + places where isOneFile(path, map) {
                throw ToolStop("--emit-map names a file that the command reads or writes: \(path)")
            }
            // Every ledger is made before the first is written.
            var files: [(target: ToolFiles.Target, text: String)] = []
            for (ledger, place) in zip(ledgers, places) {
                files.append((try ToolFiles.target(place, makesDirectory: true, workingDirectory), try rewritten(ledger, all: ledgers)))
            }
            func sorted<T>(_ items: [T], by key: (T) -> String) -> [T] { items.sorted { key($0).utf8.lexicographicallyPrecedes(key($1).utf8) } }
            let value = JSONValue.object(sorted(ledgers) { name($0.path) }.map { ledger in
                JSONMember(key: name(ledger.path), value: .object(sorted(ledger.ids) { $0.old }.map { JSONMember(key: $0.old, value: .string($0.new)) }))
            })
            files.append((try ToolFiles.target(map, makesDirectory: true, workingDirectory), PythonFiles.dumps(value, indent: 2).joined(separator: "\n") + "\n"))
            let isInput = zip(ledgers, places).map { isOneFile($0.path, $1) } + [false]
            guard write else {
                let held = ledgers.map { "propositions: \($0.rows.count)" } + ["the list of old and new ids"]
                return CommandResult(stdout: files.indices.map { plan(files[$0].target, held[$0], isInput: isInput[$0]) } + [planned], exitCode: 0)
            }
            try requireFree(files.indices.filter { !isInput[$0] }.map { files[$0].target }, replace: replace)
            try makeDirectory(directory)
            let above = PythonText.parent(map)
            if !above.isEmpty { try makeDirectory(above) }
            try ToolFiles.write(files)
            return CommandResult(exitCode: 0)
        } catch { return CommandResult(stderr: ["ERROR: \(error.message)"], exitCode: error.code) }
    }
}

struct MigrateOptions: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "migrate",
        abstract: "Write a ledger of an old layout in the layout of today.",
        subcommands: [MigrateJSONOptions.self, MigrateIDsOptions.self])
}

struct MigrateWritingOptions: ParsableArguments {
    @Flag(help: "Write the files. Without it the command only says what it would write.")
    var write = false

    @Flag(help: "Write over files that are there.")
    var replace = false
}

struct MigrateJSONOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "json-to-jsonl",
        abstract: "Split a ledger that is one JSON object into _meta.json and one line for each proposition.",
        discussion: """
            main.json becomes main.jsonl and _meta.json beside it; another name, x.json, becomes x.jsonl \
            and x_meta.json. Without --write the command says which files it would write, how many \
            propositions they would hold and which files they would replace, and changes nothing. The \
            input has to be in the repository of the working directory, or below the working directory \
            when that is in none.
            Exit codes: 0 written, or said; 1 the input is not such a ledger; 2 a file cannot be read, written or \
            deleted, one is there and --replace was not given, or an argument is wrong.
            """)

    @Argument(help: "The ledger, a .json file.")
    var input: String

    @Option(help: "The file for the metadata.")
    var metaOut: String?

    @Option(help: "The file for the propositions.")
    var jsonlOut: String?

    @Flag(help: "Delete the input once the new files were written and read back; only together with --write.")
    var deleteInput = false

    @OptionGroup var writing: MigrateWritingOptions

    func result(workingDirectory: URL) -> CommandResult {
        Migrations.toJSONL(input: input, metaOut: metaOut, jsonlOut: jsonlOut, deleteInput: deleteInput, write: writing.write, replace: writing.replace,
                          workingDirectory: workingDirectory)
    }
}

struct MigrateIDsOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "ids",
        abstract: "Write ledgers whose ids are P001 or C001 with UUID v7 ids.",
        discussion: """
            The new id is made from the name of the file and the old id, so that every run gives the same \
            one. A citation is looked up in all the ledgers given. The new ledgers are written to \
            --out-dir under the names of the old ones, which can be their own place; --emit-map lists the \
            old and the new ids. Without --write the command says which files it would write, how many \
            propositions they would hold and which files they would replace, and changes nothing. \
            Nothing is written either when one of the ledgers has an error.
            Exit codes: 0 written, or said; 1 an id is not of that form or is used twice, a citation names no \
            proposition, or a line is not JSON; 2 a file cannot be read or written, \
            one is there and --replace was not given, two of the files are one, or an argument is wrong.
            """)

    @Argument(help: "The ledgers, one proposition to a line.")
    var inputs: [String]

    @Option(help: "The directory for the new ledgers.")
    var outDir: String

    @Option(help: "The file for the list of old and new ids.")
    var emitMap: String

    @OptionGroup var writing: MigrateWritingOptions

    func result(workingDirectory: URL) -> CommandResult {
        Migrations.toUUID(inputs: inputs, outDir: outDir, emitMap: emitMap, write: writing.write, replace: writing.replace, workingDirectory: workingDirectory)
    }
}
