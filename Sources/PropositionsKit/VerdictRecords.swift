import ArgumentParser
import Foundation

extension VerificationRecord.Input {
    /// `<kind>=<path>` as an option or a verdict writes a file that was read.
    static func kindAndPath(_ item: String) -> (kind: String, path: String)? {
        let parts = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, VerificationRecord.fileKinds.contains(parts[0]), !parts[1].isEmpty else { return nil }
        return (parts[0], parts[1])
    }

    static func problem(_ item: String) -> String {
        "\(PythonText.repr(.string(item))) is not <kind>=<path> with a kind of \(VerificationRecord.fileKinds.joined(separator: "/"))"
    }

    /// A file as it is now. `directory` is that of the ledger, from which a record names it.
    init(kind: String, file path: String, directory: String) throws {
        let ref = ReadingOrder.relativePath(of: URL(fileURLWithPath: path).standardizedFileURL, from: URL(fileURLWithPath: directory).standardizedFileURL)
        guard let bytes = VerificationCheck.contents(ofFile: directory + "/" + ref) else { throw VerificationLedger.Failure(message: "cannot read the \(kind) \(path)") }
        self.init(kind: kind, ref: ref, sha256: CheckReport.digest(bytes))
    }
}

/// The verdicts of one run of a check that has no checklist, such as Lean or a reviewer, as verification
/// records (issue 301). Whoever ran the check says which proposition each verdict is about; nothing here
/// looks for one. The records are judged by the validator together with those of the sidecar before any
/// is printed.
enum VerdictRecords {
    /// What holds for every verdict of the run.
    struct Run {
        var method: String
        var checkedAt: String
        var readAt: String?
        var checker: String?
        var tool: String?
        var toolVersion: String?
        var model: String?
        var session: String?
        var covers: [String] = []
        var inputs: [VerificationRecord.Input] = []
        /// The ids that stand on several lines of the ledger that was checked, with how many.
        var repeated: [JSONKey: Int] = [:]
    }

    /// The ids of a ledger that name no proposition for certain, with the number of lines each stands on.
    static func repeated(in ledger: VerificationLedger) -> [JSONKey: Int] {
        Dictionary(ledger.rows.compactMap { row in row.id.string.map { (JSONKey($0), 1) } }, uniquingKeysWith: +).filter { $0.value > 1 }
    }

    static let keys = ["prop_id", "status", "evidence_ref", "evidence_snapshot", "notes", "inputs", "supersedes", "concerns"]

    struct Verdict {
        let line: Int
        let value: JSONValue
        let id: String
        let status: String
        func filled(_ key: String) -> String? { value[key]?.string.flatMap { PythonText.stripped($0).isEmpty ? nil : $0 } }
    }

    /// The verdicts of the file, or every reason why it cannot be used.
    static func read(_ text: String, ledger: VerificationLedger) -> (verdicts: [Verdict], problems: [String]) {
        var verdicts: [Verdict] = [], problems: [String] = [], seen: [JSONKey: Int] = [:]
        let repeated = repeated(in: ledger)
        for (index, raw) in PythonText.lines(text).enumerated() where !PythonText.stripped(raw).isEmpty {
            func refuse(_ why: String) { problems.append("L\(index + 1): \(why)") }
            guard let value = try? JSONValue.parse(raw), let members = value.members else { refuse("is not a JSON object"); continue }
            if let other = members.first(where: { member in !keys.contains { JSONKey($0) == JSONKey(member.key) } }) {
                refuse("has the key \(PythonText.repr(.string(other.key))), which is not one of \(keys.joined(separator: ", "))")
                continue
            }
            if Set(members.map { JSONKey($0.key) }).count != members.count { refuse("has a key twice"); continue }
            guard let id = value["prop_id"]?.string, let status = value["status"]?.string else { refuse("needs a prop_id and a status that are strings"); continue }
            guard ledger[id] != nil else {
                refuse("prop_id \(PythonText.repr(.string(id))) is not the full id of a proposition of the ledger")
                continue
            }
            if let count = repeated[JSONKey(id)] { refuse("prop_id \(PythonText.repr(.string(id))) is the id of \(count) lines of the ledger"); continue }
            if let earlier = seen[JSONKey(id)] {
                refuse("a second verdict on the proposition of line \(earlier); one run gives one, which is partial or refuted when its parts came out differently")
                continue
            }
            seen[JSONKey(id)] = index + 1
            let verdict = Verdict(line: index + 1, value: value, id: id, status: status)
            guard VerificationRecord.statuses.contains(status) else {
                refuse("status \(PythonText.repr(.string(status))) not in \(VerificationRecord.statuses.joined(separator: "/"))")
                continue
            }
            for key in ["evidence_ref", "evidence_snapshot", "notes"] where value.has(key) && verdict.filled(key) == nil { refuse("\(key) is not a string with text") }
            if status == "not_attempted" || status == "partial", !value.has("notes") {
                refuse(status == "partial" ? "partial needs notes that say what is missing" : "not_attempted needs notes that say why the proposition was left out")
            }
            if status != "not_attempted", !value.has("evidence_ref") { refuse("status \(status) needs an evidence_ref") }
            if status == "not_attempted", let key = ["inputs", "supersedes"].first(where: value.has) { refuse("not_attempted has \(key): nothing was checked") }
            if value.has("inputs"), value["inputs"]?.array.map({ $0.isEmpty || $0.contains { $0.string == nil } }) ?? true { refuse("inputs is not a list of <kind>=<path>") }
            verdicts.append(verdict)
        }
        if verdicts.isEmpty, problems.isEmpty { problems.append("holds no verdict") }
        return (verdicts, problems)
    }

