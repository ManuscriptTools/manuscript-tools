import Foundation

/// A theorem-like environment of a LaTeX file, by its lines.
struct TheoremEnvironment: Equatable {
    let type: [UInt8]
    let begin: Int
    /// The line of its `\end`; 0 when it has none.
    var end = 0
    /// The first `\label` on its first three lines.
    var label: [UInt8]?
    /// The label that `\begin{proof}[Proof of Theorem~\ref{…}]` names.
    var proofTarget: [UInt8]?
}

/// The environments that rule R9 of the ledger validator compares a `location` with: those that the
/// manuscript declares with `\newtheorem`, and `proof`. The port of the environment part of
/// plugins/propositions/scripts/_lib/latex_env_parser.py. It reads the lines as Python's `str.splitlines`
/// ends them, as that tool does.
enum TheoremEnvironments {
    typealias Bytes = [UInt8]

    /// For a manuscript that declares none.
    static let fallback = ["theorem", "lemma", "proposition", "corollary", "definition", "remark", "conjecture", "proof"]
    static let typePrefixes = fallback

    static func lines(_ text: String) -> [Bytes] { PythonText.lines(text).map { Bytes($0.utf8) } }

    /// The names that `\newtheorem` declares, comments left out.
    static func declared(_ lines: [Bytes]) -> [Bytes] {
        var names: [Bytes] = []
        for line in lines where line.contains(UInt8(ascii: "\\")) {
            let code = Bytes(line.prefix { $0 != UInt8(ascii: "%") })
            for at in places(of: "\\newtheorem", in: code) {
                var next = at
                if next < code.count, code[next] == UInt8(ascii: "*") { next += 1 }
                next = MatchText.afterSpace(code, next)
                guard let name = braced(code, next) else { continue }
                let trimmed = Bytes(PythonText.stripped(String(decoding: name, as: UTF8.self)).utf8)
                if !trimmed.isEmpty { names.append(trimmed) }
            }
        }
        return names
    }

    /// The names that begin an environment in a manuscript of these files: the declared ones and `proof`, or
    /// the fallback when no file declares one.
    static func types(_ files: [[Bytes]]) -> Set<Bytes> {
        let proof = Bytes("proof".utf8), declared = Set(files.flatMap(declared)).subtracting([proof])
        return declared.isEmpty ? Set(fallback.map { Bytes($0.utf8) }) : declared.union([proof])
    }

    /// The environments of a file in the order of their first lines, and those whose `\end` is not there.
    static func read(_ lines: [Bytes], types: Set<Bytes>) -> (closed: [TheoremEnvironment], unclosed: [TheoremEnvironment]) {
        var open: [TheoremEnvironment] = []
        var closed: [TheoremEnvironment] = []
        for (index, line) in lines.enumerated() {
            let start = MatchText.afterSpace(line, 0)
            guard start < line.count, line[start] == UInt8(ascii: "\\") else { continue }
            if let at = MatchText.holds(line, "\\begin", at: start), let type = braced(line, at), types.contains(type) {
                var found = TheoremEnvironment(type: type, begin: index + 1)
                if type == Bytes("proof".utf8) { found.proofTarget = proofTarget(line) }
                found.label = lines[index..<min(index + 3, lines.count)].lazy.compactMap(label).first
                open.append(found)
            } else if let at = MatchText.holds(line, "\\end", at: start), let type = braced(line, at), types.contains(type),
                      let last = open.lastIndex(where: { $0.type == type }) {
                var found = open.remove(at: last)
                found.end = index + 1
                closed.append(found)
            }
        }
        return (closed.sorted { $0.begin < $1.begin }, open)
    }

