import Foundation
import Testing
@testable import PropositionsKit

/// Where the commands that read the sidecars answer otherwise than the Python scripts: the closed list of the
/// specification `article-structure`, each entry with what both do (issue 328).
struct StructureDifferencesTests {
    typealias Runs = StructureToolRuns

    struct Difference {
        /// The entry of the list.
        let entry: Int
        let files: [String: String]
        /// Files that are no text.
        var bytes: [String: [UInt8]] = [:]
        let call: [String]
        /// What the command says after `error: `, or nil when it answers.
        let says: String?
        /// The exit code of the script; nil for a traceback.
        let python: Int?
    }

    private static let ledger = ["--jsonl", "main.jsonl"]
    private static let labels = ["--vocabulary", "vocabulary.yaml"]
    private static let migrate = ["migrate", "--jsonl", "main.jsonl", "--tex", "main.tex", "--out-dir", "out"]
    private static let needed = "the sidecars have moves or paragraph types; name their vocabulary with --vocabulary (catalog/vocabulary.yaml in the directory of the propositions plugin)"

    private static func old(_ name: String = "", _ text: String = "") -> [String: String] {
        ["main.jsonl": "{\"id\": \"a\", \"location\": \"L1\"}\n", "main.tex": "text\n", "discourse.jsonl": "{\"prop_id\": \"a\", \"relation\": \"start\"}\n",
         "structure.json": "{\"structure_version\": \"1.0\", \"sections\": [{\"id\": \"s\", \"first_prop\": \"a\"}]}"].merging(name.isEmpty ? [:] : [name: text]) { $1 }
    }

