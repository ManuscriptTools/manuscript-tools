import Foundation

/// The environments of a manuscript beside those its flow holds (issue 189; specification
/// `flow-environments`): the theorem-like ones, the proofs, the algorithms, the figures and the tables.
///
/// This finds them, pairs them and compares their bodies. What is done with an environment that
/// differs, or that only one side has, is for the author to decide.
enum FlowEnvironments {
    typealias Chars = [Character]

    /// An environment, of the manuscript or of the flow.
    struct Item: Equatable {
        /// The name in small letters without a star, such as `lemma`.
        let kind: String
        /// The other name it goes by: what `\newtheorem{lem}{Lemma}` prints for `lem`.
        let printed: String?
        var label: String?
        /// The words of its title.
        var name: String?
        /// The label of the statement a proof is of: named in its title, or else that of the
        /// statement before it.
        var proves: String?
        /// Whether `proves` is only a word after `of`, which can be no label at all (`[proof of necessity]`).
        var isLoose = false
        /// Whether `proves` is taken from the statement before the proof although its title says what it proves, in
        /// words without a reference (`Proof of Lemma 1`): it can be the proof of another.
        var isUnsure = false
        /// The body without the title and the label of the environment, and without the white space
        /// around it.
        let body: String
        /// Whether a proof after it can be its proof: it is no proof and no float.
        var isStatement = true
        /// `main.tex:12-18`, or the position id.
        let place: String
        /// The first line in its file; 0 in the flow.
        var line = 0

        var shown: String {
            let type = printed.map { $0 == kind ? kind : "\(kind) (\($0))" } ?? kind
            guard let own = label ?? name.map({ "\"\(shortened($0))\"" }) ?? proves.map({ "of \($0)" }) else { return type }
            return "\(type) \(own)"
        }

        func isOfKind(of other: Item) -> Bool {
            !Set([kind, printed].compactMap { $0 }).isDisjoint(with: [other.kind, other.printed].compactMap { $0 })
        }
    }

    /// The environments that hold a figure, a table or an algorithm, and what each is. The list is closed.
    static let floats = ["figure": "figure", "wrapfigure": "figure", "sidewaysfigure": "figure", "table": "table", "wraptable": "table",
                         "sidewaystable": "table", "longtable": "table", "algorithm": "algorithm", "algorithm2e": "algorithm"]
    /// The commands that declare a theorem-like environment.
    private static let declarers: Set<String> = ["newtheorem", "spnewtheorem", "declaretheorem", "newtcbtheorem"]

    /// `lemma` for `lemma*`.
    static func kind(_ name: String) -> String {
        let small = name.lowercased()
        return small.last == "*" ? String(small.dropLast()) : small
    }

    fileprivate static func shortened(_ text: String) -> String { text.count > 40 ? text.prefix(39) + "…" : text }

    // MARK: the manuscript

    /// What a manuscript declares of an environment.
    struct Declaration: Equatable {
        /// The name it prints, in small letters.
        let printed: String
        /// For `\newtcbtheorem`, whose environments take a title and a label: what is put before the label.
        var prefix: String?
    }

    /// The text as TeX reads it: without what `\iffalse` or `\if0` switches off and without what follows
    /// `\endinput` or `\end{document}`. A command inside a definition is not carried out there, and an
    /// `\iffalse` that nothing closes hides nothing.
    static func visible(_ source: Audit.Piece) -> Audit.Piece {
        let code = source.chars
        var hidden: [Range<Int>] = []
        var from = 0
        var endless: Set<Int> = []
        for command in LatexText.commands(code) where command.start >= from {
            if let end = endOfDefinition(code, command) {
                from = end
                continue
            }
            switch command.name {
            case "endinput":
                hidden.append(command.start..<code.count)
                from = code.count
            case "end":
                guard let (name, _) = LatexText.environmentName(code, from: command.end), name == "document" else { continue }
                hidden.append(command.start..<code.count)
                from = code.count
            case "iffalse", "if":
                if command.name == "if", !LatexReading.isNeverTrue(code, at: command.end) { continue }
                let end = LatexReading.endOfConditional(code, from: command.end, unclosed: &endless)
                guard end > command.end else { continue }
                hidden.append(command.start..<end)
                from = end
            default: continue
            }
        }
        var piece = Audit.Piece()
        var at = 0
        for range in hidden + [code.count..<code.count] {
            piece.chars += code[at..<range.lowerBound]
            piece.offsets += source.offsets[at..<range.lowerBound]
            at = range.upperBound
        }
        return piece
    }

    /// The commands that bring in a file.
    private static let inclusions: Set<String> = ["input", "include", "InputIfFileExists", "import", "subimport", "inputfrom", "subinputfrom",
                                                  "includefrom", "subincludefrom", "subfile", "subfileinclude", "includestandalone"]

