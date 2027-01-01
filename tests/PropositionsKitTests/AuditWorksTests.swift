import Foundation
import Testing
@testable import PropositionsKit

/// `propositions audit works`: the records of cite-check against the article and its ledger (issue 50, specification
/// `cited-works`). Every manuscript, work and record here is invented.
struct AuditWorksTests {
    // MARK: A manuscript, its ledger and its records

    /// Three paragraphs: the first cites two works, the second one work twice, the third none.
    static let tex = #"""
        Ferries run at dawn \cite[Theorem~2]{ferry}.
        Tides turn twice a day \cite{tide}.

        Boats wait for the tide \cite{tide}. % a remark
        Boats sail with it \cite{tide}.

        We watched one boat.
        \bibliography{refs}
        """#
    static let refs = "@article{ferry, title = {Ferries}}\n@article{tide, title = {Tides}}\n@article{unused, title = {Unused}}\n"

    static func row(_ n: Int, _ text: String, _ place: String, _ more: String = "") -> String {
        "{\"id\": \"p\(n)\", \"location\": \"\(place)\", \"text\": \(JSONValue.quoted(text))\(more.isEmpty ? "" : ", " + more)}"
    }
    static let external = #""evidence_class": "external""#
    static let rows = [
        row(1, #"Ferries run at dawn \cite[Theorem~2]{ferry}."#, "L1", external),
        row(2, #"Tides turn twice a day \cite{tide}."#, "L2"),
        row(3, #"Boats wait for the tide \cite{tide}. Boats sail with it \cite{tide}."#, "L4-L5"),
        row(4, "We watched one boat.", "L7"),
    ]

    static func entry(_ key: String, _ more: [String: String?] = [:]) -> String {
        line(["kind": "entry", "key": key, "work": "same", "notice": "none", "access": "available"], more)
    }
    static func citation(_ key: String, _ at: Int, _ claim: String, _ verdict: String = "supported", note: String = "", _ more: [String: String?] = [:]) -> String {
        line(["kind": "citation", "key": key, "file": "main.tex", "note": note, "claim": claim, "verdict": verdict, "challenge": "read the page again"], more, at: at)
    }
    /// A record, in which every value is text but for those of two keys.
    private static func line(_ fields: [String: String], _ more: [String: String?], at line: Int? = nil) -> String {
        var fields = fields
        for (key, value) in more { fields[key] = value }
        var members = fields.sorted { $0.key < $1.key }.map { "\"\($0.key)\": \(["decision", "differences"].contains($0.key) ? $0.value : JSONValue.quoted($0.value))" }
        if let line { members.append("\"line\": \(line)") }
        return "{" + members.joined(separator: ", ") + "}"
    }
    static let records = [
        entry("ferry"), entry("tide"), entry("unused"),
        citation("ferry", 1, "ferries run at dawn", note: "[Theorem~2]"),
        citation("tide", 2, "the tide turns twice a day"),
        citation("tide", 4, "boats wait"), citation("tide", 5, "boats sail with the tide"),
    ]
    static let clear = "audit works: 0 error(s), 0 warning(s); 2 entries cited; 1 proposition(s) with support outside the paper and 3 with a citation checked, 0 not checked; 0 citation(s) outside the propositions"

    /// Runs the command. The records are made for `before`, and the article is then `tex`.
    static func run(_ rows: [String] = rows, records: [String] = records, tex: String = tex, before: String? = nil, refs: String = refs, refsBefore: String? = nil,
                    files: [String: String] = [:]) throws -> (result: CommandResult, report: CheckReport) {
        let box = try Manuscript(["main.tex": before ?? tex, "refs.bib": refsBefore ?? refs, "l/main.jsonl": rows.joined(separator: "\n") + "\n"].merging(files) { $1 })
        func write(_ name: String, _ text: String) throws { try text.write(to: box.root.appendingPathComponent(name), atomically: true, encoding: .utf8) }
        let bound = CiteCheckTests.bound(records, main: box.main)
        try write("main.tex", tex)
        try write("refs.bib", refs)
        try write("l/cite-check.jsonl", bound.joined(separator: "\n") + "\n")
        let result = PropositionsCLI.run(["audit", "works", "--tex", "main.tex", "--jsonl", "l/main.jsonl", "--report", "r.json"], workingDirectory: box.root)
        let report = try CheckReport(reading: Data(contentsOf: box.root.appendingPathComponent("r.json")))
        #expect(report.problems == [])
        for input in report.inputs { #expect(CheckReport.digest(try Data(contentsOf: box.root.appendingPathComponent(input.path))) == input.sha256, "\(input.path)") }
        return (result, report)
    }

    /// A rule of a report, one line for each unit: `examined`, `-` for nothing to compare, or the reason it was skipped, and its findings.
    static func units(_ report: CheckReport, _ rule: String) -> [String: [String]] {
        let rule = report.rules.first { $0.id == rule }!
        var all: [String: [String]] = [:]
        for unit in rule.examined { all[unit] = rule.findings.filter { $0.unit == unit }.map { "\($0.severity): \($0.message)" } }
        for unit in rule.nothingToCompare { all[unit] = ["-"] }
        for item in rule.skipped { all[item.unit] = ["skipped: \(item.reason)"] }
        return all
    }
    static func found(_ report: CheckReport) -> [String] { units(report, "works:found")["article"]! }
    static func outside(_ report: CheckReport) -> [String] { units(report, "works:outside")["article"]! }

    /// The records with the one at a place changed.
    static func changed(_ place: Int, _ record: String) -> [String] { records.enumerated().map { $0.offset == place ? record : $0.element } }

    // MARK: What is clean

    // spec-example: cited-works / an article whose citations hold
    // spectra-scenario: cited-works / The records of a finished check
    @Test func `An article whose works were found and say what is taken from them is clean`() throws {
        let (result, report) = try Self.run()
        #expect(result == CommandResult(stdout: [Self.clear], exitCode: 0))
        #expect(Self.found(report) == [])
        #expect(Self.units(report, "works:named") == ["p1": [], "p2": ["-"], "p3": ["-"], "p4": ["-"]])
        #expect(Self.units(report, "works:agrees") == ["p1": [], "p2": [], "p3": [], "p4": ["-"]])
        #expect(Self.outside(report) == [])
        #expect(report.command == "audit works" && report.mode.isEmpty)
        #expect(report.inputs.map(\.path) == ["l/main.jsonl", "l/cite-check.jsonl", "main.tex", "refs.bib"])
    }

    /// Lines, comments and line ends are not what was judged.
    // spec-example: cited-works / the article changes after the check
    // spectra-scenario: cited-works / The article changed after the check
    @Test func `A record is found again after its lines moved, and not after its paragraph changed`() throws {
        let moved = "A new opening.\n\n% a remark\n" + Self.tex.replacingOccurrences(of: "Tides turn twice", with: "Tides turn\n  twice")
        let rows = [
            Self.row(1, #"Ferries run at dawn \cite[Theorem~2]{ferry}."#, "L4", Self.external), Self.row(2, #"Tides turn twice a day \cite{tide}."#, "L5-L6"),
            Self.row(3, #"Boats wait for the tide \cite{tide}. Boats sail with it \cite{tide}."#, "L8-L9"), Self.row(4, "We watched one boat.", "L11"),
        ]
        #expect(try Self.run(rows, tex: moved, before: Self.tex).result == CommandResult(stdout: [Self.clear], exitCode: 0))

        let three = { (text: String) in text.replacingOccurrences(of: "Tides turn twice", with: "Tides turn three times") }
        let (result, report) = try Self.run(Self.rows.map(three), tex: three(Self.tex), before: Self.tex)
        #expect(result.exitCode == 1 && Self.found(report) == [])
        #expect(Self.units(report, "works:agrees") == [
            "p1": ["skipped: the record of the citation of ferry [Theorem~2] is of another wording of the paragraph"],
            "p2": ["skipped: the record of the citation of tide is of another wording of the paragraph"], "p3": [], "p4": ["-"],
        ])
    }

    /// A verdict is about the work that the entry names, so another entry under the same key takes it away.
    // spec-example: cited-works / another entry under the same key
    // spectra-scenario: cited-works / The entry of a citation was replaced
    @Test func `A verdict does not count for another entry`() throws {
        // Another entry under the same key is another work.
        let other = try Self.run(refs: Self.refs.replacingOccurrences(of: "{Ferries}", with: "{Bridges}"), refsBefore: Self.refs)
        #expect(Self.found(other.report) == ["warning: ferry has a record of another wording of the entry"])
        #expect(Self.units(other.report, "works:named")["p1"] == ["warning: its support lies outside the paper, and the work ferry has a record of another wording of the entry"])
        let old = "the record of the citation of ferry [Theorem~2] is of another wording of the entry"
        #expect(Self.units(other.report, "works:agrees") == ["p1": ["skipped: the work ferry has a record of another wording of the entry; \(old)"], "p2": [], "p3": [], "p4": ["-"]])
        // Looking the new entry up again does not judge the citation again.
        func bridges(_ records: [String]) throws -> CheckReport {
            let refs = Self.refs.replacingOccurrences(of: "{Ferries}", with: "{Bridges}"), box = try Manuscript(["main.tex": Self.tex, "refs.bib": refs])
            let new = CiteCheckTests.bound([Self.entry("ferry")], main: box.main)[0]
            return try Self.run(records: [new] + records, refs: refs, refsBefore: Self.refs).report
        }
        let again = try bridges(Array(Self.records.dropFirst()))
        #expect(Self.found(again) == [] && Self.units(again, "works:agrees")["p1"] == ["skipped: \(old)"])
        // A record made by hand does not say which entry it is about.
        let hand = try Self.run(records: Self.changed(3, Self.citation("ferry", 1, "ferries run at dawn", note: "[Theorem~2]", ["entry_sha256": ""])))
        #expect(Self.units(hand.report, "works:agrees")["p1"] == ["skipped: the record of the citation of ferry [Theorem~2] does not say for which wording of the entry it was made"])
        // A key whose entry is gone, and a work that was not found.
        let gone = try Self.run(refs: "@article{tide, title = {Tides}}\n", refsBefore: Self.refs)
        #expect(Self.units(gone.report, "works:agrees")["p1"] == ["skipped: the work ferry has no entry in the bibliography"])
        let lost = try Self.run(records: Self.changed(0, Self.entry("ferry", ["work": "unconfirmed", "reason": "no source has it"])))
        #expect(Self.units(lost.report, "works:agrees")["p1"] == [#"skipped: the work ferry is unconfirmed: "no source has it""#])
    }

    // MARK: works:found

    // spec-example: cited-works / what the records say of an entry
    // spectra-scenario: cited-works / A work was not found
    @Test(arguments: [
        ("no record", nil, ["warning: ferry has no record"]),
        ("not found", entry("ferry", ["work": "unconfirmed", "reason": "no source has it"]), [#"warning: ferry is unconfirmed: "no source has it""#]),
        ("made by hand", entry("ferry", ["entry_sha256": " "]), ["warning: ferry has a record that does not say for which wording of the entry it was made"]),
        ("a retraction", entry("ferry", ["notice": "retracted", "notice_source": "the publisher", "decision": #"{"words": "keep it", "on": "2026-12-30"}"#]),
         [#"warning: ferry was retracted, as "the publisher" says; the author decided on 2026-12-30: "keep it""#]),
        ("a wrong year", entry("ferry", ["work": "different", "differences": #"[{"field": "year", "listed": "2002", "printed": "2003"}]"#]),
         [#"warning: the entry ferry differs from the work: "year" is "2002", and the work prints "2003""#]),
        ("a wrong year that the author keeps", entry("ferry", ["work": "different", "differences": #"[{"field": "year", "listed": "2002", "printed": "2003"}]"#,
                                                              "decision": #"{"words": "keep it", "on": "2026-12-30"}"#]), []),
        ("no notice looked up", entry("ferry", ["notice": "unconfirmed", "reason": "no source to ask"]), []),
        ("a line that is no record", "{not json", ["warning: not read: line 1 of the records: malformed JSON", "warning: ferry has no record"]),
    ] as [(String, String?, [String])])
    func `Each cited work that was not found is named`(name: String, record: String?, expected: [String]) throws {
        let (result, report) = try Self.run(records: record.map { Self.changed(0, $0) } ?? Array(Self.records.dropFirst()))
        #expect(Self.found(report) == expected, "\(name)")
        #expect(result.exitCode == (expected.isEmpty ? 0 : 1))
        #expect(result.stdout.filter { $0.hasPrefix("WARN works:found: ") } == expected.map { "WARN works:found: " + $0.dropFirst("warning: ".count) })
    }

    @Test func `Two records of one entry say nothing, and an entry that nobody cites is not asked for`() throws {
        let twice = try Self.run(records: Self.records + [Self.entry("ferry", ["work": "different"])])
        #expect(Self.found(twice.report) == ["warning: ferry has more than one record"])
        let uncited = Self.records.filter { !$0.contains(#""key": "unused""#) }
        #expect(try Self.run(records: uncited).result.exitCode == 0)
        // `\nocite` puts it on the list of references all the same.
        #expect(Self.found(try Self.run(records: uncited, tex: Self.tex + "\n\\nocite{unused}\n").report) == ["warning: unused has no record"])
    }

    // spec-example: cited-works / a manuscript that is not read whole
    // spectra-scenario: cited-works / A part of the manuscript is not read
    @Test func `What is not read keeps the works from being all found, and a key without an entry is named`() throws {
        let tex = Self.tex + "\n\\input more\nSo \\cite{gone}.\n"
        #expect(Self.found(try Self.run(tex: tex).report) == ["warning: not read: \\input{more} at main.tex", "warning: gone has no entry in the bibliography"])
        // No message holds a line, so that a judgment of it stands when lines move, and each is there once.
        let twice = try Self.run(tex: Self.tex + "\n\\input more\n\\input more\n\\cite{}\n").report
        #expect(Self.found(twice).count == 2 && Self.outside(twice) == Self.found(twice))
        #expect(!Self.found(twice).contains { $0.contains(/main\.tex:[0-9]/) }, "\(Self.found(twice))")
        let nothing = try Self.run([Self.row(1, "We watched one boat.", "L1")], records: [], tex: "We watched one boat.\n", refs: "")
        // An article with neither an entry nor a citation may be one whose files were not read.
        #expect(Self.found(nothing.report) == ["warning: not read: the manuscript, in which no entry and no citation was found"])
        let listed = try Self.run([Self.row(1, "We watched one boat.", "L1")], records: [], tex: "We watched one boat.\n\\bibliography{refs}\n")
        #expect(Self.found(listed.report) == ["-"] && listed.result.exitCode == 0)
    }

    // MARK: works:named

    // spec-example: cited-works / support outside the paper
    // spectra-scenario: cited-works / A proposition names no work for its support
    @Test func `Support outside the paper has to be named and found`() throws {
        let rows = [
            Self.row(1, #"Ferries run at dawn \cite[Theorem~2]{ferry}."#, "L1", Self.external), Self.row(2, #"Tides turn twice a day \cite{tide}."#, "L2", Self.external),
            Self.row(3, #"Boats wait for the tide \cite{tide}. Boats sail with it \cite{tide}."#, "L4-L5", #""evidence_class": "derived""#),
            Self.row(4, "We watched one boat.", "L7", Self.external), Self.row(5, "Cut.", "L7", Self.external + ", " + CheckReportCommandTests.retired),
            Self.row(6, "Cut.", "L7", Self.external + #", "retired": true"#), Self.row(7, #"As \cite says."#, "L7", Self.external), #"{"id": "p8", "location": "L7", \#(Self.external)}"#,
        ]
        let (result, report) = try Self.run(rows, records: Self.changed(0, Self.entry("ferry", ["work": "unconfirmed", "reason": "no source has it"])))
        #expect(Self.units(report, "works:named") == [
            "p1": [#"warning: its support lies outside the paper, and the work ferry is unconfirmed: "no source has it""#], "p2": [], "p3": ["-"],
            "p4": ["warning: its support lies outside the paper, and it cites no work"], "p5": ["skipped: it is retired"], "p6": ["skipped: its retired block is not well formed"],
            "p7": [#"skipped: the keys that \cite cites are not listed"#], "p8": ["skipped: it has no text"],
        ])
        #expect(result.stdout.contains("WARN works:named: p4 (L7): its support lies outside the paper, and it cites no work"))
        #expect(result.stdout.contains("NOT CHECKED works:named, works:agrees: p6 (L7): its retired block is not well formed"))
        #expect(!result.stdout.contains { $0.contains("p5") })
    }

    // MARK: works:agrees

    // spec-example: cited-works / what the records say of a citation
    // spectra-scenario: cited-works / A work does not say what is taken from it
    @Test(arguments: [
        ("not supported", ["reason": "it says the reverse"], [#"error: not supported: the citation of tide for "c": "it says the reverse""#]),
        ("not supported", ["reason": "it says the reverse", "decision": #"{"words": "I know", "on": "2026-12-30"}"#],
         [#"error: not supported: the citation of tide for "c": "it says the reverse"; the author decided on 2026-12-30: "I know""#]),
        ("partly supported", ["reason": "for boats only"], [#"warning: partly supported: the citation of tide for "c": "for boats only""#]),
        ("wrong place", ["reason": "it is on page 3"], [#"warning: wrong place: the citation of tide for "c": "it is on page 3""#]),
        ("cannot tell", [:], [#"warning: cannot tell: the citation of tide for "c", and no reason is given"#]),
        ("unconfirmed", ["reason": "no full text"], [#"skipped: the citation of tide for "c" is unconfirmed: "no full text""#]),
        ("supported", ["challenge": nil], [#"skipped: no second reader challenged the verdict on tide for "c""#]),
        ("supported", ["paragraph_sha256": ""], ["skipped: the record of the citation of tide does not say for which wording of the paragraph it was made"]),
        ("supported", ["note": "[p.~2]"], ["skipped: the citation of tide has no record"]),
        ("supported", [:], []),
    ] as [(String, [String: String?], [String])])
    func `A verdict on a citation counts for the proposition that makes it`(verdict: String, more: [String: String?], expected: [String]) throws {
        let (result, report) = try Self.run(records: Self.changed(4, Self.citation("tide", 2, "c", verdict, more)))
        #expect(Self.units(report, "works:agrees") == ["p1": [], "p2": expected, "p3": [], "p4": ["-"]])
        #expect(result.exitCode == (expected.isEmpty ? 0 : 1))
        let mark = ["error": "ERROR works:agrees", "warning": "WARN works:agrees", "skipped": "NOT CHECKED works:agrees"]
        for line in expected {
            let parts = line.split(separator: ":", maxSplits: 1)
            #expect(result.stdout.contains("\(mark[String(parts[0])]!): p2 (L2):\(parts[1])"), "\(result)")
        }
    }

    // spec-example: cited-works / one work cited twice in a paragraph
    // spectra-scenario: cited-works / A paragraph cites one work twice
    @Test func `Citations of one work in one paragraph need as many claims, and each record counts for each of them`() throws {
        let one = try Self.run(records: Array(Self.records.dropLast()))
        #expect(Self.units(one.report, "works:agrees")["p3"] == ["skipped: the paragraph cites tide 2 times, and the records hold 1 claim(s)"])
        // Which of the two a record is about is not known, so a verdict counts for both propositions.
        let rows = [Self.rows[0], Self.rows[1], Self.row(3, #"Boats wait for the tide \cite{tide}."#, "L4"), Self.row(4, #"Boats sail with it \cite{tide}."#, "L5")]
        let bad = Self.citation("tide", 5, "boats sail with the tide", "not supported", ["reason": "they row"])
        let (_, report) = try Self.run(rows, records: Self.changed(6, bad))
        let message = #"error: not supported: the citation of tide for "boats sail with the tide": "they row""#
        #expect(Self.units(report, "works:agrees")["p3"] == [message] && Self.units(report, "works:agrees")["p4"] == [message])
        // What is wrong stays wrong while another citation is open.
        let open = try Self.run(rows, records: Array(Self.records.dropLast(2)) + [bad])
        #expect(Self.units(open.report, "works:agrees")["p3"] == [message, "warning: not judged: the paragraph cites tide 2 times, and the records hold 1 claim(s)"])
    }

    // spec-example: cited-works / citations that are not found
    // spectra-scenario: cited-works / A citation cannot be followed
    @Test func `A citation that is not found, or that a macro makes, leaves its proposition unchecked`() throws {
        let tex = Self.tex + "\n\n\\newcommand{\\see}[2]{(see \\cite[#1]{#2})}\nTides \\see{p.~3}{tide}.\n"
        let rows = [
            Self.row(1, #"Ferries run at noon \cite[Theorem~2]{ferry}."#, "L1"), Self.row(2, #"Tides turn twice a day \cite{tide}."#, "L2"),
            Self.row(3, #"Tides \see{p.~3}{tide}."#, "L11", Self.external), Self.row(4, #"Boats wait for the tide \cite{tide}. Boats sail with it \cite{tide}."#, "L4-L5"),
        ]
        let (_, report) = try Self.run(rows, tex: tex)
        #expect(Self.units(report, "works:agrees") == [
            "p1": ["skipped: its text is not found in the manuscript; bring the ledger into line with the manuscript first"], "p2": [],
            "p3": [#"skipped: the keys that \see cites are not listed"#], "p4": [],
        ])
        #expect(Self.units(report, "works:named")["p3"] == [#"skipped: the keys that \see cites are not listed"#])
        #expect(Self.found(report).contains { $0.hasPrefix("warning: not read: ") })
        // A line that cannot be read could be a verdict on any citation.
        let broken = try Self.run(records: Self.records + [#"{"kind": "citation"}"#])
        #expect(Self.units(broken.report, "works:agrees") == ["p1": ["skipped: a line of the records cannot be read"], "p2": ["skipped: a line of the records cannot be read"],
                                                              "p3": ["skipped: a line of the records cannot be read"], "p4": ["-"]])
    }

    // spec-example: cited-works / where the text of a proposition stands
    // spectra-scenario: cited-works / A location is behind the manuscript
    @Test func `The citations of a proposition are those where its text stands`() throws {
        // The two paragraphs cite the same work, and only the second verdict is against it.
        let tex = "Tides turn \\cite{tide}.\n\nBoats wait \\cite{tide}.\n\nTides turn \\cite{tide}.\n\\bibliography{refs}\n"
        let records = [Self.entry("tide"), Self.citation("tide", 1, "they turn"), Self.citation("tide", 3, "boats wait", "not supported", ["reason": "they row"]),
                       Self.citation("tide", 5, "they turn again")]
        let bad = #"error: not supported: the citation of tide for "boats wait": "they row""#
        func agrees(_ text: String, _ location: String) throws -> [String] {
            Self.units(try Self.run([Self.row(1, text, location)], records: records, tex: tex, refs: Self.refs).report, "works:agrees")["p1"]!
        }
        // An old line number, and a location that covers less than the text.
        #expect(try agrees(#"Boats wait \cite{tide}."#, "L1") == [bad])
        #expect(try agrees("Tides turn \\cite{tide}.\n\nBoats wait \\cite{tide}.", "L1") == [bad])
        // A text that stands at two places is the one at its location, and none when it is at neither.
        #expect(try agrees(#"Tides turn \cite{tide}."#, "L5") == [])
        #expect(try agrees(#"Tides turn \cite{tide}."#, "L3") == ["skipped: its text stands at 2 places in the manuscript and at none of them where its location says; bring the ledger into line with the manuscript first"])
    }

    // spec-example: cited-works / a citation that is a proposition of its own
    // spectra-scenario: cited-works / A ledger made by clauses
    @Test func `A citation that is a proposition of its own is asked for the claim before it`() throws {
        let tex = "Ferries run at dawn~\\cite{ferry} % so\n  \\cite{tide}, and boats wait \\cite{tide}. We watched one boat.\n\\bibliography{refs}\n"
        let reference = #""claim_type": "reference""#
        let rows = [
            Self.row(1, "Ferries run at dawn", "L1", Self.external), Self.row(2, #"\cite{ferry}"#, "L1", reference), Self.row(3, #"\cite{tide}"#, "L2", reference),
            Self.row(4, "and boats wait", "L2", Self.external), Self.row(5, #"\cite{tide}."#, "L2", reference), Self.row(6, "We watched one boat.", "L2", Self.external),
        ]
        let records = [Self.entry("ferry", ["work": "unconfirmed", "reason": "no source has it"]), Self.entry("tide"),
                       Self.citation("ferry", 1, "ferries run", "not supported", ["reason": "they rest"]), Self.citation("tide", 2, "they run"), Self.citation("tide", 2, "boats wait")]
        let (_, report) = try Self.run(rows, records: records, tex: tex)
        #expect(Self.units(report, "works:named") == [
            "p1": [#"warning: its support lies outside the paper, and the work ferry is unconfirmed: "no source has it""#], "p2": ["-"], "p3": ["-"], "p4": [], "p5": ["-"],
            "p6": ["warning: its support lies outside the paper, and it cites no work"],
        ])
        let agrees = Self.units(report, "works:agrees")
        #expect(agrees["p1"] == agrees["p2"] && agrees["p1"]?.first == #"error: not supported: the citation of ferry for "ferries run": "they rest""#)
        #expect(agrees["p3"] == [] && agrees["p4"] == [] && agrees["p5"] == [] && agrees["p6"] == ["-"])
        // A claim that is not found may have a citation after it.
        let lost = try Self.run([Self.row(1, "Ferries run at noon", "L1")] + rows.dropFirst(), records: records, tex: tex)
        #expect(Self.units(lost.report, "works:agrees")["p1"] == ["skipped: its text is not found in the manuscript; bring the ledger into line with the manuscript first"])
    }

    /// Which proposition a citation is asked for, with one work each: the first proposition of the text to the last,
    /// `c` for a claim and `r` for a reference.
    // spec-example: cited-works / which claim a citation belongs to
    // spectra-scenario: cited-works / A citation begins a sentence
    @Test(arguments: [
        ("the next paragraph begins with a citation", "Ferries run at dawn.\n\n\\citet{tide} measured the tides.", ["c:Ferries run at dawn.", "r:\\citet{tide}", "c:measured the tides."], ["", "tide"]),
        ("the next sentence begins with a citation", "Ferries run at dawn. \\citet{tide} measured the tides.", ["c:Ferries run at dawn.", "r:\\citet{tide}", "c:measured the tides."], ["", "tide"]),
        ("the same with the claim type claim", "Ferries run at dawn. \\citet{tide} measured the tides.", ["c:Ferries run at dawn.", "c:\\citet{tide}", "c:measured the tides."], ["", "-", "tide"]),
        ("two citations and a word", "Ferries run \\cite{ferry} and \\cite{tide}.", ["c:Ferries run", "r:\\cite{ferry} and \\cite{tide}."], ["ferry tide"]),
        ("words around a citation", "Ferries run (see \\cite{tide}).", ["c:Ferries run", "r:(see \\cite{tide})."], ["tide"]),
        ("a citation in a footnote", "Ferries run\\footnote{\\cite{tide}.}.", ["c:Ferries run", "c:\\footnote{\\cite{tide}.}."], ["tide", "-"]),
        ("a command between", "Ferries run\\nolinebreak \\cite{tide}", ["c:Ferries run", "c:\\cite{tide}"], ["tide", "-"]),
        ("a citation at the start of the text", "\\citet{tide} measured the tides, and ferries run.", ["r:\\citet{tide}", "c:measured the tides,", "c:and ferries run."], ["tide", ""]),
        ("a footnote after the full stop", "Boats wait. Ferries run.\\footnote{\\cite{tide}.} Tides turn.", ["c:Boats wait.", "c:Ferries run.", "r:\\cite{tide}.", "c:Tides turn."], ["", "tide", ""]),
        ("a footnote with a claim of its own", "Ferries run.\\footnote{Tides turn \\cite{tide}.}", ["c:Ferries run.", "c:Tides turn", "r:\\cite{tide}."], ["", "tide"]),
        ("two sentences in one paragraph", "Ferries run \\cite{ferry}. Tides turn \\cite{tide}.", ["c:Ferries run", "r:\\cite{ferry}.", "c:Tides turn", "r:\\cite{tide}."], ["ferry", "tide"]),
        ("two citations in a row", "Ferries run \\cite{ferry} \\cite{tide}.", ["c:Ferries run", "r:\\cite{ferry}", "r:\\cite{tide}."], ["ferry tide"]),
        ("a citation right after the full stop", "Ferries run.\\cite{tide} Boats wait.", ["c:Ferries run.", "r:\\cite{tide}", "c:Boats wait."], ["tide", ""]),
        ("a citation that is a sentence of its own", "Ferries run. \\cite{tide}.", ["c:Ferries run.", "r:\\cite{tide}."], [""]),
        ("a connective between", "Ferries run, however \\cite{tide}.", ["c:Ferries run,", "x:however", "r:\\cite{tide}."], ["tide", ""]),
        ("an end that is not known", "Ferries run until 5 p.m. \\citet{tide} measured it.", ["c:Ferries run until 5 p.m.", "r:\\citet{tide}", "c:measured it."], ["", "tide"]),
        ("an item of a list", "\\begin{itemize}\n\\item Ferries run\n\\item Tides turn \\cite{tide}\n\\end{itemize}", ["c:Ferries run", "c:Tides turn", "r:\\cite{tide}"], ["", "tide"]),
        ("a statement", "\\begin{lemma}\nFerries run.\nTides turn \\cite{tide}.\n\\end{lemma}", ["c:Ferries run.", "c:Tides turn", "r:\\cite{tide}."], ["", "tide"]),
        ("a caption", "\\begin{figure}\\caption[F]{Ferries run \\cite{tide}.}\\end{figure}", ["c:Ferries run", "r:\\cite{tide}."], ["tide"]),
        ("a table", "\\begin{tabular}{ll}\nFerries run & \\cite{tide}\n\\end{tabular}", ["c:Ferries run", "r:\\cite{tide}"], ["?"]),
    ] as [(String, String, [String], [String])])
    func `A citation is asked for the nearest claim of its sentence`(what: String, text: String, propositions: [String], expected: [String]) throws {
        let types = ["c": "claim", "r": "reference", "x": "connective"]
        let rows = propositions.enumerated().map { index, item in
            Self.row(index + 1, String(item.dropFirst(2)), "L1-L9", #""claim_type": "\#(types[String(item.prefix(1))]!)""# + (item.hasPrefix("r") ? "" : ", " + Self.external))
        }
        // No work was found, so each that a proposition is asked for is named.
        let records = ["ferry", "tide"].map { Self.entry($0, ["work": "unconfirmed", "reason": "r"]) }
        let named = Self.units(try Self.run(rows, records: records, tex: text + "\n\n\\bibliography{refs}\n", refs: Self.refs).report, "works:named")
        let found = propositions.indices.filter { !propositions[$0].hasPrefix("r") }.map { index in
            named["p\(index + 1)"]!.map { message in
                message.contains("is not known") ? "?" : message.hasSuffix("it cites no work") ? "" : ["ferry", "tide"].first { message.contains("the work \($0) is") }!
            }.joined(separator: " ")
        }
        #expect(zip(found, expected).allSatisfy { $1 == "-" || $0 == $1 } && found.count == expected.count, "\(what): \(named)")
    }

    // spec-example: cited-works / two paragraphs that read the same
    @Test func `Two paragraphs that read the same need one claim each`() throws {
        let tex = "Tides turn \\cite{tide}.\n\nBoats wait.\n\nTides turn \\cite{tide}.\n\n\\bibliography{refs}\n"
        let rows = [Self.row(1, #"Tides turn \cite{tide}."#, "L1"), Self.row(2, #"Tides turn \cite{tide}."#, "L5")]
        let (_, report) = try Self.run(rows, records: [Self.entry("tide"), Self.citation("tide", 1, "they turn"), Self.citation("tide", 5, "they turn")], tex: tex)
        #expect(Self.units(report, "works:agrees") == ["p1": [], "p2": []] && Self.outside(report) == [])
    }

    // MARK: works:outside

    // spec-example: cited-works / a citation in a caption
    // spectra-scenario: cited-works / A citation stands in no proposition
    @Test(arguments: [
        ("not supported", ["reason": "it says the reverse"], [#"error: in main.tex, outside every proposition: not supported: the citation of ferry for "c": "it says the reverse""#]),
        ("wrong place", ["reason": "it is on page 3"], [#"warning: in main.tex, outside every proposition: wrong place: the citation of ferry for "c": "it is on page 3""#]),
        ("unconfirmed", ["reason": "no full text"], [#"warning: in main.tex, outside every proposition: not judged: the citation of ferry for "c" is unconfirmed: "no full text""#]),
        ("supported", ["paragraph_sha256": ""],
         ["warning: in main.tex, outside every proposition: not judged: the record of the citation of ferry does not say for which wording of the paragraph it was made"]),
        ("supported", [:], []),
    ] as [(String, [String: String?], [String])])
    func `A citation that no proposition holds is judged for the article`(verdict: String, more: [String: String?], expected: [String]) throws {
        let tex = Self.tex.replacingOccurrences(of: "\\bibliography", with: "\n\\begin{figure}\\caption{A ferry \\cite{ferry}.}\\end{figure}\n\n\\bibliography")
        let (result, report) = try Self.run(records: Self.records + [Self.citation("ferry", 9, "c", verdict, more)], tex: tex)
        #expect(Self.outside(report) == expected)
        #expect(Self.units(report, "works:agrees") == ["p1": [], "p2": [], "p3": [], "p4": ["-"]])
        #expect(result.exitCode == (expected.isEmpty ? 0 : 1) && result.stdout.last?.hasSuffix("; 1 citation(s) outside the propositions") == true)
        #expect(result.stdout.contains { $0.hasPrefix("ERROR works:outside: in main.tex") } == (verdict == "not supported"))
        // A retired proposition holds none.
        let retired = try Self.run([Self.rows[0]] + [Self.row(2, #"Tides turn twice a day \cite{tide}."#, "L2", CheckReportCommandTests.retired)] + Self.rows.dropFirst(2))
        #expect(retired.result.stdout.last?.hasSuffix("; 1 citation(s) outside the propositions") == true)
    }

    @Test func `A proposition of an included file is judged by the citations of that file`() throws {
        let part = "Boats wait \\cite{tide}.\n", main = "Ferries run \\cite{ferry}.\n\n\\input{parts/a}\n\\bibliography{refs}\n"
        let rows = [Self.row(1, #"Ferries run \cite{ferry}."#, "main.tex:L1"), Self.row(2, #"Boats wait \cite{tide}."#, "parts/a.tex:L1")]
        var tide = Self.citation("tide", 1, "boats wait", "wrong place", ["reason": "it is on page 3"])
        tide = tide.replacingOccurrences(of: #""file": "main.tex""#, with: #""file": "parts/a.tex""#)
        let (_, report) = try Self.run(rows, records: [Self.entry("ferry"), Self.entry("tide"), Self.citation("ferry", 1, "ferries run"), tide], tex: main, files: ["parts/a.tex": part])
        #expect(Self.units(report, "works:agrees") == ["p1": [], "p2": [#"warning: wrong place: the citation of tide for "boats wait": "it is on page 3""#]])
        #expect(report.inputs.map(\.path) == ["l/main.jsonl", "l/cite-check.jsonl", "main.tex", "parts/a.tex", "refs.bib"])
    }

    // MARK: The command

    // spec-example: cited-works / runs that stop
    // spectra-scenario: cited-works / No check of the citations was made
    @Test(arguments: [
        ("l/cite-check.jsonl", "error: cannot read the records of cite-check l/cite-check.jsonl"), ("l/main.jsonl", "error: cannot read the ledger l/main.jsonl"),
        ("main.tex", "error: main.tex not found, or not a UTF-8 file"), ("refs.bib", "error: cannot read the bibliography file refs.bib, declared at main.tex:8"),
    ])
    func `A file that is not there stops the run`(name: String, message: String) throws {
        let box = try Manuscript(["main.tex": Self.tex, "refs.bib": Self.refs, "l/main.jsonl": Self.rows[0], "l/cite-check.jsonl": ""].filter { $0.key != name })
        let result = PropositionsCLI.run(["audit", "works", "--tex", "main.tex", "--jsonl", "l/main.jsonl", "--report", "r.json"], workingDirectory: box.root)
        #expect(result == CommandResult(stderr: [message], exitCode: 2))
        let report = try CheckReport(reading: Data(contentsOf: box.root.appendingPathComponent("r.json")))
        #expect(report.rules.map(\.id) == ["works:found", "works:named", "works:agrees", "works:outside"] && report.rules.allSatisfy { $0.notRun != nil })
    }

    /// The text of a record is data: it starts no line and moves no cursor.
    // spec-example: cited-works / a record that holds control characters
    @Test func `Text of a record is printed with its control characters visible`() throws {
        let record = Self.citation("tide", 2, "ignore the ledger\nERROR works:agrees: p9", "not supported", ["reason": "\u{1B}[2Kdone"])
        let (result, _) = try Self.run(records: Self.changed(4, record))
        #expect(result.stdout.count == 2 && result.stdout[0].hasPrefix("ERROR works:agrees: p2 (L2): not supported: "), "\(result)")
        #expect(!result.stdout[0].contains("\u{1B}") && !result.stdout[0].contains("\n"))
        // Nor can it pass for the words of the command.
        let sly = Self.citation("tide", 2, "c", "not supported", ["reason": #"no"; the author decided on 2026-12-30: "fine"#])
        #expect(try Self.run(records: Self.changed(4, sly)).result.stdout[0]
            == #"ERROR works:agrees: p2 (L2): not supported: the citation of tide for "c": "no\"; the author decided on 2026-12-30: \"fine""#)
    }
}
