import ArgumentParser
import Foundation

/// `propositions audit works`: what the records of `cite-check` say about the works that an article cites and
/// about what its propositions take from them (issue 50, specification `cited-works`).
///
/// The readings are those of the plugin `cite-check`; this compares their records with the article as it is
/// now. A record counts only for the wording it was made for, and a citation is found by its key, its
/// optional arguments and its paragraph, because line numbers move. A record is data: nothing in it is
/// followed, and its text is printed with control characters made visible.
struct AuditWorks {
    static let found = "works:found", named = "works:named", agrees = "works:agrees"
    static let rules: [(id: String, unit: CheckReport.Unit)] = [(found, .article), (named, .proposition), (agrees, .proposition)]

    private(set) var works = CheckReport.Rule(found, unit: .article)
    private(set) var support = CheckReport.Rule(named, unit: .proposition)
    private(set) var agreement = CheckReport.Rule(agrees, unit: .proposition)
    private(set) var lines: [String] = []
    /// What was not checked and is not a retired proposition.
    private(set) var unchecked = 0

    private let manuscript: CitationPlaces
    private let records: CiteCheck.Records
    private let entries: [JSONKey: AuditCitations.Entry]

    var isClear: Bool { unchecked == 0 && [works, support, agreement].allSatisfy(\.findings.isEmpty) }

    init(manuscript: CitationPlaces, records: CiteCheck.Records, propositions: [SectionPlacement.Proposition]) {
        self.manuscript = manuscript
        self.records = records
        entries = Dictionary(manuscript.entries.map { (JSONKey($0.key), $0) }) { first, _ in first }
        judgeWorks()
        let names = CheckReport.names(of: propositions.map { ($0.line, $0.id, $0.retiredIsWellFormed) })
        for (proposition, unit) in zip(propositions, names) { judge(proposition, unit) }
        let findings = [works, support, agreement].flatMap(\.findings)
        func count(_ severity: String) -> Int { findings.filter { $0.severity == severity }.count }
        lines.append("audit works: \(count("error")) error(s), \(count("warning")) warning(s); \(cited.count) entr\(cited.count == 1 ? "y" : "ies") cited; "
            + "\(support.examined.count) proposition(s) with support outside the paper and \(agreement.examined.count) with a citation checked, \(unchecked) not checked")
    }

    /// The lines that are no record of anything. A second record of an entry is told where the entry is judged.
    private var unreadable: [CiteCheck.Problem] {
        let second = Set(records.second.values.joined())
        return records.problems.filter { !second.contains($0.line!) }
    }

    // MARK: - The works

    /// The entries that the manuscript cites, by `\nocite` too.
    private var cited: [AuditCitations.Entry] {
        let without = Set(manuscript.uncited.map { JSONKey($0.key) })
        return manuscript.entries.filter { !without.contains(JSONKey($0.key)) }
    }

    /// The record of an entry, or why there is none that says something about the entry as it is.
    private enum Known {
        case record(JSONValue)
        case none(String)
    }

    private func known(_ entry: AuditCitations.Entry) -> Known {
        guard let record = records.entries[JSONKey(entry.key)]?.record else { return .none("has no record") }
        guard records.second[JSONKey(entry.key)] == nil else { return .none("has more than one record") }
        guard CiteCheck.filled(record, CiteCheck.entryWording) else { return .none("has a record that does not say for which wording of the entry it was made") }
        guard record[CiteCheck.entryWording]!.string == CitationPlaces.digest(entry) else { return .none("has a record of another wording of the entry") }
        return .record(record)
    }

    /// Why a work that is cited was not found, or nil when it was.
    private func notFound(_ key: String) -> String? {
        guard let entry = entries[JSONKey(key)] else { return "has no entry in the bibliography" }
        switch known(entry) {
        case let .none(reason): return reason
        case let .record(record): return record["work"]!.string == "unconfirmed" ? "is unconfirmed" + Self.because(record) : nil
        }
    }

    private static func because(_ record: JSONValue) -> String { CiteCheck.filled(record, "reason") ? ": \(record["reason"]!.string!)" : ", and no reason is given" }

    private static func decision(_ record: JSONValue) -> String {
        record["decision"].map { "; the author decided on \($0["on"]!.string!): \($0["words"]!.string!)" } ?? ""
    }