    /// The record of a verdict. `ledger` is the one whose statement was checked.
    static func record(_ verdict: Verdict, of run: Run, ledger: VerificationLedger, file: (String, String) throws -> VerificationRecord.Input) throws -> JSONValue {
        func text(_ key: String, _ value: String?) -> [JSONMember] { value.map { [JSONMember(key: key, value: .string($0))] } ?? [] }
        func given(_ key: String) -> [JSONMember] { verdict.value[key].map { [JSONMember(key: key, value: $0)] } ?? [] }
        var members = text("prop_id", verdict.id) + text("method", run.method) + text("status", verdict.status) + text("checked_at", run.checkedAt)
        members += given("evidence_ref") + given("evidence_snapshot")
        if let tool = run.tool { members.append(JSONMember(key: "tool", value: .object(text("name", tool) + text("version", run.toolVersion)))) }
        members += text("checker", run.checker) + given("notes")
        // A proposition left out was not read.
        guard verdict.status != "not_attempted" else { return .object(members + given("concerns")) }
        members += text("read_at", run.readAt)
        if let model = run.model { members.append(JSONMember(key: "reader", value: .object(text("model", model) + text("run", run.session)))) }
        if !run.covers.isEmpty { members.append(JSONMember(key: "covers", value: .array(run.covers.map(JSONValue.string)))) }

        for id in [verdict.id] + (verdict.value["concerns"]?.array?.compactMap(\.string) ?? []) {
            if let count = run.repeated[JSONKey(id)] {
                throw VerificationLedger.Failure(message: "\(PythonText.repr(.string(id))) is the id of \(count) lines of the ledger that was checked")
            }
        }
        guard let own = ledger[verdict.id] else { throw VerificationLedger.Failure(message: "its proposition is not in the ledger that was checked") }
        var inputs: [VerificationRecord.Input] = []
        func add(_ new: VerificationRecord.Input) {
            if !inputs.contains(where: { $0.kind == new.kind && JSONKey($0.ref) == JSONKey(new.ref) }) { inputs.append(new) }
        }
        add(.init(kind: "proposition", ref: verdict.id, sha256: CanonicalJSON.digest(ofRow: own.value)))
        for concerned in verdict.value["concerns"]?.array?.compactMap(\.string) ?? [] {
            guard let row = ledger[concerned] else { throw VerificationLedger.Failure(message: "concerns names \(PythonText.repr(.string(concerned))), which is not in the ledger that was checked") }
            add(.init(kind: "proposition", ref: concerned, sha256: CanonicalJSON.digest(ofRow: row.value)))
        }
        // A model that derives the proposition again is given those that it cites. The other methods check a
        // statement, and so do the readings that are no walk of the derivation.
        if run.method == "cross_model", run.covers.isEmpty || !Set(run.covers).isDisjoint(with: Reading.derivation.checks) {
            for input in try ProofreadRecords.propositions(of: own, reading: .derivation, in: ledger).dropFirst() { add(input) }
        }
        run.inputs.forEach(add)
        for item in verdict.value["inputs"]?.array?.compactMap(\.string) ?? [] {
            guard let (kind, path) = VerificationRecord.Input.kindAndPath(item) else { throw VerificationLedger.Failure(message: "inputs: \(VerificationRecord.Input.problem(item))") }
            add(try file(kind, path))
        }
        members.append(JSONMember(key: "inputs", value: .array(inputs.map { .object(text("kind", $0.kind) + text("ref", $0.ref) + text("sha256", $0.sha256)) })))
        return .object(members + given("supersedes") + given("concerns"))
    }

