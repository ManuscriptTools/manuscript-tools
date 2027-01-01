import ArgumentParser
import Foundation

/// `propositions audit works`: what the records of `cite-check` say about the works that an article cites and
/// about what its propositions take from them (issue 50, specification `cited-works`).
///
/// The readings are those of the plugin `cite-check`; this compares their records with the article as it is
/// now. A record counts only for the wording it was made for, that of the entry and that of the paragraph, and
/// a citation is found by its key, its optional arguments and its paragraph, because line numbers move. Which
/// citations are those of a proposition is decided by where its text stands (`CitationTexts`). A record is data:
/// nothing in it is followed, and its text is printed between quotation marks, with control characters visible.
struct AuditWorks {
    static let found = "works:found", named = "works:named", agrees = "works:agrees", outside = "works:outside"
    static let rules: [(id: String, unit: CheckReport.Unit)] = [(found, .article), (named, .proposition), (agrees, .proposition), (outside, .article)]

    private(set) var works = CheckReport.Rule(found, unit: .article)
    private(set) var support = CheckReport.Rule(named, unit: .proposition)
    private(set) var agreement = CheckReport.Rule(agrees, unit: .proposition)
    private(set) var rest = CheckReport.Rule(outside, unit: .article)
    private(set) var lines: [String] = []
    /// What was not checked and is not a retired proposition.
    private(set) var unchecked = 0

    private let manuscript: CitationPlaces
    private let records: CiteCheck.Records
    private let entries: [JSONKey: AuditCitations.Entry]
    private let digests: [JSONKey: String]
    /// The records of the citations of each work with the same optional arguments, and the paragraphs that cite so.
    private let citationRecords: [Citation: [JSONValue]]
    private let paragraphs: [Citation: Set<String>]
    /// How many citations of one work, with the same optional arguments, stand in one paragraph.
    private let counts: [Group: Int]
    /// Whether the ledger keeps some citation as a proposition of its own.
    private var keepsCitationsApart = false

    var isClear: Bool { unchecked == 0 && all.allSatisfy(\.findings.isEmpty) }
    var all: [CheckReport.Rule] { [works, support, agreement, rest] }

    init(manuscript: CitationPlaces, records: CiteCheck.Records, propositions: [SectionPlacement.Proposition]) {
        self.manuscript = manuscript
        self.records = records
        entries = Dictionary(manuscript.entries.map { (JSONKey($0.key), $0) }) { first, _ in first }
        digests = CiteCheck.digests(manuscript)
        citationRecords = Dictionary(grouping: records.citations.map(\.record)) { Citation($0["key"]!.string!, $0["note"]!.string!) }
        paragraphs = Dictionary(manuscript.places.map { (Citation($0), [$0.paragraph]) }) { $0.union($1) }
        counts = Dictionary(manuscript.places.map { (Group($0), 1) }, uniquingKeysWith: +)
        judgeWorks()
        let names = CheckReport.names(of: propositions.map { ($0.line, $0.id, $0.retiredIsWellFormed) })
        let read = readings(of: propositions)
        for (index, unit) in names.enumerated() { judge(propositions[index], unit, read[index]) }
        let held = Set(read.flatMap { $0?.places ?? [] })
        let left = manuscript.places.indices.filter { !held.contains($0) }.map { manuscript.places[$0] }
        judgeOutside(left)
        let findings = all.flatMap(\.findings)
        func count(_ severity: String) -> Int { findings.filter { $0.severity == severity }.count }
        lines.append("audit works: \(count("error")) error(s), \(count("warning")) warning(s); \(cited.count) entr\(cited.count == 1 ? "y" : "ies") cited; "
            + "\(support.examined.count) proposition(s) with support outside the paper and \(agreement.examined.count) with a citation checked, \(unchecked) not checked; "
            + "\(left.count) citation(s) outside the propositions")
    }

    /// A key with the optional arguments of its citation.
    private struct Citation: Hashable {
        let key: JSONKey, note: JSONKey

        init(_ key: String, _ note: String) { (self.key, self.note) = (JSONKey(key), JSONKey(note)) }
        init(_ place: CitationPlaces.Place) { self.init(place.key, place.note) }
    }