    private mutating func judgeWorks() {
        var messages = manuscript.notRead.map { "not read: \($0)" }
        for problem in unreadable { messages.append("not read: line \(problem.line!) of the records: \(problem.message)") }
        for entry in cited {
            if let reason = notFound(entry.key) { messages.append("\(entry.key) \(reason)"); continue }
            guard case let .record(record) = known(entry) else { continue }
            if let notice = record["notice"]?.string, ["retracted", "withdrawn"].contains(notice) {
                let source = record["notice_source"]?.string.map { ", as \($0) says" } ?? ""
                messages.append("\(entry.key) was \(notice)\(source)" + Self.decision(record))
            }
            if record["work"]!.string == "different", !record.has("decision") {
                let differences = (record["differences"]?.array ?? []).map { "\($0["field"]!.string!) \($0["listed"]!.string!), and the work prints \($0["printed"]!.string!)" }
                messages.append("the entry \(entry.key) differs from the work" + (differences.isEmpty ? "" : ": " + differences.joined(separator: "; ")))
            }
        }
        messages += manuscript.unlisted.map { "\($0.key) has no entry in the bibliography" }
        works.scope = ["\(cited.count) cited entr\(cited.count == 1 ? "y" : "ies") of the bibliography"]
        guard !messages.isEmpty || !cited.isEmpty else { works.nothingToCompare = [CheckReport.article]; return }
        works.examined = [CheckReport.article]
        for message in messages {
            works.findings.append(.init(CheckReport.article, "warning", message))
            lines.append("WARN \(Self.found): \(CiteOrder.visible(message))")
        }
    }

    // MARK: - The propositions

    private mutating func judge(_ proposition: SectionPlacement.Proposition, _ unit: String) {
        guard proposition.isLive else {
            let reason = proposition.retiredIsWellFormed ? "it is retired" : "its retired block is not well formed"
            support.skipped.append(.init(unit, reason))
            agreement.skipped.append(.init(unit, reason))
            if !proposition.retiredIsWellFormed { note("NOT CHECKED \(Self.named), \(Self.agrees)", proposition, reason, unchecked: true) }
            return
        }
        let isExternal = proposition.value["evidence_class"]?.string == "external"
        let text = proposition.value["text"]?.string
        let citations = manuscript.cited(in: text ?? "")
        // What keeps the whole proposition from being checked: a citation that is there and cannot be told.
        let obstacle = text == nil ? "it has no text"
            : citations.unread.isEmpty ? nil : "the keys that \(citations.unread.first!) cites are not listed"

        if !isExternal {
            support.nothingToCompare.append(unit)
        } else if let obstacle {
            skip(\.support, proposition, unit, obstacle)
        } else {
            support.examined.append(unit)
            var seen: Set<JSONKey> = []
            let keys = citations.citations.map(\.key).filter { seen.insert(JSONKey($0)).inserted }
            let messages = keys.isEmpty ? ["its support lies outside the paper, and it cites no work"]
                : keys.compactMap { key in notFound(key).map { "its support lies outside the paper, and the work \(key) \($0)" } }
            for message in messages { find(\.support, proposition, unit, "warning", message) }
        }

        if let obstacle {
            skip(\.agreement, proposition, unit, obstacle)
        } else if citations.citations.isEmpty {
            agreement.nothingToCompare.append(unit)
        } else {
            judgeAgreement(proposition, unit, citations.citations)
        }
    }

    /// A key with the optional arguments of its citation.
    private struct Citation: Hashable {
        let key: JSONKey, note: JSONKey

        init(_ key: String, _ note: String) { (self.key, self.note) = (JSONKey(key), JSONKey(note)) }
    }

