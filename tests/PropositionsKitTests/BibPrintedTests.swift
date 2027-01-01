import Foundation
import Testing
@testable import PropositionsKit

/// What an entry of a bibliography prints is built only up to a limit, and what goes over it is never taken for
/// read (issue 330; specifications `cite-check` and `cited-works`). No text here is longer than a few megabytes,
/// also where nothing limits it.
struct BibPrintedTests {
    typealias Box = LedgerOrderTests.Box

    /// `s0` to `s18`, one on a line, each but the first the one before it twice.
    static let doubling = (["@string{s0 = {0123456789}}"] + (1...18).map { "@string{s\($0) = s\($0 - 1) # s\($0 - 1)}" }).joined(separator: "\n") + "\n"
    /// A string of 90 kB, and twelve entries that use it.
    static let twelve = "@string{big = {\(String(repeating: "waves and ", count: 9000))}}\n" + (1...12).map { "@misc{x\($0), note = big}\n" }.joined()
    static let all = (1...12).map { "x\($0)" }.joined(separator: ", ")
    static let tooLong: [(String, String, [String])] = {
        let string = "the string s13 at refs.bib:14, which is longer than 100000 bytes", long = "which prints more than 1000000 bytes with what it takes in"
        let uses = "which uses the string s13 at refs.bib:14", bigs = Array(repeating: "big", count: 12).joined(separator: " # ")
        var cases: [(String, String, [String])] = []
        cases.append(("a string it uses", doubling + "@article{tide, journal = s18}\n@article{ebb, journal = s2}\n", [string, "the entry tide at refs.bib:20, " + uses]))
        cases.append(("a string that its parent uses", doubling + "@book{b, title = s13}\n@inbook{tide, crossref = {b}}\n",
                      [string, "the entry b at refs.bib:20, " + uses, "the entry tide at refs.bib:21, which takes in the entry b at refs.bib:20"]))
        cases.append(("the entries it inherits from", twelve + "@inbook{tide, xdata = {\(all)}}\n@inbook{ebb, xdata = {x1, x2}}\n", ["the entry tide at refs.bib:14, " + long]))
        cases.append(("the members of a set", twelve + "@set{tide, entryset = {\(all)}}\n@misc{ebb, crossref = {tide}}\n",
                      ["the entry tide at refs.bib:14, " + long, "the entry ebb at refs.bib:15, " + long]))
        cases.append(("the entry itself", twelve + "@misc{tide, note = \(bigs)}\n", ["the entry tide at refs.bib:14, " + long]))
        return cases
    }()

    static let main = "Tides turn \\cite{tide}.\n\n\\bibliography{refs}\n"

    private static func box(_ bib: String) throws -> Box {
        let box = try Box()
        _ = try box.write(main, to: "main.tex")
        _ = try box.write(bib, to: "refs.bib")
        return box
    }

    // MARK: What is over a limit is named, and no record counts for it