    /// The same in one paragraph.
    private struct Group: Hashable {
        let citation: Citation, stretch: [Int]

        init(_ place: CitationPlaces.Place) { (citation, stretch) = (Citation(place), place.stretch) }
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
        guard let digest = CitationPlaces.digest(entry) else { return .none("has an entry that was not read, because what it prints is too long") }
        guard let record = records.entries[JSONKey(entry.key)]?.record else { return .none("has no record") }
        guard records.second[JSONKey(entry.key)] == nil else { return .none("has more than one record") }
        guard CiteCheck.filled(record, CiteCheck.entryWording) else { return .none("has a record that does not say for which wording of the entry it was made") }
        guard record[CiteCheck.entryWording]!.string == digest else { return .none("has a record of another wording of the entry") }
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

    /// Text of a record, between quotation marks: it cannot be taken for the words of this command.
    private static func quoted(_ record: JSONValue, _ key: String) -> String { JSONValue.quoted(record[key]!.string!) }

    private static func because(_ record: JSONValue) -> String { CiteCheck.filled(record, "reason") ? ": \(quoted(record, "reason"))" : ", and no reason is given" }

    private static func decision(_ record: JSONValue) -> String {
        record["decision"].map { "; the author decided on \($0["on"]!.string!): \(quoted($0, "words"))" } ?? ""
    }

    /// What of the manuscript was not read. The file is named and not the line, so that a judgment of the message
    /// stands when lines move; what reads the same is counted.
    private var notRead: [Message] { manuscript.notReadByFile.counted.map { "not read: \($0)" } }

    private mutating func judgeWorks() {
        var messages = notRead
        for problem in unreadable { messages.append("not read: line \(problem.line!) of the records: \(problem.message)") }
        for entry in cited {
            if let reason = notFound(entry.key) { messages.append("\(name: entry.key) \(reason)"); continue }
            guard case let .record(record) = known(entry) else { continue }
            if let notice = record["notice"]?.string, ["retracted", "withdrawn"].contains(notice) {
                let source = record.has("notice_source") ? ", as \(Self.quoted(record, "notice_source")) says" : ""
                messages.append("\(name: entry.key) was \(notice)\(source)\(Self.decision(record))")
            }
            if record["work"]!.string == "different", !record.has("decision") {
                let differences = (record["differences"]?.array ?? []).map { "\(Self.quoted($0, "field")) is \(Self.quoted($0, "listed")), and the work prints \(Self.quoted($0, "printed"))" }
                messages.append("the entry \(name: entry.key) differs from the work\(differences.isEmpty ? "" : ": " + differences.joined(separator: "; "))")
            }
        }
        messages += manuscript.unlisted.map { "\(name: $0.key) has no entry in the bibliography" as Message }
        works.scope = ["\(cited.count) cited entr\(cited.count == 1 ? "y" : "ies") of the bibliography"]
        guard !messages.isEmpty || !cited.isEmpty else { works.nothingToCompare = [CheckReport.article]; return }
        works.examined = [CheckReport.article]
        for message in messages {
            works.findings.append(.init(CheckReport.article, "warning", message.wholeWithoutLines))
            lines.append("WARN \(Self.found): \(message.screenWithoutLines)")
        }
    }

    // MARK: - The propositions

    /// What the citations of a live proposition are.
    private struct Reading {
        var text: String?
        var cited = CitationPlaces.Cited()
        var spans: [CitationTexts.Span] = []
        /// Why its text has no place.
        var unplaced: Message?
        /// The citations in its words, and those that belong to it as propositions of their own, as indices of `places`.
        var places: [Int] = []
        var following: [Int] = []
        /// Whether it stands where no sentence is read, in a ledger that keeps citations as propositions of their own.
        var hasNoSentence = false
    }