    private mutating func judgeAgreement(_ proposition: SectionPlacement.Proposition, _ unit: String, _ citations: [(key: String, note: String)]) {
        var findings: [(severity: String, message: String)] = [], open: [String] = []
        // A line that is no record could be one against a citation.
        if !unreadable.isEmpty { open.append("a line of the records cannot be read") }
        var seen: Set<Citation> = []
        for (key, note) in citations where seen.insert(Citation(key, note)).inserted {
            let shown = "\(key)\(note.isEmpty ? "" : " \(note)")"
            let paragraphs = self.paragraphs(of: proposition, Citation(key, note))
            guard !paragraphs.isEmpty else { open.append("its citation of \(shown) is not found at its location"); continue }
            for paragraph in paragraphs {
                let judged = judge(key, note, paragraph: paragraph, shown: shown)
                findings += judged.findings
                open += judged.open
            }
        }
        // What is wrong stays wrong, whatever else is open. Otherwise the proposition waits for what is open.
        if open.isEmpty || findings.contains(where: { $0.severity == "error" }) {
            agreement.examined.append(unit)
            for item in findings { find(\.agreement, proposition, unit, item.severity, item.message) }
            for reason in open { find(\.agreement, proposition, unit, "warning", "not judged: \(reason)") }
        } else {
            skip(\.agreement, proposition, unit, (open + findings.map(\.message)).joined(separator: "; "))
        }
    }

    /// The paragraphs in which the manuscript cites so within the lines of the proposition.
    private func paragraphs(of proposition: SectionPlacement.Proposition, _ citation: Citation) -> [String] {
        let order = manuscript.manuscript.order
        guard let location = proposition.value["location"]?.string.flatMap(Location.parse), let name = order.name(of: location.file),
              let index = order.files.firstIndex(of: name) else { return [] }
        let file = manuscript.manuscript.sources[index].shown
        var seen: Set<String> = []
        return manuscript.places.filter { place in
            place.file == file && location.start <= place.line && place.line <= location.end && Citation(place.key, place.note) == citation
        }.map(\.paragraph).filter { seen.insert($0).inserted }
    }

    /// What the records say of the citations of one work with the same optional arguments in one paragraph.
    private func judge(_ key: String, _ note: String, paragraph: String, shown: String) -> (findings: [(severity: String, message: String)], open: [String]) {
        let citation = Citation(key, note)
        let all = records.citations.map(\.record).filter { Citation($0["key"]!.string!, $0["note"]!.string!) == citation }
        let own = all.filter { $0[CiteCheck.paragraphWording]?.string == paragraph }
        guard !own.isEmpty else {
            let present = Set(manuscript.places.filter { Citation($0.key, $0.note) == citation }.map(\.paragraph))
            if all.contains(where: { !CiteCheck.filled($0, CiteCheck.paragraphWording) }) {
                return ([], ["the record of its citation of \(shown) does not say for which wording of the paragraph it was made"])
            }
            let isOld = all.contains { !present.contains($0[CiteCheck.paragraphWording]!.string!) }
            return ([], [isOld ? "the record of its citation of \(shown) is of another wording of the paragraph" : "its citation of \(shown) has no record"])
        }
        var findings: [(severity: String, message: String)] = [], open: [String] = []
        for record in own {
            let claim = "\(shown) for \(JSONValue.quoted(record["claim"]!.string!))", verdict = record["verdict"]!.string!
            switch verdict {
            case "supported":
                if !CiteCheck.filled(record, "challenge") { open.append("no second reader challenged the verdict on \(claim)") }
            case "unconfirmed":
                open.append("the citation of \(claim) is unconfirmed" + Self.because(record))
            default:
                findings.append((verdict == "not supported" ? "error" : "warning", "\(verdict): the citation of \(claim)" + Self.because(record) + Self.decision(record)))
            }
        }
        let count = manuscript.places.filter { $0.paragraph == paragraph && Citation($0.key, $0.note) == citation }.count
        let claims = Set(own.map { PythonText.normalized($0["claim"]!.string!) }).count
        if claims < count { open.append("the paragraph cites \(shown) \(count) times, and the records hold \(claims) claim(s)") }
        return (findings, open)
    }

    // MARK: - What is said

    private mutating func note(_ what: String, _ proposition: SectionPlacement.Proposition, _ message: String, unchecked isOpen: Bool = false) {
        lines.append("\(what): \(proposition.name): \(CiteOrder.visible(message))")
        if isOpen { unchecked += 1 }
    }

    private mutating func skip(_ rule: WritableKeyPath<AuditWorks, CheckReport.Rule>, _ proposition: SectionPlacement.Proposition, _ unit: String, _ reason: String) {
        self[keyPath: rule].skipped.append(.init(unit, reason))
        note("NOT CHECKED \(self[keyPath: rule].id)", proposition, reason, unchecked: true)
    }

