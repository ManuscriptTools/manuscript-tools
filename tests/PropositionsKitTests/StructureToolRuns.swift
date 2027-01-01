import Foundation
import Testing
@testable import PropositionsKit

/// Runs the commands that read a structure sidecar and the Python scripts they are ported from on equal copies
/// of a directory, and compares what they print, how they end and every file that is there afterwards.
struct StructureToolRuns {
    /// Files by their paths, and the calls that are made one after the other in their directory. A call is the
    /// arguments after `propositions structure`; every path in it is relative, or outside the directory.
    struct Case {
        let name: String
        let files: [String: String]
        let calls: [[String]]
    }

    struct Answer: Equatable {
        var stdout: String
        var stderr: String
        /// Nil for a traceback.
        var exit: Int?
    }

    struct Run {
        let name: String
        let call: [String]
        let python: Answer
        let swift: Answer
    }

    static let scripts = [
        "state": "structure-state", "explain": "structure-explain", "links": "structure-links", "metrics": "structure-metrics",
        "catalog": "build-link-catalog", "migrate": "migrate-structure-v2",
    ]

    static func swift(_ call: [String], in directory: URL) -> Answer {
        let result = PropositionsCLI.run(["structure"] + call, workingDirectory: directory)
        func text(_ lines: [String]) -> String { lines.map { $0 + "\n" }.joined() }
        return Answer(stdout: text(result.stdout), stderr: text(result.stderr), exit: Int(result.exitCode))
    }

    /// What the scripts answer, all in one process.
    static func python(_ calls: [(directory: URL, call: [String])]) throws -> [Answer] {
        let answer = try ParityTests().python("""
            import contextlib, importlib.util, io, os
            root, modules, out = os.getcwd(), {}, []
            def load(script):
                if script not in modules:
                    path = os.path.join(root, 'plugins/propositions/scripts', script + '.py')
                    spec = importlib.util.spec_from_file_location('ported_' + script.replace('-', '_'), path)
                    modules[script] = importlib.util.module_from_spec(spec)
                    sys.modules[spec.name] = modules[script]
                    spec.loader.exec_module(modules[script])
                return modules[script]
            sys.path.insert(0, os.path.join(root, 'plugins/propositions/scripts'))
            for case in json.load(sys.stdin):
                module = load(case['script'])
                os.chdir(case['directory'])
                stdout, stderr = io.StringIO(), io.StringIO()
                with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
                    try:
                        code = module.main(case['arguments'])
                    except SystemExit as exc:
                        code = exc.code
                    except Exception as exc:
                        code = None
                out.append([stdout.getvalue(), stderr.getvalue(), code])
            print(json.dumps(out))
            """, input: calls.map { ["directory": $0.directory.path, "script": scripts[$0.call[0]]!, "arguments": Array($0.call.dropFirst())] as [String: Any] })
        return try #require(answer as? [[Any]]).map { Answer(stdout: $0[0] as? String ?? "", stderr: $0[1] as? String ?? "", exit: ($0[2] as? NSNumber)?.intValue) }
    }

    /// Every file of a directory, by its path in it.
    static func files(_ root: URL) throws -> [String: Data] {
        let paths = try FileManager.default.subpathsOfDirectory(atPath: root.path)
        return Dictionary(uniqueKeysWithValues: paths.compactMap { path in
            FileManager.default.contents(atPath: root.appendingPathComponent(path).path).map { (path, $0) }
        })
    }

    /// Runs the cases in both languages. Each call has to answer alike, as `judge` says, and leave the same files.
    @discardableResult
    static func compare(_ cases: [Case]) throws -> [Run] {
        let pairs = try cases.map { (python: try Manuscript($0.files), swift: try Manuscript($0.files)) }
        var calls: [(directory: URL, call: [String])] = []
        for (test, pair) in zip(cases, pairs) { calls += test.calls.map { (pair.python.root, $0) } }
        var answers = try python(calls)[...]
        var runs: [Run] = []
        for (test, pair) in zip(cases, pairs) {
            for call in test.calls {
                let run = Run(name: test.name, call: call, python: answers.removeFirst(), swift: swift(call, in: pair.swift.root))
                runs.append(run)
                judge(run)
            }
            let (python, swift) = (try files(pair.python.root), try files(pair.swift.root))
            #expect(python == swift, "\(test.name): \(python.keys.sorted()) \(swift.keys.sorted())")
        }
        return runs
    }

