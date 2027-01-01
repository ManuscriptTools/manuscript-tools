import Foundation
import Testing
@testable import PropositionsKit

/// Malformed manuscripts are read in time that grows with their length and not with its square (issue 334).
struct LinearReadingTests {
    /// The processor time of this thread, so that other work of the machine does not count.
    private static func seconds(_ body: () throws -> Void) rethrows -> Double {
        func now() -> Double {
            var time = timespec()
            clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
            return Double(time.tv_sec) + Double(time.tv_nsec) / 1e9
        }
        let start = now()
        try body()
        return now() - start
    }

    /// Each takes a few seconds at most in a debug build; before, each was over the limit.
    private static let limit = 20.0

    struct Case: CustomTestStringConvertible, Sendable {
        let text: String
        let count: Int
        let command: [String]
        var testDescription: String { "\(count) of \(text.debugDescription)" }
    }

    static let cases = [
        Case(text: #"\cite{"#, count: 40_000, command: ["audit", "citations", "--manuscript-root", "."]),
        Case(text: #"\bibitem["#, count: 40_000, command: ["audit", "citations", "--manuscript-root", "."]),
        Case(text: #"\url{"#, count: 40_000, command: ["single-sentence-paragraphs", "--tex", "main.tex"]),
        Case(text: #"\newcommand{"#, count: 40_000, command: ["single-sentence-paragraphs", "--tex", "main.tex"]),
        Case(text: "Word \\iffalse text\n", count: 12_000, command: ["single-sentence-paragraphs", "--tex", "main.tex"]),
        Case(text: #"\begin{"#, count: 40_000, command: ["audit", "citations", "--manuscript-root", "."]),
        Case(text: #"\begin{"#, count: 40_000, command: ["single-sentence-paragraphs", "--tex", "main.tex"]),
        Case(text: #"\begin{"#, count: 40_000, command: ["placeholders", "--tex", "main.tex"]),
        Case(text: #"\begin{verbatim}a\end{verbatim} "#, count: 10_000, command: ["placeholders", "--tex", "main.tex"]),
    ]

    @Test(arguments: cases)
    func `A file is read in time that grows with its length`(item: Case) throws {
        let box = try LedgerOrderTests.Box()
        let main = try box.write("\\begin{document}\n\(String(repeating: item.text, count: item.count))\n\\end{document}\n", to: "main.tex")
        var result: CommandResult?
        let time = Self.seconds { result = PropositionsCLI.run(item.command, workingDirectory: main.deletingLastPathComponent()) }
        #expect(result?.exitCode != 2)
        #expect(time < Self.limit)
    }

    @Test func `The spacing at the end of a formula is read once`() {
        let formula = Array("x." + String(repeating: #"\quad"#, count: 10_000))
        var ends = false
        let time = Self.seconds { ends = LatexReading.endsWithPeriod(formula[...]) }
        #expect(ends)
        #expect(time < Self.limit)
    }

    // MARK: what is read stays the same

    /// Texts made of the given pieces, the same in every run.
    private static func texts(_ pieces: [String], count: Int, length: Int) -> [String] {
        var state: UInt64 = 334
        func next(_ bound: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(bound))
        }
        return (0..<count).map { _ in (0..<(1 + next(length))).map { _ in pieces[next(pieces.count)] }.joined() }
    }

    @Test func `The ends found in one pass are those of each group read on its own`() {
        for text in Self.texts(["{", "}", "[", "]", "(", ")", "<", ">", "\\", "a"], count: 2000, length: 16).map({ Array($0) }) {
            for start in text.indices {
                let near = LatexText.group(text, at: start), far = LatexText.group(text, at: start, near: 0)
                #expect(near?.range == far?.range && near?.end == far?.end, "\(String(text)) at \(start)")
            }
        }
    }

    @Test func `The name of an environment is what stands before the first closing brace`() {
        func expected(_ text: [Character], _ start: Int) -> (name: String, end: Int)? {
            guard text[start] == "{", let close = text[start...].firstIndex(of: "}") else { return nil }
            return (String(text[(start + 1)..<close]).trimmingCharacters(in: .whitespaces), close + 1)
        }
        for text in Self.texts(["{", "}", "\\", "a", "b", " ", "\t", "\n", "\u{301}"], count: 2000, length: 16).map({ Array($0) }) {
            for start in text.indices where !text[start].isWhitespace {
                let name = expected(text, start)
                for near in [1, 3, 1000] {
                    let found = LatexText.environmentName(text, from: start, near: near)
                    #expect(found?.0 == name?.name && found?.1 == name?.end, "\(String(text).debugDescription) at \(start)")
                    // A name of two characters is found whatever white space is around it; a longer one may be left out.
                    let short = LatexText.environmentName(text, from: start, longest: 2, near: near)
                    #expect(short?.1 == name?.end || short == nil && (name?.name.unicodeScalars.count ?? 3) > 2, "\(String(text).debugDescription) at \(start)")
                }
            }
        }
        #expect(LatexText.endOfName("document", in: Array("{" + String(repeating: " ", count: 5000) + "document }."), from: 0) == 5011)
    }

    @Test func `The ends of a text that was changed are found anew`() {
        var text = Array("{" + String(repeating: "a", count: 2000) + "}}")
        #expect(LatexText.group(text, at: 0)?.end == 2002)
        text[2001] = "a"
        #expect(LatexText.group(text, at: 0)?.end == 2003)
    }

    @Test func `A conditional ends where it ends when it is looked for on its own`() {
        for text in Self.texts([#"\iffalse "#, #"\ifx "#, #"\else "#, #"\fi "#, #"\newif "#, "a "], count: 2000, length: 12).map({ Array($0) }) {
            var unclosed: Set<Int> = []
            for command in LatexText.commands(text) where command.name.hasPrefix("if") {
                var none: Set<Int> = []
                let alone = LatexReading.endOfConditional(text, from: command.end, unclosed: &none)
                #expect(LatexReading.endOfConditional(text, from: command.end, unclosed: &unclosed) == alone, "\(String(text)) at \(command.start)")
            }
        }
    }

    /// The expression that was applied again and again before.
    @Test func `The end of a formula is what the expression for it says`() {
        func expected(_ content: String) -> Bool {
            var text = content
            let trailing = #/(?:\s|\\label\s*\{[^{}]*\}|\\tag\*?\s*\{[^{}]*\}|\\(?:nonumber|notag|qedhere|quad|qquad)|\\end\s*\{[^{}]*\}|\\[\\,;:! ]|\})$/#
            while let match = text.firstMatch(of: trailing), !match.output.isEmpty { text.removeSubrange(match.range) }
            return text.last == "." && text.firstMatch(of: #/\\(?:right|left|middle|[bB]igg?[lrm]?)\s*\.$/#) == nil
        }
        let pieces = [".", ".", " ", "\n", "\\", "{", "}", "*", ",", "a", #"\label"#, #"\tag"#, #"\end"#, #"\quad"#, #"\notag"#, #"\right"#, "{a}"]
        for text in Self.texts(pieces, count: 4000, length: 7).map({ "x." + $0 }) {
            #expect(LatexReading.endsWithPeriod(Array(text)[...]) == expected(text), "\(text.debugDescription)")
        }
    }

    // MARK: the report

    @Test func `The long name of a macro is in the report by its beginning and its digest`() throws {
        let name = String(repeating: "pier", count: 500)
        let commands = ["cite", "citep", "citet"]
        let tex = "\\newcommand{\\\(name)}[2]{\(commands.map { "\\\($0){#1}" }.joined())}\nTides turn."
        let (result, report) = try AuditWorksTests.run([], records: [], tex: tex)
        let digest = CheckReport.digest(Data(name.utf8)), start = String(name.prefix(80))
        #expect(AuditWorksTests.found(report) == commands.map {
            "warning: not read: \\\($0) at main.tex, in the definition of \\\(start)… (SHA-256 \(digest)), whose uses are not listed"
        })
        #expect(result.stdout.contains("WARN works:found: not read: \\cite at main.tex, in the definition of \\\(start)…, whose uses are not listed"))
    }
}
