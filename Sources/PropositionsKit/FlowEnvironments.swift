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
        /// The body without the title and the label of the environment, and without the white space
        /// around it.
        let body: String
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

    private static func shortened(_ text: String) -> String { text.count > 40 ? text.prefix(39) + "…" : text }

    // MARK: the manuscript

    /// The environments that the manuscript declares, by the name after `\begin`, each with the name it prints.
    static func declared(_ codes: [Chars]) -> [String: String] {
        var found: [String: String] = [:]
        for code in codes {
            for command in LatexText.commands(code) where declarers.contains(command.name) {
                guard let first = LatexReading.firstBraced(code, from: command.end) else { continue }
                var printed: String?
                if command.name == "declaretheorem" {
                    let options = String(code[command.end..<first.range.lowerBound])
                    printed = options.firstMatch(of: #/(?:^|[\[,\s])(?:name|title)\s*=\s*\{?([^,\]\}]+)/#).map { String($0.output.1) }
                } else {
                    printed = LatexReading.firstBraced(code, from: first.end).map { LatexText.content(code, $0.range) }
                }
                for name in LatexText.content(code, first.range).split(separator: ",") {
                    let name = name.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { found[name] = kind((printed ?? name).trimmingCharacters(in: .whitespacesAndNewlines)) }
                }
            }
        }
        return found
    }

    /// The names a manuscript that does not declare them, because its class does, may use.
    static let known = Set(TheoremEnvironments.fallback + TheoremEnvironments.environmentWords)

    /// Where the definitions of a file stand: an environment begun inside one is not there.
    static func definitions(_ code: Chars) -> [(name: String, text: String, range: Range<Int>)] {
        var found: [(name: String, text: String, range: Range<Int>)] = []
        var from = 0
        for command in LatexText.commands(code) where command.start >= from {
            let end: Int
            switch command.name {
            case "def", "gdef", "edef", "xdef": end = LatexReading.endOfDefinition(code, from: command.end)
            case "let", "newcommand", "renewcommand", "providecommand", "DeclareRobustCommand", "DeclareMathOperator":
                end = LatexReading.endOfArguments(code, from: command.end, count: 2)
            case "NewDocumentCommand", "RenewDocumentCommand", "ProvideDocumentCommand", "DeclareDocumentCommand",
                 "newenvironment", "renewenvironment":
                end = LatexReading.endOfArguments(code, from: command.end, count: 3)
            default: continue
            }
            guard end > command.end else { continue }
            from = end
            // The name the definition gives: the first command after it, or the name of the environment.
            let given = Chars(code[command.end..<end])
            let name = LatexText.commands(given).first.map(\.name)
            let text = squeezed(String(code[command.start..<end]))
            found.append((command.name.hasSuffix("environment") ? "" : name ?? "", text, command.start..<end))
        }
        return found
    }

    /// An environment of a file, and where its body stands in the text.
    static func read(_ source: Audit.Source, shown: String, passed: IndexSet, declared: [String: String])
        -> (items: [Item], unclosed: [(name: String, line: Int)]) {
        let code = source.code.chars, offsets = source.code.offsets
        let defined = definitions(code)
        var items: [Item] = []
        var unclosed: [(name: String, line: Int)] = []
        var next = 0
        for command in LatexText.commands(code) where command.name == "begin" {
            while next < defined.count, defined[next].range.upperBound <= command.start { next += 1 }
            if next < defined.count, defined[next].range.contains(command.start) { continue }
            guard let (name, after) = LatexText.environmentName(code, from: command.end) else { continue }
            let line = source.line(of: offsets[command.start])
            guard !passed.contains(line) else { continue }
            var type = name, start = after
            let own = kind(name)
            // \begin{restatable}[title]{theorem}{again}
            var title: String?
            if own == "restatable" {
                if let option = option(code, at: start) { title = option.text; start = option.end }
                guard let first = LatexReading.firstBraced(code, from: start), let second = LatexReading.firstBraced(code, from: first.end) else { continue }
                type = LatexText.content(code, first.range)
                start = second.end
            }
            let base = kind(type)
            guard declared[type] != nil || known.contains(base) || floats[base] != nil else { continue }
            guard let close = LatexReading.endOfEnvironment(code, name, from: start) else {
                unclosed.append((name, line))
                continue
            }
            let isFloat = declared[type] == nil && floats[base] != nil
            if !isFloat, title == nil, let option = option(code, at: start) { title = option.text; start = option.end }
            // The text as written, comments included: from the character after the opening to the \end.
            let raw = String(source.text[(offsets[start - 1] + 1)..<offsets[close.start]])
            let found = cleaned(raw, isFloat: isFloat)
            items.append(Item(kind: isFloat ? floats[base]! : base, printed: declared[type], label: found.label, name: title.map(squeezed),
                              proves: base == "proof" ? title.flatMap(target) : nil, body: found.body,
                              place: "\(shown):\(line)-\(source.line(of: offsets[close.start]))", line: line))
        }
        return (items, unclosed)
    }

    /// The bracketed title right after an opening, white space before it left out unless an empty line is in it.
    private static func option(_ code: Chars, at start: Int) -> (text: String, end: Int)? {
        let at = LatexText.skipSpace(code, from: start)
        guard at < code.count, code[at] == "[", code[start..<at].filter({ $0 == "\n" }).count < 2,
              let group = LatexText.group(code, at: at) else { return nil }
        return (LatexText.content(code, group.range), group.end)
    }

    /// The label that a title such as `Proof of Lemma~\ref{lem:fare}` or `of lem:fare` names.
    static func target(_ title: String) -> String? {
        if let match = title.firstMatch(of: #/\\[A-Za-z]*ref\*?\s*\{([^{},]+)\}/#) { return match.output.1.trimmingCharacters(in: .whitespaces) }
        return title.wholeMatch(of: #/(?:[Pp]roof\s+)?of\s+(?:[A-Za-z]+\s+)?(\S+:\S+)\s*/#).map { String($0.output.1) }
    }

    // MARK: the flow

    /// The environment a position holds, when its content begins `[<environment> <label>: <name>]` or a
    /// shorter form of it and the first word is a name of one.
    static func item(position id: String, content: String, declared: [String: String]) -> Item? {
        let text = Chars(content)
        guard text.first == "[" else { return nil }
        var depth = 0
        guard let close = text.indices.first(where: { index in
            if text[index] == "[" { depth += 1 }
            if text[index] == "]" { depth -= 1 }
            return depth == 0
        }) else { return nil }
        let head = String(text[1..<close])
        let word = String(head.prefix { !$0.isWhitespace && $0 != ":" })
        let base = kind(word)
        let printed = declared[word]
        guard printed != nil || known.contains(base) || floats[base] != nil || declared.values.contains(base) else { return nil }
        var rest = String(head.dropFirst(word.count))
        var label: String?, name: String?
        // A label can hold a colon, so the name begins after a colon and a space.
        if let colon = rest.firstRange(of: ": ") {
            name = squeezed(String(rest[colon.upperBound...]))
            rest = String(rest[..<colon.lowerBound])
        }
        let between = rest.trimmingCharacters(in: .whitespaces)
        let isFloat = printed == nil && floats[base] != nil
        var proves: String?
        if base == "proof", let target = target(between) ?? name.flatMap(target) {
            proves = target
        } else if !between.isEmpty {
            label = between.hasPrefix("`") && between.hasSuffix("`") && between.count > 2 ? String(between.dropFirst().dropLast()) : between
        }
        var body = Chars(text[(close + 1)...])
        // A body given with its \begin and \end is compared without them.
        let start = LatexText.skipSpace(body, from: 0)
        if let command = LatexText.commands(body).first, command.start == start, command.name == "begin",
           let (name, after) = LatexText.environmentName(body, from: command.end), let end = LatexReading.endOfEnvironment(body, name, from: after),
           LatexText.skipSpace(body, from: end.after) == body.count {
            body = Chars(body[(isFloat ? after : option(body, at: after)?.end ?? after)..<end.start])
        }
        let found = cleaned(String(body), isFloat: isFloat)
        return Item(kind: isFloat ? floats[base]! : base, printed: printed, label: label ?? found.label, name: name?.isEmpty == true ? nil : name,
                    proves: proves, body: found.body, place: id)
    }

    // MARK: bodies

    /// A body without the label of the environment and without the white space around it. The label is
    /// the first that stands in no environment inside it; of a figure, a table or an algorithm that has
    /// none so, the first there is.
    static func cleaned(_ raw: String, isFloat: Bool) -> (body: String, label: String?) {
        var text = Chars(raw)
        var depth = 0
        var first: (name: String, range: Range<Int>)?, own: (name: String, range: Range<Int>)?
        // A comment is part of the text but holds no label.
        let code = LatexText.tokenize(text).code
        for command in LatexText.commands(code.chars) {
            switch command.name {
            case "begin": depth += 1
            case "end": depth -= 1
            case "label":
                let at = LatexText.skipSpace(code.chars, from: command.end)
                guard let group = LatexText.group(code.chars, at: at), code.chars[at] == "{" else { continue }
                let found = (LatexText.content(code.chars, group.range).trimmingCharacters(in: .whitespaces),
                             code.offsets[command.start]..<(code.offsets[group.end - 1] + 1))
                if first == nil { first = found }
                if own == nil, depth == 0 { own = found }
            default: break
            }
        }
        guard let label = own ?? (isFloat ? first : nil) else { return (trimmed(text), nil) }
        // A line that holds the label and nothing else goes with it.
        var range = label.range
        var before = range.lowerBound, after = range.upperBound
        while before > 0, text[before - 1] == " " || text[before - 1] == "\t" { before -= 1 }
        while after < text.count, text[after] == " " || text[after] == "\t" { after += 1 }
        if before == 0 || text[before - 1] == "\n", after < text.count, text[after] == "\n" { range = before..<(after + 1) }
        text.removeSubrange(range)
        return (trimmed(text), label.name)
    }

    private static func trimmed(_ text: Chars) -> String { String(text).trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The text with one space for each run of white space, and none around it.
    static func squeezed(_ text: String) -> String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    /// The two bodies from shortly before the first character in which they differ.
    static func difference(_ manuscript: String, _ flow: String) -> String {
        let one = Chars(squeezed(manuscript)), two = Chars(squeezed(flow))
        let same = zip(one, two).prefix { $0 == $1 }.count
        func excerpt(_ text: Chars) -> String {
            let from = max(0, same - 12)
            let part = String(text[from..<min(text.count, from + 48)])
            return "\"\(from > 0 ? "…" : "")\(part)\(from + 48 < text.count ? "…" : "")\""
        }
        return "first difference: the manuscript has \(excerpt(one)), the flow \(excerpt(two))"
    }

    // MARK: pairs

    /// Which environment of the flow each environment of the manuscript is: the one with its label; of those
    /// left on both sides, the proof of the same statement; then the one of the same kind with the same title;
    /// then the one of the same kind with the same body. Each is used once, and nothing else makes a pair.
    static func pairs(_ manuscript: [Item], _ flow: [Item]) -> [Int: Int] {
        var pairs: [Int: Int] = [:]
        var used: Set<Int> = []
        func pair(where isSame: (Item, Item) -> Bool) {
            for (index, item) in manuscript.enumerated() where pairs[index] == nil {
                guard let other = flow.indices.first(where: { !used.contains($0) && isSame(item, flow[$0]) }) else { continue }
                pairs[index] = other
                used.insert(other)
            }
        }
        pair { $0.label != nil && $0.label == $1.label }
        // Two different labels are two environments.
        func canBe(_ a: Item, _ b: Item) -> Bool { a.isOfKind(of: b) && (a.label == nil || b.label == nil) }
        pair { canBe($0, $1) && $0.kind == "proof" && $0.proves != nil && $0.proves == $1.proves }
        pair { canBe($0, $1) && $0.kind != "proof" && $0.name != nil && $0.name == $1.name }
        pair { canBe($0, $1) && !$0.body.isEmpty && squeezed($0.body) == squeezed($1.body) }
        return pairs
    }

    /// The items with each proof that names no statement given the label of the statement before it.
    static func withStatements(_ items: [Item]) -> [Item] {
        var last: String?
        return items.map { item in
            var item = item
            if item.kind == "proof" {
                if item.proves == nil { item.proves = last }
            } else if !floats.values.contains(item.kind) {
                last = item.label
            }
            return item
        }
    }

    // MARK: macros

    /// The definitions of a manuscript by the command they give, in reading order.
    static func macros(_ codes: [Chars]) -> [String: [String]] {
        var found: [String: [String]] = [:]
        for code in codes { for definition in definitions(code) where !definition.name.isEmpty { found[definition.name, default: []].append(definition.text) } }
        return found
    }

    /// The commands whose definition is another than before, or that use one of these.
    static func changed(_ before: [String: [String]], _ now: [String: [String]]) -> Set<String> {
        var changed = Set(before.keys).union(now.keys).filter { before[$0] != now[$0] }
        let uses = now.mapValues { definitions in Set(definitions.flatMap { LatexText.commands(Chars($0)).map(\.name) }) }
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
        let codes = now.sources.map(\.code.chars)
        let declared = FlowEnvironments.declared(codes)
        let names = now.order.files.map { CiteOrder.visible($0) }
        let passed = FlowMarkers.passedOver(now)
        var placed: [(position: [Int], offset: Int, item: FlowEnvironments.Item)] = []
        var notRead: [String] = []
        let filesNotRead = Placeholders.unread(now, now.sources.map { Placeholders.Reading($0.lines) })
        for (index, source) in now.sources.enumerated() {
            let found = FlowEnvironments.read(source, shown: names[index], passed: passed[index], declared: declared)
            for (offset, item) in found.items.enumerated() {
                placed.append((now.order.position(ofFileAt: index, line: item.line), offset, item))
            }
            notRead += filesNotRead[index].filter { !passed[index].contains($0.line) }
                .map { "not read | \(names[index]):\($0.line) | \(CiteOrder.visible($0.command)) names a file that this command does not read" }
            notRead += found.unclosed.map { "not read | \(names[index]):\($0.line) | \(CiteOrder.visible($0.name)) begins here and has no end in its file" }
        }
        let texts = FlowEnvironments.withStatements(placed.sorted {
            $0.position == $1.position ? $0.offset < $1.offset : ReadingOrder.precedes($0.position, $1.position)
        }.map(\.item))

        // The flow.
        var contents: [(id: String, text: String)] = []
        for position in read.positions {
            let line = FlowBytes.text(read.flow.lines[position.line]) ?? ""
            // `- <id> | <role> | <content>`
            var content = String(line.split(separator: " | ", maxSplits: 2, omittingEmptySubsequences: false).last ?? "")
            for next in read.flow.lines[(position.line + 1)...] {
                guard let more = FlowBytes.text(next) else { break }
                if more.allSatisfy({ $0 == " " || $0 == "\t" }) { content += "\n"; continue }
                guard more.hasPrefix("  ") else { break }
                content += "\n" + more.dropFirst(2)
            }
            contents.append((position.id, content))
        }
        let held = FlowEnvironments.withStatements(contents.compactMap { FlowEnvironments.item(position: $0.id, content: $0.text, declared: declared) })
        guard !texts.isEmpty || !held.isEmpty else {
            return CommandResult(stdout: notRead + ["flow environments: version \(read.version), neither the manuscript nor the flow holds an environment"],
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
            if item.body.utf8.elementsEqual(other.body.utf8) {
                same += 1
                report.append("same | \(line)")
            } else if FlowEnvironments.squeezed(item.body).utf8.elementsEqual(FlowEnvironments.squeezed(other.body).utf8) {
                space += 1
                report.append("white space | \(line)")
            } else {
                differ += 1
                report.append("differs | \(line) | \(CiteOrder.visible(FlowEnvironments.difference(item.body, other.body)))")
            }
        }
        let used = Set(pairs.values)
        let onlyFlow = held.indices.filter { !used.contains($0) }
        report += onlyFlow.map { "only in the flow | \(CiteOrder.visible(held[$0].shown)) | \(held[$0].place)" }
        var macros = 0
        if let earlier {
            let changed = FlowEnvironments.changed(FlowEnvironments.macros(earlier.sources.map(\.code.chars)), FlowEnvironments.macros(codes))
            for item in texts {
                let uses = Set(LatexText.commands(LatexText.tokenize(Array(item.body)).code.chars).map(\.name)).intersection(changed).sorted()
                guard !uses.isEmpty else { continue }
                macros += 1
                report.append("macro | \(CiteOrder.visible(item.shown)) | \(item.place) | uses \(uses.map { "\\\($0)" }.joined(separator: ", ")), whose definition is another than in the earlier manuscript")
            }
        }
        report += notRead
        var last = "flow environments: version \(read.version), \(texts.count) in the manuscript, \(held.count) in the flow; "
        last += "\(same) same, \(space) but for white space, \(differ) differ(s), \(onlyText) only in the manuscript, \(onlyFlow.count) only in the flow"
        if earlier != nil { last += ", \(macros) with a changed macro" }
        if !notRead.isEmpty { last += ", \(notRead.count) place(s) not read" }
        return CommandResult(stdout: report + [last], exitCode: report.count == same ? 0 : 1)
    }
}

extension FlowEnvironments {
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