    /// Each label with its environment and the proofs that go with it: the proof that names the label, or
    /// else the one that begins at most 12 lines after the environment ends.
    static func byLabel(_ environments: [TheoremEnvironment]) -> [Bytes: [TheoremEnvironment]] {
        let proof = Bytes("proof".utf8)
        let statements = environments.filter { $0.type != proof && $0.label != nil }
        var found: [Bytes: [TheoremEnvironment]] = [:]
        for statement in statements { found[statement.label!] = [statement] }
        let byEnd = statements.sorted { $0.end < $1.end }
        for candidate in environments where candidate.type == proof {
            if let target = candidate.proofTarget, found[target] != nil {
                found[target]!.append(candidate)
                continue
            }
            var low = 0, high = byEnd.count
            while low < high {
                let middle = (low + high) / 2
                if byEnd[middle].end < candidate.begin { low = middle + 1 } else { high = middle }
            }
            guard low > 0, candidate.begin - byEnd[low - 1].end <= 12 else { continue }
            found[byEnd[low - 1].label!]!.append(candidate)
        }
        return found
    }

    /// Every label written on the line.
    static func labels(_ line: Bytes) -> [Bytes] {
        places(of: "\\label", in: line).compactMap { braced(line, $0) }
    }

    /// The labels that follow a sectioning command: on its line or one of the next three, before a `\begin`.
    static func sectionLabels(_ lines: [Bytes]) -> Set<Bytes> {
        var found: Set<Bytes> = []
        for (index, line) in lines.enumerated() where line.contains(UInt8(ascii: "\\")) {
            let first = code(line)
            guard let after = afterSectioning(first).min() else { continue }
            for part in [Bytes(first[after...])] + lines[(index + 1)..<min(index + 4, lines.count)].map(code) {
                let begin = places(of: "\\begin", in: part).first
                found.formUnion(labels(begin.map { Bytes(part[..<$0]) } ?? part))
                if begin != nil { break }
            }
        }
        return found
    }

    /// The offset after each sectioning command of a line.
    private static func afterSectioning(_ line: Bytes) -> [Int] {
        let commands: [StaticString] = ["\\part", "\\chapter", "\\section", "\\subsection", "\\subsubsection", "\\paragraph", "\\subparagraph"]
        return commands.flatMap { command in
            // `\\section` is a line break and a word.
            places(of: command, in: line).filter { after in
                let start = after - command.utf8CodeUnitCount
                return (after == line.count || !MatchText.isLetter(line[after])) && line[..<start].reversed().prefix { $0 == UInt8(ascii: "\\") }.count % 2 == 0
            }
        }
    }

    /// Words with which the printed name of an environment often begins. A title that begins with one of them can
    /// name an environment as well as a section (`Hypothesis 1`). The list is closed.
    static let environmentWords = fallback + ["assumption", "axiom", "case", "claim", "condition", "criterion", "example", "exercise", "fact",
                                                      "hypothesis", "notation", "observation", "postulate", "principle", "problem", "property", "question",
                                                      "result", "step"]

    /// The names that begin an environment or that a declaration on one line gives or prints, and the words above,
    /// as a title writes them.
    static func environmentNames(_ files: [[Bytes]]) -> Set<Bytes> {
        var found = Set(environmentWords.map { Bytes($0.utf8) })
        for line in files.joined() where line.contains(UInt8(ascii: "\\")) {
            let line = code(line)
            var names = places(of: "\\begin", in: line).compactMap { braced(line, MatchText.afterSpace(line, $0)) }
            for command: StaticString in ["\\newtheorem", "\\spnewtheorem", "\\declaretheorem", "\\newtcbtheorem"] {
                for at in places(of: command, in: line) {
                    // Every group up to a section on the line: the name, the text that is printed, and what else is there.
                    let rest = line[at..<(afterSectioning(line).filter { $0 > at }.min() ?? line.count)]
                    names += rest.split(separator: UInt8(ascii: "{"), omittingEmptySubsequences: false).dropFirst().map { Bytes($0.prefix { $0 != UInt8(ascii: "}") }) }
                    names += places(of: "name=", in: Bytes(rest)).map { Bytes(Bytes(rest)[$0...].prefix { $0 != UInt8(ascii: ",") && $0 != UInt8(ascii: "]") }) }
                }
            }
            for name in names { found.formUnion(titleForms(name)) }
        }
        return found
    }