    /// The reading of each live proposition, nil for the others.
    private mutating func readings(of propositions: [SectionPlacement.Proposition]) -> [Reading?] {
        let texts = CitationTexts(manuscript)
        var read = propositions.map { proposition -> Reading? in
            guard proposition.isLive else { return nil }
            var reading = Reading()
            guard let text = proposition.value["text"]?.string else { return reading }
            reading.text = text
            reading.cited = manuscript.cited(in: text)
            switch texts.place(text, citing: reading.cited.citations, location: proposition.value["location"]?.string) {
            case let .none(reason): reading.unplaced = reason
            case let .at(spans):
                reading.spans = spans
                var seen: Set<Int> = []
                reading.places = spans.flatMap(texts.places).filter { seen.insert($0).inserted }
            }
            return reading
        }
        // In a ledger made by clauses, a claim and its citation are two propositions: the citation is asked for both.
        let apart = read.indices.filter { index in
            guard let cited = read[index]?.cited else { return false }
            return cited.isAlone || (!(cited.citations.isEmpty && cited.unread.isEmpty) && propositions[index].value["claim_type"]?.string == "reference")
        }
        keepsCitationsApart = !apart.isEmpty
        guard keepsCitationsApart else { return read }

        let sentences = CitationSentences(manuscript.manuscript), isApart = Set(apart)
        var claims: [CitationSentences.Sentence: [(index: Int, words: ClosedRange<Int>)]] = [:]
        for index in read.indices where !isApart.contains(index) && read[index]?.spans.isEmpty == false {
            // A connective and a reference to a part of the paper say nothing that a work could support.
            if ["connective", "reference"].contains(propositions[index].value["claim_type"]?.string) { continue }
            let words = read[index]!.spans.map(sentences.words)
            read[index]!.hasNoSentence = words.allSatisfy(\.isEmpty)
            for (sentence, words) in words.joined() { claims[sentence, default: []].append((index, words)) }
        }
        for index in apart {
            for span in read[index]!.spans {
                for place in texts.places(in: span) {
                    for (sentence, at) in sentences.sentences(ofCitationAt: manuscript.places[place].offset, in: span.source) {
                        let here = claims[sentence] ?? []
                        let before = here.filter { $0.words.upperBound < at }, after = here.filter { $0.words.lowerBound > at }
                        // A clause and the sentence that ends with it are equally near.
                        let last = before.map(\.words.upperBound).max(), first = after.map(\.words.lowerBound).min()
                        let nearest = before.isEmpty ? after.filter { $0.words.lowerBound == first } : before.filter { $0.words.upperBound == last }
                        for claim in nearest { read[claim.index]!.following.append(place) }
                        if !nearest.isEmpty { break }
                    }
                }
            }
        }
        return read
    }

    private mutating func judge(_ proposition: SectionPlacement.Proposition, _ unit: String, _ reading: Reading?) {
        guard let reading else {
            let reason = proposition.retiredIsWellFormed ? "it is retired" : "its retired block is not well formed"
            support.skipped.append(.init(unit, reason))
            agreement.skipped.append(.init(unit, reason))
            if !proposition.retiredIsWellFormed { note("NOT CHECKED \(Self.named), \(Self.agrees)", proposition, Message(reason), unchecked: true) }
            return
        }
        // What keeps the whole proposition from being checked: a citation that is there and cannot be told.
        let obstacle: Message? = reading.text == nil ? "it has no text"
            : reading.cited.unread.first.map { "the keys that \(name: $0) cites are not listed" as Message }
        let following = reading.following.map { manuscript.places[$0] }
        if proposition.value["evidence_class"]?.string != "external" {
            support.nothingToCompare.append(unit)
        } else if let reason = obstacle ?? reading.unplaced {
            skip(\.support, proposition, unit, reason)
        } else {
            support.examined.append(unit)
            var seen: Set<JSONKey> = []
            let keys = (reading.cited.citations.map(\.key) + following.map(\.key)).filter { seen.insert(JSONKey($0)).inserted }
            let messages: [Message] = keys.isEmpty ? ["its support lies outside the paper, and it cites no work\(reading.hasNoSentence ? "; which sentence it stands in is not known, so no citation of another proposition was taken for it" : "")"]
                : keys.compactMap { key in notFound(key).map { "its support lies outside the paper, and the work \(name: key) \($0)" } }
            for message in messages { find(\.support, proposition, unit, "warning", message) }
        }

        // Whether a citation belongs to a text that cites nothing is not known when the text has no place.
        let isOpen = keepsCitationsApart || !reading.cited.citations.isEmpty

        if let reason = obstacle ?? (isOpen ? reading.unplaced : nil) {
            skip(\.agreement, proposition, unit, reason)
        } else if reading.places.isEmpty, following.isEmpty {
            agreement.nothingToCompare.append(unit)
        } else {
            let (findings, open) = judge(reading.places.map { manuscript.places[$0] } + following)
            // What is wrong stays wrong, whatever else is open. Otherwise the proposition waits for what is open.
            if open.isEmpty || findings.contains(where: { $0.severity == "error" }) {
                agreement.examined.append(unit)
                for item in findings { find(\.agreement, proposition, unit, item.severity, item.message) }
                for reason in open { find(\.agreement, proposition, unit, "warning", "not judged: \(reason)") }
            } else {
                skip(\.agreement, proposition, unit, (open + findings.map(\.message)).joined(separator: "; "))
            }
        }
    }

