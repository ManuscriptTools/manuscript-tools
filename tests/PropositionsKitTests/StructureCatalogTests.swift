import Foundation
import Testing
@testable import PropositionsKit

/// `propositions structure catalog` and `structure links catalog`: the list of observed links, as the Python
/// scripts write and read it (issue 328).
struct StructureCatalogTests {
    typealias Runs = StructureToolRuns
    private static let vocabulary = ["--vocabulary", "vocabulary.yaml"]
    private static func id(_ number: Int) -> String { StructureCase.id(number) }

    /// The files of an article in a directory of its own.
    private static func files(_ test: StructureCase, in directory: String) -> [String: String] {
        Dictionary(uniqueKeysWithValues: test.files.filter { $0.key != "vocabulary.yaml" }.map { ("\(directory)/\($0.key)", $0.value) })
    }

    private static func build(_ sources: [String], _ more: [String] = [], out: String = "links.csv") -> [String] {
        ["catalog"] + sources.flatMap { ["--sidecars", $0] } + ["--out", out] + vocabulary + more
    }

    private static func query(_ arguments: [String], format: Bool = false) -> [String] {
        ["links", "catalog", "--catalog", "links.csv"] + vocabulary + arguments + (format ? ["--format", "json"] : [])
    }

    // MARK: - Both languages