    /// A record on one line, also for a reader that ends a line where Python does: JSON allows the three
    /// characters above U+0020 at which it does inside a string.
    static func line(_ record: JSONValue) -> String {
        Revise.dumps(record).replacing("\u{2028}", with: "\\u2028").replacing("\u{2029}", with: "\\u2029").replacing("\u{85}", with: "\\u0085")
    }

    /// What is said of the earlier records on the proposition that are against it and that the new record
    /// leaves as they are. `replaced` are the digests that some record names in `supersedes`, `unsettled`
    /// the lines of the records that are out of date and that no present one stands for.
    static func standing(_ new: VerificationRecord, among earlier: [VerificationRecord], replaced: Set<String>, unsettled: Set<Int>,
                         isOutdated: (VerificationRecord) -> Bool) -> [String] {
        guard new.hasVerdict, new.status != "refuted" else { return [] }
        let same = earlier.filter { JSONKey($0.method) == JSONKey(new.method) && $0.judges == nil && $0.hasVerdict }
        // Of the records of the earlier format only the latest counts (VerificationVerdicts, rule 4).
        let latest = same.filter(\.isPlain).reduce(nil as VerificationRecord?) { best, record in best.map { $0.checkedAt <= record.checkedAt ? record : $0 } ?? record }
        return same.filter { old in
            old.isAgainst && (!old.isPlain || old.line == latest?.line) && !replaced.contains(old.digest)
                && (!isOutdated(old) || unsettled.contains(old.line))
        }.map { old in
            let start = "the \(old.status) of \(old.checkedAt) on line \(old.line) of the records "
                + (isOutdated(old) ? "is about an earlier version, and nothing shows that what was found wrong was checked again" : "still stands beside this \(new.status)")
            return start + (Set(old.covers).isSubset(of: new.covers) ? "; to replace it, give the verdict \"supersedes\": [\"\(old.digest)\"]"
                : "; it covers a check that this one does not, so this one cannot replace it")
        }
    }
}