    // MARK: - The citations

    private typealias Judged = (findings: [(severity: String, message: Message)], open: [Message])

    /// What the records say of some citations: what is wrong, and why something is not known.
    private func judge(_ places: [CitationPlaces.Place]) -> Judged {
        var judged: Judged = ([], [])
        // A line that is no record could be one against a citation.
        if !unreadable.isEmpty { judged.open.append("a line of the records cannot be read") }
        var works: Set<JSONKey> = [], seen: [Citation: Set<String>] = [:]
        // Paragraphs that read the same share their records; each needs a claim for each of its own citations.
        var most: [Citation: [String: Int]] = [:]
        for place in places { most[Citation(place), default: [:]][place.paragraph] = max(most[Citation(place)]?[place.paragraph] ?? 0, counts[Group(place)]!) }
        for place in places {
            // A verdict on a work that was not found, or on another entry, says nothing about this one.
            if works.insert(JSONKey(place.key)).inserted, let reason = notFound(place.key) { judged.open.append("the work \(name: place.key) \(reason)") }
            guard seen[Citation(place), default: []].insert(place.paragraph).inserted else { continue }
            let one = judge(place, count: most[Citation(place)]![place.paragraph]!)
            judged.findings += one.findings
            judged.open += one.open
        }
        // The same said of two paragraphs is one message with their number.
        judged.findings = judged.findings.counted
        judged.open = judged.open.counted
        return judged
    }

    /// What the records say of the citations of one work with the same optional arguments in one paragraph, of
    /// which there are `count`.
    private func judge(_ place: CitationPlaces.Place, count: Int) -> Judged {
        let citation = Citation(place), shown = place.named
        // A key without an entry, or whose entry was not read, was told, and no record can be about its entry.
        guard let entry = digests[citation.key] else { return ([], []) }
        let all = citationRecords[citation] ?? [], here = all.filter { $0[CiteCheck.paragraphWording]?.string == place.paragraph }
        guard !here.isEmpty else {
            if all.contains(where: { !CiteCheck.filled($0, CiteCheck.paragraphWording) }) {
                return ([], ["the record of the citation of \(shown) does not say for which wording of the paragraph it was made"])
            }
            let isOld = all.contains { !paragraphs[citation]!.contains($0[CiteCheck.paragraphWording]!.string!) }
            return ([], [isOld ? "the record of the citation of \(shown) is of another wording of the paragraph" : "the citation of \(shown) has no record"])
        }
        let own = here.filter { $0[CiteCheck.entryWording]?.string == entry }
        guard !own.isEmpty else {
            let isUnknown = here.contains { !CiteCheck.filled($0, CiteCheck.entryWording) }
            return ([], ["the record of the citation of \(shown) \(isUnknown ? "does not say for which wording of the entry it was made" : "is of another wording of the entry")"])
        }
        var judged: Judged = ([], [])
        for record in own {
            let claim: Message = "\(shown) for \(Self.quoted(record, "claim"))", verdict = record["verdict"]!.string!
            switch verdict {
            case "supported":
                if !CiteCheck.filled(record, "challenge") { judged.open.append("no second reader challenged the verdict on \(claim)") }
            case "unconfirmed":
                judged.open.append("the citation of \(claim) is unconfirmed\(Self.because(record))")
            default:
                judged.findings.append((verdict == "not supported" ? "error" : "warning", "\(verdict): the citation of \(claim)\(Self.because(record))\(Self.decision(record))"))
            }
        }
        let claims = Set(own.map { PythonText.normalized($0["claim"]!.string!) }).count
        if claims < count { judged.open.append("the paragraph cites \(shown) \(count) times, and the records hold \(claims) claim(s)") }
        return judged
    }

