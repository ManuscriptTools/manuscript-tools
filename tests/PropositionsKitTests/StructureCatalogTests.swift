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

    private static let header = LinkCatalog.columns.joined(separator: ",") + "\n"
    private static let rows = """
        next,goal-summary,state-goal,state-baseline,specification,paragraph,empirical,2
        next,goal-summary,state-goal,END,,paragraph,default,1
        next,gap,state-goal,state-baseline,specification,paragraph,default,3
        next,gap,state-goal,END,,paragraph,empirical,1
        head,goal-summary,state-baseline,state-goal,continue,paragraph,empirical,4
        paragraph,,gap,goal-summary,contrast,section,default,1

        """

    @Test
    func `Comma-separated values are split as the Python splits them`() throws {
        var random = StructureCase.Random(state: 7)
        let parts = [",", ",", "\"", "\"", "\n", "\r\n", "\r", " ", "a", "\u{E9}", "\u{2028}", "\"\""]
        let texts = (0..<800).map { _ in (0..<random.next(14)).map { _ in random.pick(parts) }.joined() }
        let answer = try RecordedPython.value("csv.reader", texts)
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