    static var differences: [Difference] {
        let article = Runs.article().files
        func with(_ name: String, _ text: String) -> [String: String] { article.merging([name: text]) { $1 } }
        let list = LinkCatalog.columns.joined(separator: ",") + "\nnext,gap,preview,define,reason,paragraph,a,", query = ["links", "catalog", "--from", "preview", "--catalog", "links.csv"] + labels
        let separated = article["main.jsonl"]!.replacingOccurrences(of: "Sentence 2.", with: "Sentence\u{2028}2.")
        // Two rows of one id, whose single record the rules take to be of the second.
        var twice = StructureCase("", 3)
        twice.rows[1]["id"] = StructureCase.id(3)
        twice.records.remove(at: 1)
        twice.record(3, ["head": StructureCase.id(1)])
        let shared = "main.jsonl: two propositions that are not retired have one id"
        return [
            Difference(entry: 1, files: with("discourse.jsonl", "{oops\n"), call: ["state", "--at", "end"] + ledger, says: "discourse.jsonl line 1: invalid JSON", python: 2),
            Difference(entry: 1, files: with("main.jsonl", "{\"id\": NaN}\n"), call: ["metrics"] + ledger, says: "main.jsonl: JSONL line 1 parse error: malformed JSON", python: 1),
            Difference(entry: 1, files: old("discourse.jsonl", "{}\n{oops\n"), call: migrate, says: "discourse.jsonl line 2: invalid JSON", python: 2),
            Difference(entry: 1, files: old("structure.json", "{"), call: migrate, says: "structure.json: invalid JSON", python: 2),
            Difference(entry: 2, files: article, call: ["explain", "--all"] + ledger, says: needed, python: nil),
            Difference(entry: 2, files: article, call: ["links", "sentence", "--at", "1"] + ledger, says: needed, python: nil),
            Difference(entry: 3, files: article, bytes: ["structure.json": [0x7B, 0xFF]], call: ["state", "--at", "end"] + ledger, says: "structure.json: cannot be read as UTF-8 text", python: nil),
            Difference(entry: 3, files: old(), bytes: ["discourse.jsonl": [0xC3]], call: migrate, says: "discourse.jsonl: cannot be read as UTF-8 text", python: nil),
            Difference(entry: 3, files: old("out", ""), call: migrate, says: "out is there and is not a directory", python: nil),
            Difference(entry: 3, files: old("structure.json", "[]"), call: migrate, says: "structure.json: not a JSON object", python: nil),
            Difference(entry: 3, files: old("discourse.jsonl", "7\n"), call: migrate, says: "discourse.jsonl line 1: not a JSON object", python: nil),
            Difference(entry: 3, files: old("structure.json", "{\"structure_version\": \"1.0\", \"sections\": [{\"id\": \"s\"}]}"), call: migrate,
                       says: "structure.json: section 1 has no usable `id` or `first_prop`", python: nil),
            Difference(entry: 3, files: with("main.jsonl", article["main.jsonl"]!.replacingOccurrences(of: "\"text\"", with: "\"claim_type\": [1], \"text\"")), call: ["metrics"] + ledger,
                       says: "the `claim_type` of \(StructureCase.id(1)) is a list or an object", python: nil),
            Difference(entry: 3, files: article.merging(["links.csv": list + "²\n"]) { $1 }, call: query, says: "links.csv line 2: count '²' is not a positive integer", python: nil),
            Difference(entry: 3, files: article.merging(["links.csv": (list + "1\n").replacingOccurrences(of: ",gap,", with: "," + String(repeating: "x", count: 131_073) + ",")]) { $1 },
                       call: query, says: nil, python: nil),
            Difference(entry: 4, files: with("main.jsonl", separated), call: ["explain", "--all"] + ledger + labels, says: nil, python: nil),
            Difference(entry: 4, files: with("main.jsonl", separated), call: ["metrics"] + ledger, says: nil, python: nil),
            Difference(entry: 5, files: twice.files, call: ["state", "--at", "end"] + ledger, says: shared, python: nil),
            Difference(entry: 5, files: twice.files, call: ["metrics"] + ledger, says: shared, python: 0),
            Difference(entry: 6, files: old("main.jsonl", "{\"id\": 7, \"location\": \"L1\"}\n"), call: migrate, says: "main.jsonl: a proposition has no `id` that is a text", python: 0),
            Difference(entry: 6, files: old("structure.json", "{\"structure_version\": \"1.0\", \"sections\": {}}"), call: migrate, says: "structure.json: `sections` is not a list", python: 0),
            Difference(entry: 6, files: old("structure.json", "{\"structure_version\": \"1.0\", \"sections\": null}"), call: migrate, says: "structure.json: `sections` is not a list", python: 2),
            Difference(entry: 6, files: old(), bytes: ["main.tex": [0xFF]], call: migrate, says: "main.tex: cannot be read as UTF-8 text", python: 2),
            Difference(entry: 6, files: old("main.jsonl", "{\"id\": \"a\", \"location\": \"L99999999999999999999\"}\n"), call: migrate,
                       says: "cannot parse location 'L99999999999999999999' of a", python: 2),
            Difference(entry: 7, files: article.merging(["links.csv": list + "99999999999999999999\n"]) { $1 }, call: query,
                       says: "links.csv line 2: count '99999999999999999999' is larger than 9223372036854775807", python: 0),
            Difference(entry: 7, files: article.merging(["links.csv": list + "9223372036854775807\n" + list.split(separator: "\n")[1] + "1\n"]) { $1 }, call: query,
                       says: "the counts add up to more than 9223372036854775807", python: 0),
            Difference(entry: 8, files: article.merging(["other/discourse.jsonl": "", "other/structure.json": "{\"structure_version\": \"2.0\", \"paragraphs\": {}}"]) { $1 },
                       call: ["metrics", "--compare-moves", "other"] + ledger, says: "structure.json: `paragraphs` is not a list of objects", python: 0),
        ]
    }

    private func box(_ difference: Difference) throws -> Manuscript {
        let box = try Manuscript(difference.files)
        for (name, bytes) in difference.bytes { try Data(bytes).write(to: box.root.appendingPathComponent(name)) }
        return box
    }

    @Test func `Each difference says what the command does`() throws {
        for difference in Self.differences {
            let box = try box(difference), answer = Runs.swift(difference.call, in: box.root)
            if let says = difference.says {
                #expect(answer == Runs.Answer(stdout: "", stderr: "error: \(says)\n", exit: 2), "\(difference.entry) \(difference.call)\n\(answer)")
            } else {
                #expect(answer.exit == 0 && !answer.stdout.isEmpty, "\(difference.entry) \(difference.call)\n\(answer)")
            }
        }
    }