    /// Each file of a manuscript as TeX reads it, and the lines of it on which a file is brought in. A file is empty
    /// here when every command that brings it in stands where TeX passes over it.
    static func visible(_ manuscript: Audit.Manuscript) -> [(piece: Audit.Piece, inclusions: Set<Int>)] {
        /// A name as a path from the directory of the main file.
        func place(_ name: String) -> String {
            let path = URL(fileURLWithPath: "/" + name.trimmingCharacters(in: .whitespacesAndNewlines)).standardizedFileURL.path
            return path.hasSuffix(".tex") ? path : path + ".tex"
        }
        let indices = Dictionary(manuscript.order.files.enumerated().map { (place($1), $0) }, uniquingKeysWith: { first, _ in first })
        var found = manuscript.sources.map { _ in (piece: Audit.Piece(), inclusions: Set<Int>()) }
        var waiting = [0], seen: Set = [0]
        while let index = waiting.popLast() {
            let source = manuscript.sources[index], piece = visible(source.code)
            let commands = LatexText.commands(piece.chars).filter { inclusions.contains($0.name) }
            found[index] = (piece, Set(commands.map { source.line(of: piece.offsets[$0.start]) }))
            for command in commands {
                guard let name = LatexReading.firstBraced(piece.chars, from: command.end),
                      let next = indices[place(LatexText.content(piece.chars, name.range))], seen.insert(next).inserted else { continue }
                waiting.append(next)
            }
        }
        return found
    }

    /// Where the definition that begins with the command ends; nil when the command makes none.
    private static func endOfDefinition(_ code: Chars, _ command: (start: Int, name: String, end: Int)) -> Int? {
        let start = command.end < code.count && code[command.end] == "*" ? command.end + 1 : command.end
        let end: Int
        switch command.name {
        case "def", "gdef", "edef", "xdef": end = LatexReading.endOfDefinition(code, from: start)
        case "let", "newcommand", "renewcommand", "providecommand", "DeclareRobustCommand", "DeclareMathOperator":
            end = LatexReading.endOfArguments(code, from: start, count: 2)
        case "NewDocumentCommand", "RenewDocumentCommand", "ProvideDocumentCommand", "DeclareDocumentCommand",
             "newenvironment", "renewenvironment", "provideenvironment":
            end = LatexReading.endOfArguments(code, from: start, count: 3)
        case "NewDocumentEnvironment", "RenewDocumentEnvironment", "ProvideDocumentEnvironment", "DeclareDocumentEnvironment":
            end = LatexReading.endOfArguments(code, from: start, count: 4)
        default: return nil
        }
        return end > start ? end : nil
    }

    /// Where the `\end` of the environment whose content starts at `start` is, and the index after it. One inside a
    /// definition ends nothing.
    private static func endOfEnvironment(_ code: Chars, _ name: String, from start: Int) -> (start: Int, after: Int)? {
        var depth = 1, from = start
        for command in LatexText.commands(Chars(code[start...])).map({ (start: $0.start + start, name: $0.name, end: $0.end + start) }) where command.start >= from {
            if let end = endOfDefinition(code, command) {
                from = end
                continue
            }
            guard command.name == "begin" || command.name == "end",
                  let (found, after) = LatexText.environmentName(code, from: command.end), found == name else { continue }
            depth += command.name == "begin" ? 1 : -1
            if depth == 0 { return (command.start, after) }
        }
        return nil
    }

    /// The environments that the manuscript declares, by the name after `\begin`.
    static func declared(_ codes: [Chars]) -> [String: Declaration] {
        var found: [String: Declaration] = [:]
        for code in codes {
            for command in LatexText.commands(code) where declarers.contains(command.name) {
                guard let first = LatexReading.firstBraced(code, from: command.end) else { continue }
                var printed: String?, prefix: String?
                if command.name == "declaretheorem" {
                    printed = LatexText.group(code, at: LatexText.skipSpace(code, from: command.end)).flatMap { keys(LatexText.content(code, $0.range))["name"] }
                } else if let second = LatexReading.firstBraced(code, from: first.end) {
                    printed = LatexText.content(code, second.range)
                    if command.name == "newtcbtheorem", let options = LatexReading.firstBraced(code, from: second.end) {
                        prefix = LatexReading.firstBraced(code, from: options.end).map { LatexText.content(code, $0.range).trimmingCharacters(in: .whitespaces) } ?? ""
                    }
                }
                for name in LatexText.content(code, first.range).split(separator: ",") {
                    let name = name.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { found[name] = Declaration(printed: squeezed(printed ?? name).lowercased(), prefix: prefix) }
                }
            }
        }
        return found
    }