    /// One call, byte for byte: the command says more only where it writes a file, and names commands where a
    /// script names scripts. The words about a wrong argument are each side's own. Where the Python ended in a
    /// traceback, the command has to stop with one line and exit code 2.
    static func judge(_ run: Run) {
        let shown = "\(run.name): \(run.call.joined(separator: " "))"
        if run.python.exit == nil {
            #expect(run.swift.exit == 2 && run.swift.stdout.isEmpty && run.swift.stderr.hasPrefix("error: ") && run.swift.stderr.filter { $0 == "\n" }.count == 1,
                    "\(shown)\n\(run.swift)")
        } else if run.python.stderr.hasPrefix("usage: ") {
            #expect(run.python.exit == 2 && run.swift.exit == 2 && run.swift.stdout.isEmpty && run.python.stdout.isEmpty, "\(shown)\n\(run.swift)")
        } else {
            let (said, rest) = announced(run.swift.stdout)
            let writes = run.python.stdout.contains("written: ") || run.python.stdout.contains("wrote ")
            #expect(run.swift.exit == run.python.exit && rest.utf8.elementsEqual(run.python.stdout.utf8) && said.count == (writes ? 1 : 0)
                        && run.swift.stderr.utf8.elementsEqual(worded(run.python.stderr).utf8), "\(shown)\nPython:\n\(run.python)\nSwift:\n\(run.swift)")
        }
    }

    /// The lines that say what is about to be written, and the output without them.
    private static func announced(_ stdout: String) -> (said: [Substring], rest: String) {
        let lines = stdout.split(separator: "\n", omittingEmptySubsequences: false), said = lines.filter { $0.hasPrefix("about to write ") }
        return said.isEmpty ? ([], stdout) : (said, lines.filter { !$0.hasPrefix("about to write ") }.joined(separator: "\n"))
    }

    /// A message of a script as the command writes it, which names a command where the script names a script.
    static func worded(_ stderr: String) -> String {
        stderr.replacingOccurrences(of: "sidecars with migrate-structure-v2.py", with: "sidecars with `propositions structure migrate`")
            .replacingOccurrences(of: "; run validate-structure.py and fix", with: "; run `propositions validate structure` and fix")
    }

    // MARK: - Articles

    /// The vocabulary of the article below, in the form the strict reader takes.
    static let vocabulary = vocabulary(moves: [
        ("preview", "預告"), ("state-goal", "說目的"), ("state-baseline", "說對照基準"), ("state-concern", "說關注點"), ("define", "定義"), ("state-result", "陳述結果"),
    ], types: [("goal-summary", "目的總結段"), ("gap", "指出缺口段")])

    static func vocabulary(moves: [(String, String)], types: [(String, String)]) -> String {
        func list(_ name: String, _ entries: [(String, String)]) -> String {
            "\(name):" + (entries.isEmpty ? " []\n" : "\n" + entries.map { "  - id: \($0.0)\n    does: A sentence.\n    zh: \($0.1)\n" }.joined())
        }
        return list("moves", moves) + list("paragraph_types", types)
    }

    /// Seven sentences in three paragraphs and two sections, with a link of every kind (`tests/link_case.py`).
    static func article(_ change: (inout StructureCase) -> Void = { _ in }) -> StructureCase {
        StructureCase("the article of every link", 7, starts: [1, 4, 6]) { test in
            func id(_ number: Int) -> String { StructureCase.id(number) }
            test.structure["sections"] = [StructureCase.section("sec-1", 1), StructureCase.section("sec-2", 6, role: "results")]
            test.structure["paragraphs"] = [
                ["id": "p-1", "first_prop": id(1), "type": "goal-summary"],
                ["id": "p-2", "first_prop": id(4), "type": "gap", "head": "p-1", "relation": "contrast"],
                ["id": "p-3", "first_prop": id(6)],
            ]
            test.record(1, ["move": "preview", "opens": [["id": "c-a", "kind": "announcement"]]])
            test.record(2, ["move": "state-goal", "head": id(1), "relation": "specification", "also": [["to": id(3), "relation": "contrast"]]])
            test.record(3, ["move": "state-baseline", "head": id(2), "relation": "continue"])
            test.record(4, ["move": "define"])
            test.record(5, ["move": "state-concern", "head": id(4), "relation": "restatement"])
            test.record(6, ["move": "state-result", "discharges": ["c-a"]])
            test.record(7, ["head": id(6), "relation": "consequence"])
            test.rows[4]["cites"] = [id(4)]
            test.rows[5]["cites"] = [id(4)]
            test.vocabulary = vocabulary
            change(&test)
        }
    }

    /// An article of a seed whose tree is in place: heads before and after what hangs on them, arcs that cross,
    /// sections in sections, and commitments of every kind that are kept or left open. As a draft it may have a
    /// head that is pending in its last paragraph.
    static func sound(_ seed: Int, moves: [String], types: [String], draft: Bool = false) -> StructureCase {
        var random = StructureCase.Random(state: UInt64(seed) &* 31 &+ 5)
        func id(_ number: Int) -> String { StructureCase.id(number) }
        /// A head for each place of a range but one, without a loop.
        func tree(_ places: [Int], first: Bool) -> [Int: Int] {
            var left = places, heads: [Int: Int] = [:]
            var joined = [left.remove(at: first ? 0 : random.next(left.count))]
            while !left.isEmpty {
                let next = left.remove(at: random.next(left.count))
                heads[next] = random.pick(joined)
                joined.append(next)
            }
            return heads
        }
        let n = 1 + random.next(18), starts = [1] + (1...n).dropFirst().filter { _ in random.chance(25) }
        let sections = [1] + starts.dropFirst().filter { _ in random.chance(45) }
        var test = StructureCase("sound \(seed)", n, starts: starts, partial: draft)
        let isAbstract = sections.count > 1 && random.chance(25)
        test.structure["sections"] = sections.enumerated().map { index, first in
            StructureCase.section("sec-\(index + 1)", first, role: isAbstract && index == 0 ? "abstract" : random.pick(["introduction", "method", "results"]),
                                  parent: index > 0 && random.chance(60) ? "sec-\(1 + random.next(index))" : nil)
        }
        for (index, first) in sections.enumerated() {
            let end = index + 1 < sections.count ? sections[index + 1] : n + 1, own = starts.indices.filter { starts[$0] >= first && starts[$0] < end }
            let heads = tree(own, first: true)
            for place in own {
                test.paragraph(place, ["head": heads[place].map { "p-\($0 + 1)" }, "relation": heads[place] == nil ? nil : random.pick(StructureVocabulary.relations)])
                if random.chance(70) { test.paragraph(place, ["type": random.pick(types)]) }
            }
        }
        for (index, first) in starts.enumerated() {
            let places = Array(first..<(index + 1 < starts.count ? starts[index + 1] : n + 1)), heads = tree(places, first: random.chance(60))
            for place in places {
                test.record(place, ["head": heads[place].map(id), "relation": heads[place] == nil ? nil : random.pick(StructureVocabulary.relations)])
            }
        }
        if draft, random.chance(50) { test.record(n, ["head": "pending", "relation": nil]) }
        let afterAbstract = isAbstract ? sections[1] : 1
        var open: [(id: String, future: Bool)] = []
        for number in 1...n {
            if random.chance(85) { test.record(number, ["move": random.pick(moves)]) }
            let also = id(1 + random.next(n))
            if also != id(number), also != test.records[number - 1]["head"] as? String, random.chance(40) {
                test.record(number, ["also": [["to": also, "relation": random.pick(["basis", "contrast"])]]])
            }
            if random.chance(40) { test.rows[number - 1]["cites"] = (0..<3).map { _ in id(1 + random.next(n)) }.filter { $0 != id(number) } }
            var kept: [String] = []
            for place in open.indices.reversed() where !open[place].future && random.chance(25) { kept.append(open.remove(at: place).id) }
            if !kept.isEmpty { test.record(number, ["discharges": kept]) }
            guard number >= afterAbstract, random.chance(45) else { continue }
            let kinds = (0...random.next(2)).map { _ in random.pick(StructureVocabulary.kinds) }
            test.record(number, ["opens": kinds.enumerated().map { ["id": "c-\(number)-\($0)", "kind": $1] }])
            open += kinds.enumerated().map { ("c-\(number)-\($0)", $1 == "future_work") }
        }
        return test
    }
}