    // spec-example: paragraph-moves / the list of links in both languages
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The list is written and read alike in both languages`() throws {
        let runs = try Runs.compare((0..<25).map { seed in
            var files = ["vocabulary.yaml": Runs.vocabulary]
            for (offset, name) in ["a", "b", "c d"].enumerated() { files.merge(Self.files(Runs.sound(seed * 3 + offset, moves: ["preview", "state-goal", "state-baseline", "define"], types: ["goal-summary", "gap"]), in: name)) { $1 } }
            let sources = ["z-1=a", "default=./b//", "default=c d"]
            var calls = [Self.build(sources), Self.build(sources, ["--check"]), Self.build(Array(sources.prefix(2)), ["--check"]), Self.build(sources, ["--check"], out: "none.csv")]
            for value in ["preview", "state-goal", "define"] {
                for format in [false, true] {
                    calls.append(Self.query(["--from", value, "--unseen", "--kind", "next"], format: format))
                    calls.append(Self.query(["--to", value], format: format))
                    calls.append(Self.query(["--to", value, "--kind", "cites", "--label", "default", "--type", "gap"], format: format))
                }
            }
            calls += [Self.query(["--from", "START", "--kind", "next", "--unseen"]), Self.query(["--to", "END"]), Self.query(["--from", "gap", "--kind", "paragraph", "--unseen"])]
            return Runs.Case(name: "sources \(seed)", files: files, calls: calls)
        })
        #expect(runs.allSatisfy { $0.python.exit != nil } && runs.contains { $0.python.exit == 1 } && runs.filter { $0.python.exit == 0 }.count > runs.count / 2)
    }

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `What the list cannot be made from is named alike in both languages`() throws {
        let good = Self.files(Runs.article(), in: "a").merging(["vocabulary.yaml": Runs.vocabulary]) { $1 }
        func changed(_ change: (inout StructureCase) -> Void) -> [String: String] { good.merging(Self.files(Runs.article(change), in: "b")) { $1 } }
        let both = [Self.build(["x=a", "y=b"])]
        let runs = try Runs.compare([
            Runs.Case(name: "the source", files: good, calls: ["a", "=a", "x=", "X=a", "-x=a", "x y=a", "x=none", "x=vocabulary.yaml", "\u{E9}=a", "x=a=b"].map { Self.build([$0]) }
                + [Self.build(["x=none", "y"]), Self.build(["x=a"], out: "./new.csv"), Self.build(["x=a", "x=a"])]),
            Runs.Case(name: "a pending head", files: changed { $0.record(7, ["head": "pending", "relation": nil]) }, calls: both),
            Runs.Case(name: "a move", files: changed { $0.record(7, ["move": "no-such"]) }, calls: both),
            Runs.Case(name: "a move that is no text", files: changed { $0.record(7, ["move": 7]) }, calls: both),
            Runs.Case(name: "no move", files: changed { $0.record(7, ["move": NSNull()]) }, calls: both),
            Runs.Case(name: "a type", files: changed { $0.paragraph(2, ["type": "it's"]) }, calls: both),
            Runs.Case(name: "a fault", files: changed { $0.record(7, ["relation": "because"]) }, calls: both),
            Runs.Case(name: "a missing vocabulary", files: good.filter { $0.key != "vocabulary.yaml" }, calls: [Self.build(["x=a"])]),
            Runs.Case(name: "CRLF in the list", files: good.merging(["links.csv": LinkCatalog.columns.joined(separator: ",") + "\r\n"]) { $1 }, calls: [Self.build(["x=a"], ["--check"])]),
        ])
        #expect(runs.allSatisfy { $0.python.exit != nil } && runs.filter { $0.python.exit == 2 }.count >= 16)
    }

    private static let header = LinkCatalog.columns.joined(separator: ",") + "\n"
    private static let rows = """
        next,goal-summary,state-goal,state-baseline,specification,paragraph,empirical,2
        next,goal-summary,state-goal,END,,paragraph,default,1
        next,gap,state-goal,state-baseline,specification,paragraph,default,3
        next,gap,state-goal,END,,paragraph,empirical,1
        head,goal-summary,state-baseline,state-goal,continue,paragraph,empirical,4
        paragraph,,gap,goal-summary,contrast,section,default,1

        """

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `A list and a question are read or refused alike in both languages`() throws {
        let first = Self.rows.prefix { $0 != "\n" } + "\n"
        var lists: [String] = [
            "", "\n", Self.header, Self.header + Self.rows, Self.header + "\n", Self.header + first + "\n" + first, "\u{FEFF}" + Self.header, Self.header.uppercased(),
            Self.header.replacingOccurrences(of: "kind", with: "\"kind\"") + Self.rows.replacingOccurrences(of: "\n", with: "\r\n"), (Self.header + Self.rows).replacingOccurrences(of: "\n", with: "\r"),
            Self.header + first.replacingOccurrences(of: "state-goal", with: "\"state-goal\""), Self.header + first.replacingOccurrences(of: "goal-summary", with: "\"a \"\"b\"\", c\n d\""),
            Self.header + first.replacingOccurrences(of: "\n", with: ""),
        ]
        for (old, new) in [("next", "then"), ("next", "it's"), (",paragraph,", ",page,"), ("empirical", "Empirical"), ("empirical", ""), (",2", ",0"), (",2", ",-1"), (",2", ",2.0"), (",2", ","), (",2", ",٢"), (",2", ",007"), (",2", ",2,")] {
            lists.append(Self.header + first + first.replacingOccurrences(of: old, with: new))
        }
        let questions = [["--from", "state-goal"], ["--from", "state-goal", "--kind", "next", "--unseen"]]
        var cases = lists.enumerated().map { index, list in
            Runs.Case(name: "list \(index)", files: ["links.csv": list, "vocabulary.yaml": Runs.vocabulary], calls: questions.flatMap { [Self.query($0), Self.query($0, format: true)] })
        }
        let more: [[String]] = [
            ["--from", "nobody"], ["--from", "END", "--kind", "next"], ["--to", "START", "--kind", "next"], ["--to", "gap", "--kind", "next"], ["--from", "preview", "--kind", "paragraph"], ["--from", "gap"],
            ["--from", "it's"], ["--from", ""], ["--from", "preview", "--type", "none"], ["--from", "preview", "--type", ""], ["--from", "preview", "--label", "A b"], ["--from", "preview", "--label", ""],
            ["--from", "preview", "--unseen"], ["--from", "preview", "--type", "gap", "--label", "x", "--kind", "head", "--unseen"],
            ["--from", "state-goal", "--type", "gap"], ["--from", "state-goal", "--label", "default"], ["--to", "state-goal", "--label", "default"], ["--to", "goal-summary", "--kind", "paragraph", "--unseen"],
        ]
        cases.append(Runs.Case(name: "questions", files: ["links.csv": Self.header + Self.rows, "vocabulary.yaml": Runs.vocabulary], calls: more.flatMap { [Self.query($0), Self.query($0, format: true)] }))
        cases.append(Runs.Case(name: "no list", files: ["vocabulary.yaml": Runs.vocabulary], calls: questions.map { Self.query($0) }))
        // The list and the vocabulary that the plugin ships.
        let shipped = ["--catalog", repositoryRoot.appendingPathComponent("plugins/propositions/catalog/links.csv").path, "--vocabulary", StructureCase.shippedVocabulary]
        cases.append(Runs.Case(name: "shipped", files: ["a": ""], calls: ["next", "head", "also", "cites", "discharge"].flatMap { kind in
            ["raise-objection", "define", "state-result"].flatMap { move in [["--from", move], ["--to", move, "--format", "json"]].map { ["links", "catalog", "--kind", kind, "--unseen"] + shipped + $0 } }
        } + [["links", "catalog", "--from", "illustration", "--kind", "paragraph"] + shipped]))
        let runs = try Runs.compare(cases)
        #expect(runs.allSatisfy { $0.python.exit != nil } && runs.filter { $0.python.exit == 0 }.count > 60 && runs.filter { $0.python.exit == 2 }.count > 40)
    }

    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `Comma-separated values are split as the Python splits them`() throws {
        var random = StructureCase.Random(state: 7)
        let parts = [",", ",", "\"", "\"", "\n", "\r\n", "\r", " ", "a", "\u{E9}", "\u{2028}", "\"\""]
        let texts = (0..<3000).map { _ in (0..<random.next(14)).map { _ in random.pick(parts) }.joined() }
        let answer = try ParityTests().python("""
            import csv, io
            print(json.dumps([list(csv.reader(io.StringIO(text, newline=''))) for text in json.load(sys.stdin)]))
            """, input: texts)
        for (text, rows) in zip(texts, try #require(answer as? [[[String]]])) { #expect(PythonCSV.rows(text) == rows, "\(text.debugDescription)") }
    }

    // MARK: - What they answer

    // spec-example: paragraph-moves / the list of one article
    @Test func `The list has a row for each kind of link and leaves out what has no label`() throws {
        let box = try Manuscript(Self.files(Runs.article(), in: "a").merging(["vocabulary.yaml": Runs.vocabulary]) { $1 })
        let result = Runs.swift(Self.build(["default=a"]), in: box.root)
        let rows = try String(contentsOf: box.root.appendingPathComponent("links.csv"), encoding: .utf8).split(separator: "\n").map(String.init)
        for row in try SecondReading.specExample("paragraph-moves", "the list of one article") { #expect(rows.contains(row[0]) == (row[1] == "yes"), "\(row)\n\(rows)") }
        #expect(result.stdout == "links left out (an end has no move or type): default 3\nabout to write links.csv, a new file\nwritten: links.csv\n" && result.exit == 0)
        #expect(Set(rows.dropFirst().map { $0.prefix { $0 != "," } }) == Set(LinkCatalog.Kind.allCases.map { Substring($0.rawValue) }))
    }

    @Test func `An unseen value is one the vocabulary allows and the list does not have`() throws {
        let box = try Manuscript(["links.csv": Self.header + Self.rows, "vocabulary.yaml": Runs.vocabulary])
        #expect(Runs.swift(Self.query(["--from", "state-goal", "--kind", "next", "--unseen"]), in: box.root).stdout == """
            next from state-goal（類型：全部；標籤：全部）：7 次觀察
              total  default  empirical  kind  to  relation  scope
              5  3  2  next  state-baseline  specification  paragraph
              2  1  1  next  END  -  paragraph
            沒看過（5）：define, preview, state-concern, state-goal, state-result

            """)
    }
}