    /// The keys `name` (also written `title`), `label` and `label*` of an option such as `[name=Fares, label=lem:a]`.
    /// A key begins the option or follows a comma outside braces.
    static func keys(_ option: String) -> [String: String] {
        var parts: [String] = [""]
        var braces = 0
        for character in option {
            if character == "{" { braces += 1 }
            if character == "}" { braces -= 1 }
            if character == ",", braces == 0 { parts.append("") } else { parts[parts.count - 1].append(character) }
        }
        var found: [String: String] = [:]
        for part in parts {
            guard let match = part.wholeMatch(of: #/\s*(name|title|label\*?)\s*=([\s\S]*)/#) else { continue }
            let key = match.output.1 == "title" ? "name" : match.output.1.hasPrefix("label") ? "label" : "name"
            found[key] = title(String(match.output.2))
        }
        return found
    }

    /// A title with one space for each run of white space, without the braces around the whole of it, which only
    /// keep a bracket in it from ending it.
    static func title(_ text: String) -> String {
        let text = squeezed(text), chars = Chars(text)
        guard chars.first == "{", let group = LatexText.group(chars, at: 0), group.end == chars.count else { return text }
        return squeezed(LatexText.content(chars, group.range))
    }

    /// The usual short forms of names, and what they stand for.
    static let short = ["thm": "theorem", "lem": "lemma", "prop": "proposition", "cor": "corollary", "coro": "corollary", "def": "definition",
                        "defn": "definition", "defi": "definition", "rem": "remark", "rmk": "remark", "conj": "conjecture", "asm": "assumption",
                        "assum": "assumption", "ex": "example", "exm": "example", "exam": "example"]

    /// The names that count without a declaration, since a class or a package can declare them: the common
    /// ones and their usual short forms.
    static let known = Set(TheoremEnvironments.fallback + TheoremEnvironments.environmentWords
                           + short.keys)

    /// The environments that LaTeX and the packages in common use have for other things. The list only says which
    /// names are not worth a line when they are passed over.
    static let ordinary = Set("""
        document abstract equation align gather multline flalign alignat eqnarray displaymath math split aligned gathered alignedat cases \
        dcases rcases array matrix pmatrix bmatrix vmatrix smallmatrix subequations itemize enumerate description list trivlist quote quotation \
        verse center flushleft flushright minipage tabular tabularx tabulary threeparttable tablenotes subfigure subtable tikzpicture scope axis \
        picture verbatim lstlisting minted comment filecontents thebibliography appendices titlepage frontmatter keyword keywords multicols \
        landscape spacing doublespace onehalfspace singlespace algorithmic adjustbox small footnotesize scriptsize tiny large savenotes \
        acknowledgments acknowledgements frontmatter highlights graphicalabstract
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// What the opening of an environment says, and where its body starts.
    private struct Opening {
        var type: String
        var title: String?
        var label: String?
        var start: Int
        var isFloat = false
    }

    /// Reads what follows `\begin{name}` at `after`.
    private static func opening(_ code: Chars, _ name: String, from after: Int, declared: [String: Declaration]) -> Opening? {
        var found = Opening(type: name, start: after)
        // \begin{restatable}[title]{theorem}{again}
        if kind(name) == "restatable" {
            if let option = option(code, at: found.start) { found.title = option.text; found.start = option.end }
            guard let first = LatexReading.firstBraced(code, from: found.start), let second = LatexReading.firstBraced(code, from: first.end) else { return nil }
            found.type = LatexText.content(code, first.range).trimmingCharacters(in: .whitespaces)
            found.start = second.end
        }
        let base = kind(found.type), declaration = declared[found.type]
        found.isFloat = declaration == nil && floats[base] != nil
        if found.isFloat {
            found.start = endOfPlacement(code, base, from: found.start)
        } else if let prefix = declaration?.prefix {
            if let option = option(code, at: found.start) { found.start = option.end }
            if let first = LatexReading.firstBraced(code, from: found.start), let second = LatexReading.firstBraced(code, from: first.end) {
                found.title = LatexText.content(code, first.range)
                let given = LatexText.content(code, second.range).trimmingCharacters(in: .whitespaces)
                if !given.isEmpty { found.label = prefix.isEmpty ? given : "\(prefix):\(given)" }
                found.start = second.end
            }
        } else if found.title == nil, let option = option(code, at: found.start) {
            found.title = option.text
            found.start = option.end
        }
        if let given = found.title.map(keys), !given.isEmpty {
            found.title = given["name"]
            found.label = found.label ?? given["label"]
        }
        found.title = found.title.map(title).flatMap { $0.isEmpty ? nil : $0 }
        return found
    }

    /// The environments of a file, those without an end, and the names that were passed over.
    static func read(_ source: Audit.Source, _ piece: Audit.Piece, shown: String, declared: [String: Declaration], used: Set<String>)
        -> (items: [Item], unclosed: [(name: String, line: Int)], others: [String]) {
        let code = piece.chars, offsets = piece.offsets
        var items: [Item] = []
        var unclosed: [(name: String, line: Int)] = []
        var others: [String] = []
        var from = 0
        for command in LatexText.commands(code) where command.start >= from {
            if let end = endOfDefinition(code, command) {
                from = end
                continue
            }
            guard command.name == "begin", let (name, after) = LatexText.environmentName(code, from: command.end),
                  let opening = opening(code, name, from: after, declared: declared) else { continue }
            let line = source.line(of: offsets[command.start])
            let base = kind(opening.type), declaration = declared[opening.type]
            guard declaration != nil || known.contains(base) || floats[base] != nil || used.contains(opening.type) else {
                if !ordinary.contains(base) { others.append(opening.type) }
                continue
            }
            guard let close = endOfEnvironment(code, name, from: opening.start) else {
                unclosed.append((name, line))
                continue
            }
            // The text as written, comments included: from the character after the opening to the \end.
            let raw = String(source.text[(offsets[opening.start - 1] + 1)..<offsets[close.start]])
            let found = cleaned(raw, base == "proof" ? .proof : opening.isFloat ? .float : .statement, given: opening.label)
            items.append(Item(kind: opening.isFloat ? floats[base]! : base, printed: declaration?.printed ?? short[base],
                              label: opening.label ?? found.label, name: opening.title, proves: base == "proof" ? opening.title.flatMap(target) : nil,
                              body: found.body, isStatement: !opening.isFloat && base != "proof",
                              place: "\(shown):\(line)-\(source.line(of: offsets[close.start]))", line: line))
        }
        return (items, unclosed, others)
    }

    /// The bracketed option right after an opening, white space before it left out unless an empty line is in it.
    private static func option(_ code: Chars, at start: Int) -> (text: String, end: Int)? {
        let at = LatexText.skipSpace(code, from: start)
        guard at < code.count, code[at] == "[", code[start..<at].filter({ $0 == "\n" }).count < 2,
              let group = LatexText.group(code, at: at) else { return nil }
        return (LatexText.content(code, group.range), group.end)
    }

    /// The index after what says where a float stands: `[ht]`, and for `wrapfigure` and `wraptable` `{r}{3cm}` too.
    private static func endOfPlacement(_ code: Chars, _ base: String, from start: Int) -> Int {
        if base.hasPrefix("wrap") { return LatexReading.endOfArguments(code, from: start, count: 2) }
        return option(code, at: start)?.end ?? start
    }

    /// The label of the statement that the title of a proof names by a reference: `Proof of Lemma~\ref{lem:fare}`. A
    /// title that mentions a statement in another way (`Proof, using Lemma~\ref{lem:day}`, `Proof of the claim by
    /// \cref{lem:day}`) names none, and one without a reference (`Proof of necessity`) does not either.
    static func target(_ title: String) -> String? {
        guard let match = squeezed(title).firstMatch(of: #/^(?:[Tt]he )?(?:[Pp]roof )?of[ ~](.*?)\\(?:hyperref ?\[ ?([^\]]*[^\] ]) ?\]|[A-Za-z]*ref\*? ?\{ ?([^{},]*[^{}, ]) ?\})/#) else { return nil }
        let words = match.output.1.split { !$0.isLetter }.map { $0.lowercased() }
        guard Set(["by", "from", "using", "via", "with", "assuming", "given", "that", "when", "if"]).isDisjoint(with: words) else { return nil }
        return (match.output.2 ?? match.output.3).map { String($0) }
    }

    /// The label after `of` in the bracket of a position: `of lem:fare`, `of lemma lem:fare`, `of lem:fare, first part`.
    static func looseTarget(_ words: String) -> String? {
        let words = words.split(separator: " ").map { $0.trimmingCharacters(in: ["`", ","]) }
        guard words.first == "of", words.count > 1 else { return nil }
        if let label = words.dropFirst().first(where: { $0.contains(":") && $0.last != ":" }) { return label }
        return words.count == 2 || (words.count == 3 && known.contains(words[1].lowercased())) ? words[words.count - 1] : nil
    }

    /// Kinds of statement that are not proved, so that a proof after one is that of an earlier statement. The list is closed.
    private static let unproved: Set = ["definition", "remark", "example", "notation", "assumption", "axiom", "condition", "conjecture",
                                        "hypothesis", "postulate", "question", "problem", "exercise"]

    // MARK: the flow

    /// The bracket that begins the content of a position, without its brackets, and what follows it. A bracket in a
    /// formula or in braces is no part of the count, so that a title can hold `$[0,1)$`. Where that finds no end, as
    /// with a single `$` in the title, every bracket counts.
    private static func bracket(_ content: String) -> (head: String, rest: Chars)? {
        let text = Chars(content)
        guard text.first == "[" else { return nil }
        func end(plain: Bool) -> Int? {
            var brackets = 0, braces = 0, isMath = false, index = 0
            while index < text.count {
                switch text[index] {
                case "\\":
                    index += 1
                    if index < text.count, text[index] == "(" { isMath = !plain }
                    if index < text.count, text[index] == ")" { isMath = false }
                case "$" where !plain: isMath.toggle()
                case "{" where !plain: braces += 1
                case "}" where !plain: braces -= 1
                case "[" where !isMath && braces <= 0: brackets += 1
                case "]" where !isMath && braces <= 0:
                    brackets -= 1
                    if brackets == 0 { return index }
                default: break
                }
                index += 1
            }
            return nil
        }
        guard let close = end(plain: false) ?? end(plain: true) else { return nil }
        return (String(text[1..<close]), Chars(text[(close + 1)...]))
    }

    /// The first word of the bracket that begins the content of a position.
    static func firstWord(_ content: String) -> String? {
        bracket(content).map { String($0.head.prefix { !$0.isWhitespace && $0 != ":" }) }
    }

    /// The environment a position holds, when its content begins `[<environment> <label>: <name>]` or a
    /// shorter form of it and what stands first is a name of one, or the name it prints.
    static func item(position id: String, content: String, declared: [String: Declaration], used: Set<String> = []) -> Item? {
        guard let (head, after) = bracket(content) else { return nil }
        var word = String(head.prefix { !$0.isWhitespace && $0 != ":" })
        let printedNames = Set(declared.values.map(\.printed))
        // A printed name can have several words.
        let small = head.lowercased()
        if let long = printedNames.filter({ $0.contains(" ") && small.hasPrefix($0) }).max(by: { $0.count < $1.count }),
           small.dropFirst(long.count).first.map({ $0 == ":" || $0.isWhitespace }) ?? true {
            word = String(head.prefix(long.count))
        }
        let base = kind(word), printed = declared[word]?.printed ?? short[base]
        guard printed != nil || known.contains(base) || floats[base] != nil || printedNames.contains(base) || used.contains(word) else { return nil }
        var rest = String(head.dropFirst(word.count))
        var label: String?, name: String?
        // A label can hold a colon, so the name begins after a colon and a space.
        if let colon = rest.firstRange(of: ": ") {
            name = title(String(rest[colon.upperBound...]))
            rest = String(rest[..<colon.lowerBound])
        }
        let between = rest.trimmingCharacters(in: .whitespaces)
        let isFloat = printed == nil && floats[base] != nil && !printedNames.contains(base)
        var proves: String?, isLoose = false
        if base == "proof", let target = target(between) ?? name.flatMap(target) {
            proves = target
        } else if base == "proof", let target = looseTarget(between) {
            proves = target
            isLoose = true
        } else if !between.isEmpty {
            label = between.trimmingCharacters(in: ["`"])
        }
        var body = after
        // A body given with its \begin and \end is compared without them.
        let piece = visible(LatexText.tokenize(after).code), code = piece.chars
        let start = LatexText.skipSpace(code, from: 0)
        if let command = LatexText.commands(code).first, command.start == start, command.name == "begin",
           after[..<piece.offsets[start]].allSatisfy(\.isWhitespace), let (begun, next) = LatexText.environmentName(code, from: command.end),
           let opening = opening(code, begun, from: next, declared: declared), let end = endOfEnvironment(code, begun, from: opening.start),
           LatexText.skipSpace(code, from: end.after) == code.count {
            body = Chars(after[(piece.offsets[opening.start - 1] + 1)..<piece.offsets[end.start]])
            label = label ?? opening.label
        } else if isFloat, let place = String(after).prefixMatch(of: #/\s*\[[htbpH!]+\]/#) {
            body = Chars(after[place.output.count...])
        }
        let found = cleaned(String(body), base == "proof" ? .proof : isFloat ? .float : .statement, given: label)
        return Item(kind: isFloat ? floats[base]! : base, printed: printed, label: label ?? found.label, name: name?.isEmpty == true ? nil : name,
                    proves: proves, isLoose: isLoose, body: found.body, isStatement: !isFloat && base != "proof", place: id)
    }

    // MARK: bodies

    enum Role { case statement, proof, float }

    /// A body without the label of the environment and without the white space around it. With `given`, the label
    /// is that one. Otherwise it is the first `\label` that stands in no environment, no displayed formula and no
    /// braces; of a proof only when nothing stands before it; of a float that has none so, the first there is.
    static func cleaned(_ raw: String, _ role: Role, given: String? = nil) -> (body: String, label: String?) {
        var text = Chars(raw)
        // A comment is part of the text but holds no label.
        let piece = visible(LatexText.tokenize(text).code)
        let code = piece.chars
        typealias Label = (name: String, range: Range<Int>)
        var all: [Label] = [], outside: [Label] = []
        var environments = 0, braces = 0, isDisplayed = false, isInline = false, at = 0
        while at < code.count {
            let next = at + 1 < code.count ? code[at + 1] : " "
            switch code[at] {
            case "{": braces += 1
            case "}": braces -= 1
            case "$" where !isInline && next == "$":
                isDisplayed.toggle()
                at += 1
            case "$" where !isDisplayed: isInline.toggle()
            case "\\" where next.isLetter:
                var end = at + 1
                while end < code.count, code[end].isLetter { end += 1 }
                let word = String(code[(at + 1)..<end])
                if word == "begin" { environments += 1 }
                if word == "end" { environments -= 1 }
                let open = LatexText.skipSpace(code, from: end)
                if word == "label", open < code.count, code[open] == "{", let group = LatexText.group(code, at: open) {
                    let label = (LatexText.content(code, group.range).trimmingCharacters(in: .whitespaces), piece.offsets[at]..<(piece.offsets[group.end - 1] + 1))
                    all.append(label)
                    if environments == 0, braces == 0, !isDisplayed, role != .proof || code[..<at].allSatisfy(\.isWhitespace) { outside.append(label) }
                    end = group.end
                }
                at = end - 1
            case "\\":
                if next == "[" { isDisplayed = true }
                if next == "]" { isDisplayed = false }
                at += 1
            default: break
            }
            at += 1
        }
        let own = given.map { given in all.first { $0.name == given } } ?? (outside.first ?? (role == .float ? all.first : nil))
        guard let own else { return (trimmed(text), nil) }
        // A line that holds the label and nothing else goes with it.
        var range = own.range
        var before = range.lowerBound, after = range.upperBound
        while before > 0, text[before - 1] == " " || text[before - 1] == "\t" { before -= 1 }
        while after < text.count, text[after] == " " || text[after] == "\t" { after += 1 }
        if before == 0 || text[before - 1] == "\n", after < text.count, text[after] == "\n" { range = before..<(after + 1) }
        text.removeSubrange(range)
        return (trimmed(text), own.name)
    }

    private static func trimmed(_ text: Chars) -> String { String(text).trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The text with one space for each run of white space, and none around it.
    static func squeezed(_ text: String) -> String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    static func isEqual(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

    /// What differs besides white space: the kind, the titles when both sides give one and it is no proof, the
    /// statement a proof is of, the body
    /// from shortly before the first place. Empty when nothing does.
    static func differences(_ manuscript: Item, _ flow: Item) -> [String] {
        var found: [String] = []
        if !manuscript.isOfKind(of: flow) { found.append("the flow calls it \(flow.printed ?? flow.kind)") }
        if manuscript.kind != "proof", let one = manuscript.name, let two = flow.name, !isEqual(one, two) {
            found.append("the title is \"\(shortened(one))\", in the flow \"\(shortened(two))\"")
        }
        if manuscript.kind == "proof", !manuscript.isUnsure, !flow.isUnsure, let one = manuscript.proves, let two = flow.proves, one != two {
            found.append("it is the proof of \(one), in the flow that of \(two)")
        }
        let one = Array(squeezed(manuscript.body).unicodeScalars), two = Array(squeezed(flow.body).unicodeScalars)
        guard one != two else { return found }
        let same = zip(one, two).prefix { $0 == $1 }.count
        func excerpt(_ text: [Unicode.Scalar]) -> String {
            let from = max(0, same - 12), end = min(text.count, from + 48)
            return "\"\(from > 0 ? "…" : "")\(String(String.UnicodeScalarView(text[from..<end])))\(end < text.count ? "…" : "")\""
        }
        return found + ["first difference: the manuscript has \(excerpt(one)), the flow \(excerpt(two))"]
    }

    // MARK: pairs

    /// Which environment of the flow each environment of the manuscript is, step by step, each with what the steps
    /// before it left: the same label; two proofs of one statement; one kind and one title; one kind and one body.
    /// In each step those with the same body come first; of the others a pair is made only where there is one on
    /// each side, so that nothing is guessed. Two different labels are two environments.
    static func pairs(_ manuscript: [Item], _ flow: [Item]) -> [Int: Int] {
        var pairs: [Int: Int] = [:]
        var used: Set<Int> = []
        let ours = manuscript.map { squeezed($0.body) }, theirs = flow.map { squeezed($0.body) }
        func step(_ fits: (Item, Item) -> Bool) {
            func candidates(_ index: Int) -> [Int] { flow.indices.filter { !used.contains($0) && fits(manuscript[index], flow[$0]) } }
            for index in manuscript.indices where pairs[index] == nil {
                guard let other = candidates(index).first(where: { isEqual(ours[index], theirs[$0]) }) else { continue }
                pairs[index] = other
                used.insert(other)
            }
            let open = manuscript.indices.filter { pairs[$0] == nil }.map { ($0, candidates($0)) }
            let wanted = open.flatMap(\.1).reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
            for (index, others) in open where others.count == 1 && wanted[others[0]] == 1 {
                pairs[index] = others[0]
                used.insert(others[0])
            }
        }
        func canBe(_ a: Item, _ b: Item) -> Bool { a.isOfKind(of: b) && (a.label == nil || b.label == nil) }
        func isOfOne(_ a: Item, _ b: Item) -> Bool { a.proves == nil || b.proves == nil || a.proves == b.proves }
        step { $0.label != nil && $0.label == $1.label }
        step { canBe($0, $1) && $0.kind == "proof" && $0.proves != nil && $0.proves == $1.proves }
        step { canBe($0, $1) && isOfOne($0, $1) && $0.name != nil && $0.name == $1.name }
        for index in manuscript.indices where pairs[index] == nil {
            guard let other = flow.indices.first(where: { !used.contains($0) && canBe(manuscript[index], flow[$0]) && isEqual(ours[index], theirs[$0]) }) else { continue }
            pairs[index] = other
            used.insert(other)
        }
        return pairs
    }

    /// The items with each proof that names no statement given the label of the statement before it, those that are not
    /// proved left out. A word after `of` names one when it holds a colon, as a label does, or is one of the `labels`.
    static func withStatements(_ items: [Item], labels: Set<String>) -> [Item] {
        var last: String?
        return items.map { item in
            var item = item
            if item.kind == "proof" {
                if item.isLoose, let word = item.proves, !word.contains(":"), !labels.contains(word) {
                    item.proves = nil
                    item.isUnsure = true
                }
                if item.proves == nil {
                    item.proves = last
                    if let title = item.name, title.contains(#/\bof\b/#) { item.isUnsure = true }
                }
            } else if item.isStatement, unproved.isDisjoint(with: [item.kind, item.printed ?? ""]) {
                last = item.label
            }
            return item
        }
    }

    // MARK: macros

    /// The names of the commands in a text: letters, or one other character. An `@` counts as a letter in a
    /// definition; in the text of an article `\fare@home` can be `\fare`, so there both are named.
    static func commandNames(_ text: String, inDefinition: Bool) -> [String] {
        let text = Chars(text)
        var found: [String] = []
        var at = 0
        while at + 1 < text.count {
            guard text[at] == "\\" else { at += 1; continue }
            var end = at + 1, short: Int?
            while end < text.count, text[end].isLetter || text[end] == "@" {
                if text[end] == "@", short == nil, end > at + 1 { short = end }
                end += 1
            }
            if end == at + 1 { end += 1 }
            if let short, !inDefinition { found.append(String(text[(at + 1)..<short])) }
            found.append(String(text[(at + 1)..<end]))
            at = end
        }
        return found
    }

    /// The definitions of a manuscript by the command they give, in reading order, white space left out where a
    /// group begins or ends.
    static func macros(_ codes: [Chars]) -> [String: [String]] {
        var found: [String: [String]] = [:]
        for code in codes {
            // A definition inside another counts by itself too.
            for command in LatexText.commands(code) {
                guard let end = endOfDefinition(code, command), !command.name.lowercased().hasSuffix("environment") else { continue }
                let text = squeezed(String(code[command.start..<end])).replacing(#/ ?([{}\[\]]) ?/#) { "\($0.output.1)" }
                let names = commandNames(text, inDefinition: true)
                guard names.count > 1 else { continue }
                found[names[1], default: []].append(text)
            }
        }
        return found
    }

    /// The commands whose definition is another than before, or that use one of these.
    static func changed(_ before: [String: [String]], _ now: [String: [String]]) -> Set<String> {
        var changed = Set(before.keys).union(now.keys).filter { before[$0] != now[$0] }
        let uses = now.mapValues { definitions in Set(definitions.flatMap { commandNames($0, inDefinition: true) }) }
        while true {
            let more = uses.filter { !changed.contains($0.key) && !$0.value.isDisjoint(with: changed) }.map(\.key)
            if more.isEmpty { return changed }
            changed.formUnion(more)
        }
    }
}

extension FlowRun {
    /// `propositions flow environments`. Exit codes: 0 every environment stands on both sides with the
    /// same body; 1 something is reported; 2 the flow or a manuscript cannot be read, or an argument is wrong.
    public static func environments(directory: String, tex: String, before: String?, workingDirectory: URL) -> CommandResult {
        let read: FlowDirectory
        switch files(of: directory, workingDirectory) {
        case let .failure(failure): return refuse("environments", failure.messages)
        case let .success(found): read = found
        }
        func manuscript(_ path: String, _ option: String) throws -> Audit.Manuscript {
            guard !path.isEmpty else { throw Audit.Failure(message: "the \(option) argument is empty") }
            guard path.hasSuffix(".tex") else { throw Audit.Failure(message: "\(CiteOrder.visible(path)) is not a LaTeX file") }
            let main = resolve(path, workingDirectory).resolvingSymlinksInPath().standardizedFileURL
            return try Audit.read(root: main.deletingLastPathComponent(), rootShown: ".", main: main)
        }
        let now: Audit.Manuscript, earlier: Audit.Manuscript?
        do {
            now = try manuscript(tex, "--tex")
            earlier = try before.map { try manuscript($0, "--before") }
        } catch {
            return refuse("environments", [(error as? Audit.Failure)?.message ?? CiteOrder.visible("\(error)")])
        }

        // The manuscript, in reading order.
        let files = FlowEnvironments.visible(now)
        let codes = files.map(\.piece.chars)
        let declared = FlowEnvironments.declared(codes)
        let names = now.order.files.map { CiteOrder.visible($0) }
        let contents = FlowEnvironments.contents(read)
        // A name that begins both a position and an environment is one although nothing declares it.
        let used = Set(contents.compactMap { FlowEnvironments.firstWord($0.text) }).intersection(FlowEnvironments.begun(codes)).filter { !FlowEnvironments.ordinary.contains(FlowEnvironments.kind($0)) }
        var placed: [(position: [Int], offset: Int, item: FlowEnvironments.Item)] = []
        let unread = filesNotRead(now, files.map(\.inclusions))
        var notRead: [String] = [], others: [String] = []
        for (index, source) in now.sources.enumerated() {
            let found = FlowEnvironments.read(source, files[index].piece, shown: names[index], declared: declared, used: used)
            others += found.others
            for (offset, item) in found.items.enumerated() {
                placed.append((now.order.position(ofFileAt: index, line: item.line), offset, item))
            }
            notRead += unread[index].map { "not read | \($0)" }
            notRead += found.unclosed.map { "not read | \(names[index]):\($0.line) | \(CiteOrder.visible($0.name)) begins here and has no end in its file" }
        }
        let inOrder = placed.sorted {
            $0.position == $1.position ? $0.offset < $1.offset : ReadingOrder.precedes($0.position, $1.position)
        }.map(\.item)

        // The flow.
        let positions = contents.map { ($0, FlowEnvironments.item(position: $0.id, content: $0.text, declared: declared, used: used)) }
        let all = inOrder + positions.compactMap(\.1)
        let labels = Set(all.filter { $0.kind != "proof" }.compactMap(\.label) + all.filter { !$0.isLoose }.compactMap(\.proves))
        let texts = FlowEnvironments.withStatements(inOrder, labels: labels)
        let held = FlowEnvironments.withStatements(positions.compactMap(\.1), labels: labels)
        let brackets = positions.filter { $0.1 == nil }.compactMap { position, _ in FlowEnvironments.firstWord(position.text).map { "\(position.id) [\($0) …]" } }
        // Names that nothing says are of this kind: they are named, so that one is not missed in silence.
        let counts = others.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        let passedOver = (counts.isEmpty ? [] : ["other environments, not compared | " + counts.sorted { $0.key < $1.key }.map { "\(CiteOrder.visible($0.key)) (\($0.value))" }.joined(separator: ", ")])
            + (brackets.isEmpty ? [] : ["other brackets, not compared | " + CiteOrder.visible(brackets.joined(separator: ", "))])
        guard !texts.isEmpty || !held.isEmpty else {
            return CommandResult(stdout: passedOver + notRead + ["flow environments: version \(read.version), neither the manuscript nor the flow holds an environment"],
                                 exitCode: notRead.isEmpty ? 0 : 1)
        }

        let pairs = FlowEnvironments.pairs(texts, held)
        var report: [String] = []
        var same = 0, space = 0, differ = 0, onlyText = 0
        for (index, item) in texts.enumerated() {
            let shown = CiteOrder.visible(item.shown)
            guard let other = pairs[index].map({ held[$0] }) else {
                onlyText += 1
                let named = item.label.map { label in contents.filter { FlowEnvironments.names(label, in: $0.text) }.map(\.id) } ?? []
                report.append("only in the manuscript | \(shown) | \(item.place)" + (named.isEmpty ? "" : " | the flow names its label at \(named.joined(separator: ", "))"))
                continue
            }
            let line = "\(shown) | \(item.place) | \(other.place)"
            let differences = FlowEnvironments.differences(item, other)
            if !differences.isEmpty {
                differ += 1
                report.append("differs | \(line) | \(CiteOrder.visible(differences.joined(separator: "; ")))")
            } else if FlowEnvironments.isEqual(item.body, other.body) {
                same += 1
                report.append("same | \(line)")
            } else {
                space += 1
                report.append("white space | \(line)")
            }
        }
        let paired = Set(pairs.values)
        let onlyFlow = held.indices.filter { !paired.contains($0) }
        report += onlyFlow.map { "only in the flow | \(CiteOrder.visible(held[$0].shown)) | \(held[$0].place)" }
        var macros = 0
        if let earlier {
            let before = FlowEnvironments.visible(earlier)
            let changed = FlowEnvironments.changed(FlowEnvironments.macros(before.map(\.piece.chars)), FlowEnvironments.macros(codes))
            notRead += filesNotRead(earlier, before.map(\.inclusions)).joined().map { "not read | the earlier manuscript, \($0)" }
            for item in texts {
                let uses = Set(FlowEnvironments.commandNames(String(LatexText.tokenize(Array(item.body)).code.chars), inDefinition: false)).intersection(changed).sorted()
                guard !uses.isEmpty else { continue }
                macros += 1
                report.append("macro | \(CiteOrder.visible(item.shown)) | \(item.place) | uses \(uses.map { "\\\($0)" }.joined(separator: ", ")), whose definition is another than in the earlier manuscript")
            }
        }
        let isClean = report.count == same && notRead.isEmpty
        report += passedOver + notRead
        var last = "flow environments: version \(read.version), \(texts.count) in the manuscript, \(held.count) in the flow; "
        last += "\(same) same, \(space) but for white space, \(differ) differ(s), \(onlyText) only in the manuscript, \(onlyFlow.count) only in the flow"
        if earlier != nil { last += ", \(macros) with a changed macro" }
        if !notRead.isEmpty { last += ", \(notRead.count) place(s) not read" }
        return CommandResult(stdout: report + [last], exitCode: isClean ? 0 : 1)
    }
}

extension FlowRun {
    /// For each file, the place and the reason of each command in it that names a file the input tree lacks, on the
    /// lines on which TeX brings one in.
    static func filesNotRead(_ manuscript: Audit.Manuscript, _ inclusions: [Set<Int>]) -> [[String]] {
        Placeholders.unread(manuscript, manuscript.sources.map { Placeholders.Reading($0.lines) }).enumerated().map { index, found in
            found.filter { inclusions[index].contains($0.line) }.map {
                "\(CiteOrder.visible(manuscript.order.files[index])):\($0.line) | \(CiteOrder.visible($0.command)) names a file that this command does not read"
            }
        }
    }
}

extension FlowEnvironments {
    /// The names after `\begin` in the files.
    static func begun(_ codes: [Chars]) -> Set<String> {
        Set(codes.flatMap { code in
            LatexText.commands(code).filter { $0.name == "begin" }.compactMap { LatexText.environmentName(code, from: $0.end)?.0 }
        })
    }

    /// The content of each position, its continuation lines without the two spaces that begin them.
    static func contents(_ read: FlowDirectory) -> [(id: String, text: String)] {
        read.positions.map { position in
            let line = FlowBytes.text(read.flow.lines[position.line]) ?? ""
            // `- <id> | <role> | <content>`
            var content = String(line.split(separator: " | ", maxSplits: 2, omittingEmptySubsequences: false).last ?? "")
            for next in read.flow.lines[(position.line + 1)...] {
                guard let more = FlowBytes.text(next) else { break }
                if more.allSatisfy({ $0 == " " || $0 == "\t" }) { content += "\n"; continue }
                guard more.hasPrefix("  ") else { break }
                content += "\n" + more.dropFirst(2)
            }
            return (position.id, content)
        }
    }

    /// Whether the label stands in the text and is not a part of a longer one.
    static func names(_ label: String, in text: String) -> Bool {
        func isInside(_ character: Character?) -> Bool { character.map { $0.isLetter || $0.isNumber || "-_:.".contains($0) } ?? false }
        return text.ranges(of: label).contains { range in
            let before = range.lowerBound == text.startIndex ? nil : text[text.index(before: range.lowerBound)]
            var rest = text[range.upperBound...]
            // A period or a colon that ends a sentence is no part of a label.
            if let first = rest.first, first == "." || first == ":", !isInside(rest.dropFirst().first) { rest = "" }
            return !isInside(before) && !isInside(rest.first)
        }
    }
}