    /// The runs of ASCII letters and digits in small letters, joined by hyphens.
    private static func hyphened(_ text: ArraySlice<UInt8>) -> Bytes? {
        let words = text.split { !(MatchText.isLetter($0) || (0x30...0x39).contains($0)) }
        return words.isEmpty ? nil : Bytes(words.joined(separator: [UInt8(ascii: "-")])).map { (0x41...0x5A).contains($0) ? $0 + 0x20 : $0 }
    }

    /// The ways to write a title so: an apostrophe ends a word, or is left out.
    private static func titleForms(_ title: Bytes) -> [Bytes] {
        [hyphened(title[...]), hyphened(title.filter { $0 != UInt8(ascii: "'") }[...])].compactMap { $0 }
    }

    /// The titles of the sections as a `containing_block` writes one that has no label (`Open directions` is
    /// `open-directions`, `Fechner's law` is `fechners-law` or `fechner-s-law`). A title that does not end on the
    /// line of its command, or holds a command, a formula, a brace or a letter outside ASCII, gives none.
    static func sectionTitles(_ lines: [Bytes]) -> Set<Bytes> {
        var found: Set<Bytes> = []
        for line in lines where line.contains(UInt8(ascii: "\\")) {
            let line = code(line)
            for after in afterSectioning(line) {
                var at = MatchText.afterSpace(line, after)
                if at < line.count, line[at] == UInt8(ascii: "*") { at = MatchText.afterSpace(line, at + 1) }
                if at < line.count, line[at] == UInt8(ascii: "["), let close = line[at...].firstIndex(of: UInt8(ascii: "]")) { at = MatchText.afterSpace(line, close + 1) }
                guard let title = braced(line, at),
                      !title.contains(where: { $0 >= 0x80 || [UInt8(ascii: "\\"), UInt8(ascii: "$"), UInt8(ascii: "{")].contains($0) }) else { continue }
                found.formUnion(titleForms(title))
            }
        }
        return found
    }

    /// The line up to its comment.
    static func code(_ line: Bytes) -> Bytes {
        let percent = UInt8(ascii: "%"), backslash = UInt8(ascii: "\\")
        return Bytes(line[..<(line.indices.first { line[$0] == percent && ($0 == 0 || line[$0 - 1] != backslash) } ?? line.count)])
    }

    /// A `containing_block` as the label it names: without a type in front and without the part after a slash.
    static func label(ofBlock block: String) -> (label: Bytes, hasType: Bool) {
        var bytes = Bytes(block.utf8)[...]
        var hasType = false
        if let prefix = typePrefixes.first(where: { bytes.starts(with: "\($0):".utf8) }) {
            bytes = bytes.dropFirst(prefix.utf8.count + 1)
            hasType = true
        }
        return (Bytes(bytes.prefix { $0 != UInt8(ascii: "/") }), hasType)
    }

    // MARK: - One line

    private static func label(_ line: Bytes) -> Bytes? { labels(line).first }

    /// The index after each place where the word stands.
    private static func places(of word: StaticString, in line: Bytes) -> [Int] {
        line.indices.compactMap { line[$0] == word.utf8Start[0] ? MatchText.holds(line, word, at: $0) : nil }
    }

    /// What stands between the brace at the index and the first closing one, when that is not nothing.
    private static func braced(_ line: Bytes, _ at: Int) -> Bytes? {
        guard at < line.count, line[at] == UInt8(ascii: "{"), let end = line[at...].firstIndex(of: UInt8(ascii: "}")), end > at + 1
        else { return nil }
        return Bytes(line[(at + 1)..<end])
    }

    /// The first `\ref` in the title of a proof.
    private static func proofTarget(_ line: Bytes) -> Bytes? {
        let bracket = UInt8(ascii: "]")
        for start in places(of: "\\begin{proof}[", in: line) {
            var at = start
            while at < line.count, line[at] != bracket {
                if let brace = MatchText.holds(line, "\\ref", at: at), let target = braced(line, brace),
                   line[(brace + target.count + 2)...].contains(bracket) {
                    return target
                }
                at += 1
            }
        }
        return nil
    }
}