    // spec-example: cite-check / what an entry prints is too long
    // spectra-scenario: cite-check / What an entry prints is too long
    @Test(arguments: tooLong.map(\.0))
    func `An entry that prints more than the limit is not read`(what: String) throws {
        let (_, bib, named) = Self.tooLong.first { $0.0 == what }!
        let box = try Self.box(bib)
        let list = CiteCheckCLI.run(["list", "--tex", "main.tex", "--records"], workingDirectory: box.url)
        #expect(list.stderr == named.map { "[warn] not read: \($0)" } && list.exitCode == 1, "\(what)")
        // It is listed, without a digest. The others have theirs.
        let records = try list.stdout.map { try JSONValue.parse($0) }
        let without = Set(records.filter { $0["entry_sha256"]?.string == "" }.map { $0["key"]!.string! })
        #expect(without == Set(named.filter { $0.hasPrefix("the entry ") }.map { String($0.split(separator: " ")[2]) }), "\(what)")
        #expect(records.filter { $0["key"]?.string == "tide" }.count == 2)

        // No record counts for it, whatever its digest says.
        let good = #""work": "unconfirmed", "reason": "r", "suggestion": "s", "notice": "unconfirmed", "access": "available""#
        let digest = String(repeating: "0", count: 64), paragraph = records.last!["paragraph_sha256"]!.string!
        _ = try box.write(#"{"kind": "entry", "key": "tide", "entry_sha256": "\#(digest)", \#(good)}"# + "\n"
            + #"{"kind": "citation", "key": "tide", "file": "main.tex", "line": 1, "note": "", "claim": "c", "verdict": "unconfirmed", "reason": "r", "suggestion": "s", "entry_sha256": "\#(digest)", "paragraph_sha256": "\#(paragraph)"}"# + "\n", to: "r.jsonl")
        let check = CiteCheckCLI.run(["check", "--tex", "main.tex", "--records", "r.jsonl"], workingDirectory: box.url)
        #expect(CiteCheckNotReadTests.notRead(check) == named && CiteCheckNotReadTests.isStop(check), "\(what)")
        #expect(!check.stdout.contains { $0.hasPrefix("[C7]") })
    }

    // spec-example: cited-works / an entry that is too long to read
    @Test func `What depends on an entry that was not read is not checked`() throws {
        let refs = Self.doubling + "@article{ferry, title = {Ferries}}\n@article{tide, title = {Tides}, journal = s18}\n@article{unused, title = {Unused}}\n"
        let rows = [AuditWorksTests.rows[0], AuditWorksTests.row(2, #"Tides turn twice a day \cite{tide}."#, "L2", AuditWorksTests.external)] + AuditWorksTests.rows[2...]
        let (result, report) = try AuditWorksTests.run(Array(rows), refs: refs)
        let reason = "tide has an entry that was not read, because what it prints is too long"
        #expect(AuditWorksTests.found(report) == ["warning: not read: the string s13 at refs.bib, which is longer than 100000 bytes",
                                                  "warning: not read: the entry tide at refs.bib, which uses the string s13 at refs.bib", "warning: \(reason)"])
        #expect(AuditWorksTests.units(report, "works:named") == ["p1": [], "p2": ["warning: its support lies outside the paper, and the work \(reason)"], "p3": ["-"], "p4": ["-"]])
        #expect(AuditWorksTests.units(report, "works:agrees") == ["p1": [], "p2": ["skipped: the work \(reason)"], "p3": ["skipped: the work \(reason)"], "p4": ["-"]])
        #expect(result.exitCode == 1)
    }

    // MARK: The limits

    private static func texts(_ bib: String, _ limits: BibPrinted.Limits) -> (printed: [String?], notRead: [String]) {
        var printed = BibPrinted(limits: limits), directives: [(type: String, body: Range<Int>, before: Int)] = [], unread: [Int] = []
        let text = Array(bib), entries = AuditCitations.entries(in: text, unread: &unread) { directives.append(($0, $1, $2)) }
        printed.take(text, file: "refs.bib", entries, strings: directives.filter { $0.type == "string" }.map { ($0.body, $0.before) }) { "refs.bib:\($0)" }
        return printed.texts()
    }

    @Test func `A text of as many bytes as the limit is built, and one byte more is not`() {
        let bib = "@string{s = {été}}@misc{a, note = s}", parent = "@misc{b, crossref = {c}}@misc{c, t = 1}"
        func isBuilt(_ bib: String, _ limits: BibPrinted.Limits) -> Bool { Self.texts(bib, limits).printed.allSatisfy { $0 != nil } }
        // The value has the space before it, two braces and five bytes for three characters.
        #expect(isBuilt(bib, .init(string: 8)) && !isBuilt(bib, .init(string: 7)))
        #expect(Self.texts(bib, .init()).printed == ["@misc{a, note = {été}}"])
        let size = "@misc{a, note = {été}}".utf8.count
        #expect(isBuilt(bib, .init(entry: size)) && !isBuilt(bib, .init(entry: size - 1)))
        let both = "@misc{b, crossref = {c}}@misc{c, t = 1}".utf8.count
        #expect(isBuilt(parent, .init(entry: both)) && !isBuilt(parent, .init(entry: both - 1)))
        #expect(Self.texts(parent, .init(entry: both - 1)).printed == [nil, "@misc{c, t = 1}"])
    }

    /// What counts for the limit of all: the value of each string, what each entry prints with the entries it takes
    /// in, and the key of each of those, all once.
    @Test func `Each text counts once`() {
        func counts(_ bib: String, _ size: Int) -> Bool {
            Self.texts(bib, .init(all: size)).notRead.isEmpty && !Self.texts(bib, .init(all: size - 1)).notRead.isEmpty
        }
        // The value has the space before it and two braces.
        #expect(counts("@string{s = {été}}@misc{a, note = {x}}", " {été}".utf8.count + "@misc{a, note = {x}}".utf8.count))
        #expect(counts("@string{s = {waves}}@string{t = s}@misc{a, note = t}", 2 * " {waves}".utf8.count + "@misc{a, note = {waves}}".utf8.count))
        let child = "@misc{b, crossref = {cc}}", parent = "@misc{cc, t = 1}"
        #expect(counts(child + parent, child.utf8.count + 2 * parent.utf8.count + "cc".utf8.count))
        // A parent that is named again, or that the bibliography does not have, is not kept.
        let again = "@misc{b, xdata = {cc, zz, cc,cc}, crossref = {CC}}"
        #expect(counts(again + parent, again.utf8.count + 2 * parent.utf8.count + "cc".utf8.count))
        #expect(Self.texts(again + parent, .init()).printed == [again + " " + parent, parent])
    }

    /// A list of a million names is one parent, and a million that are not there are none.
    @Test func `What an entry names again or what is not there takes no room`() {
        let names = String(repeating: "a,", count: 40_000), none = (0..<15_000).map { "z\($0)" }.joined(separator: ",")
        let bib = "@misc{k, xdata = {\(names)}}\n@misc{l, xdata = {\(none)}}\n@misc{a, t = 1}\n"
        let size = "@misc{k, xdata = {\(names)}}@misc{l, xdata = {\(none)}}".utf8.count + 2 * "@misc{a, t = 1}".utf8.count + 1
        #expect(Self.texts(bib, .init(all: size)).notRead.isEmpty && !Self.texts(bib, .init(all: size - 1)).notRead.isEmpty)
    }

    // MARK: The messages stay short

    @Test func `A name in a message is cut after eighty characters`() {
        let eighty = String(repeating: "é", count: 80)
        #expect(CiteOrder.short(eighty) == eighty && CiteOrder.short(eighty + "é") == eighty + "…" && CiteOrder.short("") == "")
    }

    // spec-example: cite-check / many entries use one string with a long name
    @Test func `One reason is told for a hundred entries, and the rest are counted`() throws {
        let name = String(repeating: "n", count: 20_000), long = String(repeating: "x", count: 100_001)
        func bib(_ count: Int) -> String { "@string{\(name) = {\(long)}}\n@string{c = \(name)}\n" + (1...count).map { "@misc{e\($0), note = c}\n" }.joined() }
        let string = "the string \(String(repeating: "n", count: 80))… at refs.bib:1"
        for (count, last) in [(100, nil), (101, "1 more entry, which uses \(string)"), (150, "50 more entries, each of which uses \(string)")] {
            let box = try Self.box(bib(count))
            let list = CiteCheckCLI.run(["list", "--tex", "main.tex", "--records"], workingDirectory: box.url)
            let named = ["\(string), which is longer than 100000 bytes"] + (1...100).map { "the entry e\($0) at refs.bib:\($0 + 2), which uses \(string)" }
            let expected = (named + [last].compactMap { $0 }).map { "[warn] not read: \($0)" }
            #expect(list.stderr == expected && list.exitCode == 1, "\(count)")
        }
    }

    /// The names of the manuscript: a key, a macro, the file of an `\input`, the arguments of a citation.
    @Test func `Every name of a file is cut in a message`() throws {
        let long = String(repeating: "q", count: 500)
        let box = try Self.box("@misc{\(long), title = {Tides}}\n@misc{tide, title = {Tides}}\n")
        _ = try box.write("\\newcommand{\\\(long)}[1]{\\cite[a]{k#1}\\cite[b]{k#1}}\\input \(long)\n\\cite[\(long)]{tide} \\cite{\(long)} \\cite{x\(long)}\n\\bibliography{refs}\n", to: "main.tex")
        _ = try box.write("", to: "r.jsonl")
        let check = CiteCheckCLI.run(["check", "--tex", "main.tex", "--records", "r.jsonl"], workingDirectory: box.url)
        let messages = check.stdout.filter { $0.hasPrefix("[") }
        #expect(messages.count >= 7 && messages.allSatisfy { $0.count < 300 } && messages.contains { $0.contains("q…") }, "\(messages)")
        let audit = PropositionsCLI.run(["audit", "citations", "--manuscript-root", ".", "--report-format", "json"], workingDirectory: box.url)
        let contexts = audit.stdout.filter { $0.contains("\"context\"") || $0.contains("\"proposed_fix\"") }
        #expect(!contexts.isEmpty && contexts.allSatisfy { $0.count < 400 }, "\(contexts)")
    }

    @Test func `The messages of the works are cut as well`() throws {
        let key = "tide" + String(repeating: "q", count: 500)
        let row = AuditWorksTests.row(2, #"Tides turn twice a day \cite{\#(key)}."#, "L2", AuditWorksTests.external)
        let (result, report) = try AuditWorksTests.run([AuditWorksTests.rows[0], row], refs: "@misc{\(key), title = {Tides}}\n")
        #expect((AuditWorksTests.found(report) + result.stdout + AuditWorksTests.units(report, "works:named").values.joined()).allSatisfy { $0.count < 400 })
    }

    /// Each text is within its own limit, and there are many of them.
    static let many: [(String, String)] = {
        let long = String(repeating: "a", count: 300)
        func each(_ count: Int, _ line: (Int) -> String) -> String { (1...count).map { line($0) + "\n" }.joined() }
        return [
            ("entries that share a parent", each(50) { "@misc{k\($0), crossref = {p}}" } + "@misc{p, note = {\(long)}}\n"),
            ("entries in a chain", each(100) { "@misc{k\($0), crossref = {k\($0 + 1)}}" }),
            ("strings", "@string{a = {\(long)}}\n" + each(50) { "@string{b\($0) = a}" } + "@misc{k, note = {x}}\n"),
        ]
    }()

    @Test(arguments: many)
    func `All texts together have a limit, and over it no entry is read`(what: String, bib: String) {
        let (printed, notRead) = Self.texts(bib, .init(string: 1000, entry: 5000, all: 10_000))
        #expect(!printed.isEmpty && printed.allSatisfy { $0 == nil }, "\(what)")
        #expect(notRead == ["the bibliography refs.bib, whose strings and entries come to more than 10000 bytes together, each with what it takes in"], "\(what)")
        #expect(Self.texts(bib, .init()).notRead.isEmpty)
    }

    // MARK: The same kind of growth elsewhere

    /// The time grows with the length of a file, not with its square.
    @Test(arguments: [
        ("records without an end", "", "@a{", 40_000),
        ("records in parentheses without an end", "", "@a(", 40_000),
        ("comment environments on one line each", "\\begin{comment}x\\end{comment}\n", "", 8000),
        ("text switched off", "\\iffalse x\\fi\n", "", 8000),
    ])
    func `A file with many of one thing is read in one pass`(what: String, tex: String, bib: String, count: Int) throws {
        let tex = String(repeating: tex, count: count), bib = String(repeating: bib, count: count)
        let box = try Self.box(bib + "@misc{tide, title = {Tides}}\n"), main = try box.write(tex + Self.main, to: "main.tex")
        let time = try ContinuousClock().measure {
            let places = try CitationPlaces(main: main)
            _ = CitationSentences(places.manuscript)
            #expect(places.places.count == 1)
        }
        #expect(time < .seconds(10), "\(what): \(time)")
    }

    @Test func `A record after one without an end is read, in braces or in parentheses`() {
        var unread: [Int] = []
        let text = Array("@a{x, t = {1}\n@b{k1, t = {a {b} c}}\n@c{k2, t = \"b\"}\n@d(k3, t = {)})\n@e(k4\n")
        #expect(AuditCitations.entries(in: text, unread: &unread).map(\.key) == ["k1", "k2", "k3"])
        #expect(unread == [0, String(text).distance(from: String(text).startIndex, to: String(text).range(of: "@e")!.lowerBound)])
    }

    /// Also after any number of records without an end.
    @Test func `No record with an end is passed over`() throws {
        let box = try Self.box(String(repeating: "@a(x\n", count: 150) + String(repeating: "@b{y\n", count: 20) + "@misc(tide, title = \"a) tide\", note = {)})\n")
        let list = CiteCheckCLI.run(["list", "--tex", "main.tex", "--records"], workingDirectory: box.url)
        #expect(try list.stdout.map { try JSONValue.parse($0)["key"]?.string } == ["tide", "tide"])
        #expect(list.stderr.count == 101 && list.stderr.last == "[warn] not read: 70 more entries, each of which has no end or no key that can be read")
    }

    /// Every text of up to five of the characters that matter, after either bracket.
    @Test func `The ends found in one pass are those found one by one`() {
        var texts: [[Character]] = [["{"], ["("]], from = 0
        for _ in 0..<5 {
            let last = texts[from...]
            from = texts.count
            texts += last.flatMap { text in Array("{}()\"a").map { text + [$0] } }
        }
        var differing = 0
        for text in texts {
            var ends = AuditCitations.Ends(text)
            for at in text.indices where text[at] == "{" || text[at] == "(" {
                let (a, b) = (ends.record(at: at), AuditCitations.record(text, at: at))
                if a?.range != b?.range || a?.end != b?.end { differing += 1 }
            }
        }
        #expect(differing == 0 && texts.count == 2 * (1 + 6 + 36 + 216 + 1296 + 7776))
    }

    // MARK: An entry without its end or without a key (issue 333)

    static let broken = "@misc{ebb, title = {Ebb}}\n@misc{, title = {No key}}\n@misc{no key, title = {Two words}}\n@misc{tide, title = {Tides}}\n@misc(open, title = {Open}\n"
    static let unread = [2, 3, 5].map { "the entry at refs.bib:\($0), which has no end or no key that can be read" }

    // spec-example: cite-check / an entry without its end or without a key
    // spectra-scenario: cite-check / An entry that cannot be read
    @Test func `An entry without its end or without a key is not read`() throws {
        let box = try Self.box(Self.broken)
        let list = CiteCheckCLI.run(["list", "--tex", "main.tex", "--records"], workingDirectory: box.url)
        #expect(list.stderr == Self.unread.map { "[warn] not read: \($0)" } && list.exitCode == 1)
        let records = try list.stdout.map { try JSONValue.parse($0) }
        #expect(records.map { $0["key"]?.string } == ["ebb", "tide", "tide"])
        #expect(records[1]["entry_sha256"]?.string == CheckReport.digest(Data("@misc{tide, title = {Tides}}".utf8)))
        _ = try box.write(list.stdout.joined(separator: "\n") + "\n", to: "r.jsonl")
        let check = CiteCheckCLI.run(["check", "--tex", "main.tex", "--records", "r.jsonl"], workingDirectory: box.url)
        #expect(CiteCheckNotReadTests.notRead(check) == Self.unread && CiteCheckNotReadTests.isStop(check))
    }

    // spec-example: manuscript-audit / an entry without its end or without a key
    @Test func `The audits name such an entry too`() throws {
        let box = try Self.box(Self.broken)
        let audit = PropositionsCLI.run(["audit", "citations", "--manuscript-root", "."], workingDirectory: box.url)
        #expect(audit.stderr == Self.unread.map { "[warn] not read: \($0)" } && audit.exitCode == 1)
        _ = try box.write("x = 1\n", to: "code/a.py")
        let code = PropositionsCLI.run(["audit", "code", "--manuscript-root", ".", "--code-root", "code"], workingDirectory: box.url)
        #expect(code.stderr == Self.unread.map { "warning: not read: \($0)" })
    }

    // spec-example: cited-works / an entry without its end
    @Test func `An entry without its end is not read for the works`() throws {
        let (result, report) = try AuditWorksTests.run(AuditWorksTests.rows, refs: AuditWorksTests.refs + "@misc{open, title = {Open}\n")
        #expect(AuditWorksTests.found(report) == ["warning: not read: the entry at refs.bib, which has no end or no key that can be read"] && result.exitCode == 1)
    }

    /// A macro that begins an environment is written out for each use.
    @Test func `An environment whose name is longer than any name is not written out`() throws {
        func growth(_ name: String) throws -> Int {
            let box = try Self.box("@misc{tide, title = {Tides}}\n")
            let main = try box.write("\\newcommand{\\be}{\\begin{\(name)}}\n" + String(repeating: "\\be ", count: 10) + Self.main, to: "main.tex")
            let sources = try CitationPlaces(main: main).manuscript.sources
            return EnvironmentNames(sources).expanded(sources[0].code).chars.count - sources[0].code.chars.count
        }
        #expect(try growth("equation") == 10 * ("\\begin{equation}".count - 3))
        #expect(try growth(String(repeating: "x", count: 2000)) == 0)
    }
}