    // spec-example: article-structure / where the commands and the scripts differ
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `Each difference is one`() throws {
        let boxes = try Self.differences.map(box)
        // Entry 2 is about the vocabulary that the script finds beside itself, where these moves are not.
        let python = try Runs.python(zip(Self.differences, boxes).map { ($1.root, $0.call) })
        for ((difference, box), answer) in zip(zip(Self.differences, boxes), python) where difference.entry != 2 {
            #expect(answer.exit == difference.python, "\(difference.entry) \(difference.call)\n\(answer)")
            #expect(answer != Runs.swift(difference.call, in: box.root), "\(difference.entry) \(difference.call)")
        }
        #expect(zip(Self.differences, python).filter { $0.0.entry == 2 }.allSatisfy { $0.1.exit == 0 })
        #expect(Set(Self.differences.map(\.entry)) == Set(1...8))
    }

    /// The second half of entry 2, and the entries 10 to 12, which are about files that are written and about words.
    @Test(.enabled(if: ParityTests.interpreter != nil))
    func `The script finds its own vocabulary, writes over what is there and names scripts`() throws {
        let test = Runs.sound(4, moves: ["define", "rule-out"], types: ["discussion"])
        var version = test.files
        version["structure.json"] = "{\"structure_version\": \"1.0\"}"
        let list = ["catalog", "--sidecars", "a=.", "--out"]
        let cases: [(entry: Int, files: [String: String], links: [String: String], call: [String], written: String?)] = [
            (2, test.files, [:], ["links", "catalog", "--from", "define", "--catalog", "links.csv"], nil),
            (2, test.files, [:], ["links", "catalog", "--from", "define", "--vocabulary", StructureCase.shippedVocabulary], nil),
            (2, test.files, [:], list + ["new.csv"], "new.csv"),
            (10, test.files, [:], list + ["main.jsonl", "--vocabulary", StructureCase.shippedVocabulary], "main.jsonl"),
            (10, test.files.merging(["notes": "mine"]) { $1 }, [:], list + ["notes", "--vocabulary", StructureCase.shippedVocabulary], "notes"),
            (10, test.files, ["soft.csv": "gone.csv"], list + ["soft.csv", "--vocabulary", StructureCase.shippedVocabulary], "gone.csv"),
            (10, test.files, [:], list + ["/dev/null", "--vocabulary", StructureCase.shippedVocabulary], nil),
            (11, Self.old().merging(["out/x": ""]) { $1 }, ["out/structure.json": "../gone.json"], Self.migrate, "gone.json"),
            (12, version, [:], ["metrics"] + Self.ledger, nil),
        ]
        for item in cases {
            let boxes = try (0..<2).map { _ in
                let box = try Manuscript(item.files.merging(["links.csv": LinkCatalog.columns.joined(separator: ",") + "\nnext,discussion,define,END,,paragraph,a,1\n"]) { $1 })
                for (name, target) in item.links { try FileManager.default.createSymbolicLink(atPath: box.root.path + "/" + name, withDestinationPath: target) }
                return box
            }
            let before = try Runs.files(boxes[1].root)
            let python = try Runs.python([(boxes[0].root, item.call)])[0], swift = Runs.swift(item.call, in: boxes[1].root)
            #expect(python.exit == (item.entry == 12 ? 2 : 0) && swift.exit == 2, "\(item.entry) \(item.call)\n\(python)\n\(swift)")
            #expect(try Runs.files(boxes[1].root) == before, "\(item.entry) \(item.call)")
            if let written = item.written { #expect(try Runs.files(boxes[0].root)[written] != before[written], "\(item.entry) \(item.call)") }
            if item.entry == 12 { #expect(python.stderr != swift.stderr && Runs.worded(python.stderr) == swift.stderr) }
        }
    }

    /// The count is printed before the file is written, as the script prints it.
    @Test func `A list that cannot be written is an error after the count`() throws {
        let box = try Manuscript(Runs.article().files)
        let answer = Runs.swift(["catalog", "--sidecars", "a=.", "--out", "none/links.csv"] + Self.labels, in: box.root)
        #expect(answer == Runs.Answer(stdout: "links left out (an end has no move or type): a 3\n", stderr: "error: cannot write none/links.csv: No such file or directory\n", exit: 2))
        #expect(Runs.swift(["links"], in: box.root) == Runs.Answer(stdout: "", stderr: "error: name one of the two commands: links sentence or links catalog\n", exit: 2))
    }
}