struct VerdictRecordsOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "verdicts",
        abstract: "Print one verification record for each verdict of a run of Lean, a certificate, a CAS, another model or a reviewer.",
        discussion: """
            The file of --verdicts has one JSON object on a line, with prop_id (the full id), status, \
            and evidence_ref; notes, which partial and not_attempted need; and, when there is something \
            to say, evidence_snapshot, inputs (a list of manuscript=<path>, artifact=<path> or \
            sidecar=<path>), supersedes (the digests of earlier records) and concerns (the ids of \
            further propositions).
            Each record has under inputs the proposition with its digest, those of concerns, for \
            cross_model the propositions that it cites, and the files given. The records are judged \
            together with those of verification.jsonl beside the ledger, or of --records. One line that \
            cannot be used stops the run. An earlier verdict against a proposition that would still stand \
            is named on standard error with its digest; it is not replaced unless the verdict says so.
            Nothing is written: append what is printed to the sidecar.
            Exit codes: 0 the records were printed; 1 a verdict cannot be used; 2 a file cannot be read \
            or an argument is wrong.
            """)

    @Option(help: "The verdicts, one JSON object on a line.")
    var verdicts: String

    @Option(help: "The ledger, main.jsonl.")
    var ledger: String

    @Option(help: "lean, exact_certificate, cas, cross_model, human, or a name that begins with x-.")
    var method: String

    @Option(help: "The day the check ran, YYYY-MM-DD (default: today in Taipei).")
    var checkedAt: String?

    @Option(help: "Who says so: for human the reviewer, for lean who compared the statements.")
    var checker: String?

    @Option(help: "What ran the check, such as lean.")
    var tool: String?

    @Option(help: "The version of --tool.")
    var toolVersion: String?

    @Option(help: "The model that read. cross_model needs it.")
    var model: String?

    @Option(help: "The session or the job of --model.")
    var run: String?

    @Option(help: "The day of the reading, YYYY-MM-DD, when it is not the day of --checked-at.")
    var readAt: String?

    @Option(help: "A check that the reading of cross_model repeats, such as proofread:L1. Repeat for each.")
    var covers: [String] = []

    @Option(help: "A file that was read for every verdict: manuscript=<path>, artifact=<path> or sidecar=<path>. Repeat for each file.")
    var input: [String] = []

    @Option(help: "The ledger whose statements were checked, when it has changed since.")
    var readLedger: String?

    @Option(help: "The records there are (default: verification.jsonl beside the ledger, when it is there).")
    var records: String?

    private struct Stop: Error { let message: String }

    func result(workingDirectory: URL) -> CommandResult {
        do { return try convert(workingDirectory) } catch {
            return CommandResult(stderr: ["✗ \((error as? Stop)?.message ?? (error as? VerificationLedger.Failure)?.message ?? "\(error)")"], exitCode: 2)
        }
    }

    private func checked(_ date: String) throws -> VerdictRecords.Run {
        if method == "proofread" { throw Stop(message: "the records of proofread come from its checklist: propositions records proofread") }
        guard VerificationCheck.isMethod(method) else {
            throw Stop(message: "--method \(PythonText.repr(.string(method))) not in \(LedgerVocabulary.verificationMethods.filter { $0 != "proofread" }.joined(separator: "/")) and not an `x-` custom value")
        }
        for (name, value) in [("--checked-at", date), ("--read-at", readAt ?? date)] where !VerificationRecord.isDate(value) {
            throw Stop(message: "\(name) \(PythonText.repr(.string(value))) is not a YYYY-MM-DD date")
        }
        if let readAt, readAt > date { throw Stop(message: "--read-at \(readAt) is after the day of the check, \(date)") }
        for (name, value) in [("--checker", checker), ("--tool", tool), ("--tool-version", toolVersion), ("--model", model), ("--run", run)] {
            if let value, PythonText.stripped(value).isEmpty { throw Stop(message: "\(name) is empty") }
        }
        if toolVersion != nil, tool == nil { throw Stop(message: "--tool-version needs --tool") }
        if run != nil, model == nil { throw Stop(message: "--run needs --model") }
        if method == "cross_model", model == nil { throw Stop(message: "cross_model needs --model: without it nothing shows that another model read") }
        if method == "human", checker == nil { throw Stop(message: "human needs --checker, the reviewer") }
        if !covers.isEmpty, let problem = VerificationRecord.shapeProblems(.object([JSONMember(key: "covers", value: .array(covers.map(JSONValue.string)))])).first {
            throw Stop(message: "--\(problem)")
        }
        if method != "cross_model", !covers.isEmpty { throw Stop(message: "--covers is for cross_model: \(method) does no reading of the proofread walk") }
        return .init(method: method, checkedAt: date, readAt: readAt, checker: checker, tool: tool, toolVersion: toolVersion, model: model, session: run, covers: covers)
    }

    private func convert(_ workingDirectory: URL) throws -> CommandResult {
        func resolve(_ path: String) -> String {
            PythonText.isAbsolute(path) ? PythonText.path(path) : workingDirectory.path + "/" + PythonText.path(path)
        }
        func contents(_ path: String) throws -> Data {
            guard let bytes = VerificationCheck.contents(ofFile: resolve(path)) else { throw Stop(message: "cannot read \(PythonText.path(path))") }
            return bytes
        }
        func text(_ path: String) throws -> String {
            guard let text = PythonText.decoded(try contents(path)) else { throw Stop(message: "\(PythonText.path(path)) is not UTF-8") }
            return text
        }
        var about = try checked(checkedAt ?? ProofreadRecordsOptions.today())
        let present = try VerificationLedger(try contents(ledger)), read = try readLedger.map { try VerificationLedger(try contents($0)) } ?? present
        about.repeated = VerdictRecords.repeated(in: read)
        let directory = PythonText.parent(resolve(ledger)), shown = PythonText.path(verdicts)
        let beside = directory + "/verification.jsonl", sidecar = records.map(resolve) ?? beside
        var files: [String] = []
        func file(_ kind: String, _ path: String) throws -> VerificationRecord.Input {
            if ReadingOrder.following(resolve(path)) == ReadingOrder.following(sidecar) {
                throw VerificationLedger.Failure(message: "\(PythonText.path(path)) is the file of the records: it changes when this record is appended")
            }
            let input = try VerificationRecord.Input(kind: kind, file: resolve(path), directory: directory)
            let name = "\(kind) \(input.ref)"
            if !files.contains(name) { files.append(name) }
            return input
        }
        for item in input {
            guard let (kind, path) = VerificationRecord.Input.kindAndPath(item) else { throw Stop(message: "--input \(VerificationRecord.Input.problem(item))") }
            about.inputs.append(try file(kind, path))
        }

        var notes: [String] = []
        func refuse(_ problems: [String]) -> CommandResult {
            CommandResult(stderr: problems.map { "✗ \(shown) \($0)" } + ["✗ no records written"], exitCode: 1)
        }
        let (found, problems) = VerdictRecords.read(try text(verdicts), ledger: present)
        if !problems.isEmpty { return refuse(problems) }
        var lines: [String] = [], unusable: [String] = []
        for verdict in found {
            do { lines.append(VerdictRecords.line(try VerdictRecords.record(verdict, of: about, ledger: read, file: file))) } catch let failure as VerificationLedger.Failure {
                unusable.append("L\(verdict.line): \(failure.message)")
            }
        }
        if !unusable.isEmpty { return refuse(unusable) }

        // The records there are, and the new ones after them, as the sidecar will have them.
        // A link to nothing is no absence: earlier records could be where it leads.
        var info = stat()
        let earlierText = try records.map(text) ?? (lstat(beside, &info) == 0 ? text(beside) : "")
        let before = PythonText.lines(earlierText).count
        let whole = PythonText.lines(earlierText) + lines
        let outcome = VerificationCheck.run(records: whole.map { $0 + "\n" }.joined(), ledger: present, directory: directory, given: "")
        func verdict(_ line: Int) -> VerdictRecords.Verdict { found[line - before - 1] }
        let errors = outcome.errors.filter { $0.line > before }
        if !errors.isEmpty { return refuse(errors.map { "L\(verdict($0.line).line): \($0.message)" }) }

        let all = whole.enumerated().compactMap { index, raw in (try? JSONValue.parse(raw)).flatMap { $0.isObject ? VerificationRecord(line: index + 1, value: $0) : nil } }
        let valid = all.filter { outcome.currency[$0.line] != nil }, replaced = VerificationVerdicts.replacedDigests(valid)
        let earlier = Dictionary(grouping: valid.filter { $0.line <= before }) { JSONKey($0.propID) }
        let unsettled = Set(outcome.verdicts.flatMap { $0.outdated.map(\.line) })
        for record in valid where record.line > before {
            notes += VerdictRecords.standing(record, among: earlier[JSONKey(record.propID)] ?? [], replaced: replaced, unsettled: unsettled) { outcome.currency[$0.line] == .outdated }
                .map { "⚠ \(shown) L\(verdict(record.line).line): \($0)" }
        }
        for finding in outcome.sameModel + outcome.warnings + outcome.stale where finding.line > before {
            notes.append("⚠ \(shown) L\(verdict(finding.line).line): \(finding.message)")
        }
        if outcome.errors.contains(where: { $0.line <= before }) {
            notes.append("⚠ the records there are have errors, and a record with an error was not compared; propositions validate verification names them")
        }
        if let last = earlierText.unicodeScalars.last, last != "\n", last != "\r" {
            notes.append("⚠ the last line of the records there are has no line end: add one before you append")
        }
        if readLedger == nil, found.contains(where: { $0.status != "not_attempted" }) {
            notes.append("⚠ nothing shows that \(PythonText.path(ledger)) is the ledger whose statements were checked; the digests are those of the ledger as it is now")
        }
        if !files.isEmpty {
            notes.append("⚠ nothing shows that these files are as they were read; the digests are those of the files as they are now: \(files.joined(separator: ", "))")
        }
        return CommandResult(stdout: lines, stderr: notes, exitCode: 0)
    }
}