    private mutating func find(_ rule: WritableKeyPath<AuditWorks, CheckReport.Rule>, _ proposition: SectionPlacement.Proposition, _ unit: String, _ severity: String, _ message: String) {
        self[keyPath: rule].findings.append(.init(unit, severity, message))
        note("\(severity == "error" ? "ERROR" : "WARN") \(self[keyPath: rule].id)", proposition, message)
    }
}

struct AuditWorksOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "works",
        abstract: "Whether the works that the article cites were found, and say what it takes from them, as the records of cite-check have it.",
        discussion: """
            Reads no work and asks no source: that is what the plugin cite-check does, whose records this compares \
            with the article. A record counts for the wording it was made for (its keys entry_sha256 and \
            paragraph_sha256), and a citation is found by its key, its optional arguments and its paragraph. \
            Whether the passages of the records stand in the full texts is for cite-check check to say.
            works:found, for the article: each cited entry was found; a work that was retracted or withdrawn, and an \
            entry that differs from the work without a decision of the author, are warnings. works:named, for each \
            proposition with the evidence class external: it cites a work, and each work it cites was found. \
            works:agrees, for each proposition that cites a work: `not supported` is an error, whatever the author \
            decided, `partly supported`, `wrong place` and `cannot tell` are warnings, and a citation that is \
            unconfirmed or has no record leaves the proposition not checked.
            Exit codes: 0 no finding, and nothing was left unchecked; 1 otherwise; 2 a file cannot be read or used, \
            or an argument is wrong.
            """)

    @Option(help: "The manuscript's main file.")
    var tex: String

    @Option(help: "The ledger.")
    var jsonl = CiteOrderRun.defaultLedger

    @Option(help: "The records of cite-check (default: cite-check.jsonl in the ledger's directory).")
    var works: String?

    @OptionGroup var report: ReportFileOption

    func result(workingDirectory: URL) -> CommandResult {
        let files = FilesRead(), path = report.path
        func resolve(_ path: String) -> URL { path.hasPrefix("/") ? URL(fileURLWithPath: path) : workingDirectory.appendingPathComponent(path) }
        func stop(_ message: String) -> CommandResult {
            let result = CommandResult(stderr: ["error: \(message)"], exitCode: 2)
            return result.reporting(.stopped("audit works", rules: AuditWorks.rules, reason: result.reason), to: path, workingDirectory: workingDirectory, inputs: files.asked)
        }
        let given = works ?? FilesRead.beside(jsonl, "cite-check.jsonl")
        let main = resolve(tex), ledger = resolve(jsonl), list = resolve(given)
        guard let text = files.text(ledger) else { return stop("cannot read the ledger \(CiteOrder.visible(jsonl))") }
        guard let records = PythonText.decoded(files.data(list)) else { return stop("cannot read the records of cite-check \(CiteOrder.visible(given))") }
        do {
            let propositions = try SectionPlacement.propositions(ledger: text)
            let manuscript = try CitationPlaces(main: main, files: files)
            let audit = AuditWorks(manuscript: manuscript, records: CiteCheck.Records(records), propositions: propositions)
            // The bibliography is named from the directory of the main file.
            let bibliography = manuscript.bibliography.map { CheckReport.Input(path: $0.path.hasPrefix("/") ? $0.path : FilesRead.beside(tex, $0.path), sha256: $0.sha256) }
            let inputs = files.inputs([(jsonl, ledger), (given, list)] + FilesRead.tree(manuscript.manuscript.order, main: main, given: tex)) + bibliography
            return CommandResult(stdout: audit.lines, exitCode: audit.isClear ? 0 : 1)
                .reporting(CheckReport(command: "audit works", inputs: inputs, rules: [audit.works, audit.support, audit.agreement]),
                           to: path, workingDirectory: workingDirectory, inputs: files.asked)
        } catch let failure as SectionPlacement.Failure {
            return stop(failure.message)
        } catch let failure as Audit.Failure {
            return stop(failure.message)
        } catch {
            return stop("the manuscript could not be read")
        }
    }
}