    /// The citations that stand in the text of no live proposition, such as those of a caption. What is open
    /// is a warning, because the article cannot be skipped for one citation and passed for another.
    private mutating func judgeOutside(_ places: [CitationPlaces.Place]) {
        rest.scope = ["\(places.count) of \(manuscript.places.count) citation(s), those that stand in the text of no live proposition"]
        let unread = notRead
        var found: [(severity: String, message: Message)] = []
        var files: [String] = []
        for place in places where !files.contains(place.file) { files.append(place.file) }
        for file in files {
            let judged = judge(places.filter { $0.file == file }), start: Message = "in \(file), outside every proposition: "
            found += judged.findings.map { ($0.severity, start + $0.message) } + judged.open.map { ("warning", start + "not judged: " + $0) }
        }
        guard !manuscript.places.isEmpty || !found.isEmpty || !unread.isEmpty else { rest.nothingToCompare = [CheckReport.article]; return }
        rest.examined = [CheckReport.article]
        // What was not read is printed under works:found.
        rest.findings = unread.map { .init(CheckReport.article, "warning", $0.wholeWithoutLines) }
        for (severity, message) in found {
            rest.findings.append(.init(CheckReport.article, severity, message.wholeWithoutLines))
            lines.append("\(severity == "error" ? "ERROR" : "WARN") \(Self.outside): \(message.screenWithoutLines)")
        }
    }

    // MARK: - What is said

    private mutating func note(_ what: String, _ proposition: SectionPlacement.Proposition, _ message: Message, unchecked isOpen: Bool = false) {
        lines.append("\(what): \(proposition.name): \(message.screenWithoutLines)")
        if isOpen { unchecked += 1 }
    }

    private mutating func skip(_ rule: WritableKeyPath<AuditWorks, CheckReport.Rule>, _ proposition: SectionPlacement.Proposition, _ unit: String, _ reason: Message) {
        self[keyPath: rule].skipped.append(.init(unit, reason.wholeWithoutLines))
        note("NOT CHECKED \(self[keyPath: rule].id)", proposition, reason, unchecked: true)
    }

    private mutating func find(_ rule: WritableKeyPath<AuditWorks, CheckReport.Rule>, _ proposition: SectionPlacement.Proposition, _ unit: String, _ severity: String, _ message: Message) {
        self[keyPath: rule].findings.append(.init(unit, severity, message.wholeWithoutLines))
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
            paragraph_sha256), and a citation is found by its key, its optional arguments and its paragraph. The \
            citations of a proposition are those in its text where the manuscript has it, and those of a proposition \
            that is only a citation, or has the claim type reference, and stands in the same sentence: they are \
            asked for the nearest claim before it there, or else for the nearest after it. Whether the passages of the records stand in the full \
            texts is for cite-check check to say.
            works:found, for the article: each cited entry was found; a work that was retracted or withdrawn, and an \
            entry that differs from the work without a decision of the author, are warnings. works:named, for each \
            proposition with the evidence class external: it cites a work, and each work it cites was found. \
            works:agrees, for each proposition that cites a work: `not supported` is an error, whatever the author \
            decided, `partly supported`, `wrong place` and `cannot tell` are warnings, and a citation that is \
            unconfirmed or has no record, or a text that is not found in the manuscript, leaves the proposition not \
            checked. works:outside, for the article: the same for the citations that stand in no proposition, such \
            as those of a caption; one that is not judged is a warning.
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
                .reporting(CheckReport(command: "audit works", inputs: inputs, rules: audit.all),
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
