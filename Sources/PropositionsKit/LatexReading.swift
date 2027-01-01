import Foundation

/// Where things end in LaTeX source that `LatexText` has already freed of comments.
enum LatexReading {
    /// The braced group at the next `{` after `start`, past white space, a star, a bracketed option
    /// and one command name (`\newtheorem*{rule}`, `\declaretheorem[style=x]{rule}`).
    static func firstBraced(_ code: [Character], from start: Int) -> (range: Range<Int>, end: Int)? {
        var at = start
        while at < code.count {
            if code[at].isWhitespace || code[at] == "*" { at += 1; continue }
            if code[at] == "[", let group = LatexText.group(code, at: at) { at = group.end; continue }
            return code[at] == "{" ? LatexText.group(code, at: at) : nil
        }
        return nil
    }

    /// The index after white space, unless an empty line is in it.
    private static func skipSpaceInParagraph(_ code: [Character], from start: Int) -> Int {
        let at = LatexText.skipSpace(code, from: start)
        return code[start..<at].filter { $0 == "\n" }.count > 1 ? start : at
    }

    /// The index after `count` braced arguments, with the bracketed ones before, between and right
    /// after them. A command name stands for a braced argument (`\newcommand\pier{…}`).
    static func endOfArguments(_ code: [Character], from start: Int, count: Int) -> Int {
        var end = start
        var left = count
        while true {
            let at = left > 0 ? skipSpaceInParagraph(code, from: end) : end
            guard at < code.count else { return end }
            if code[at] == "[", let group = LatexText.group(code, at: at) { end = group.end; continue }
            guard left > 0 else { return end }
            if code[at] == "{", let group = LatexText.group(code, at: at) {
                end = group.end
            } else if code[at] == "\\" || code[at] == "=", count > 1 {
                end = at + 1
                while end < code.count, code[end].isLetter { end += 1 }
                if code[at] == "=" { continue }
            } else {
                return end
            }
            left -= 1
        }
    }

    /// The index after the groups that follow without white space.
    static func endOfAdjacentGroups(_ code: [Character], from start: Int) -> Int {
        var at = start
        while at < code.count, code[at] == "[" || code[at] == "{", let group = LatexText.group(code, at: at) { at = group.end }
        return at
    }

    /// The index after `\def`'s name, its parameters and its body.
    static func endOfDefinition(_ code: [Character], from start: Int) -> Int {
        guard let open = code[start...].firstIndex(of: "{"), let group = LatexText.group(code, at: open) else { return start }
        return group.end
    }

    /// The index after `3pt plus 1pt minus 1pt`.
    static func endOfGlue(_ code: [Character], from start: Int) -> Int {
        let rest = String(code[start..<min(code.count, start + 80)])
        let length = #/^\s*=?\s*-?\s*(?:[0-9.]+\s*(?:pt|em|ex|cm|mm|in|bp|pc|sp|fill?l?|\\[A-Za-z]+)|\\[A-Za-z]+)(?:\s+(?:plus|minus)\s+-?[0-9.]+\s*(?:pt|em|ex|cm|mm|in|bp|pc|sp|fill?l?))*/#
        guard let match = rest.prefixMatch(of: length) else { return start }
        return start + match.output.count
    }

    /// Whether the `\if` whose name ends before `index` compares `0` with something else (`\if0`, `\if01`),
    /// which is a way to switch text off. `\if0\blind` asks what `\blind` stands for.
    static func isNeverTrue(_ code: [Character], at index: Int) -> Bool {
        index + 1 < code.count && code[index] == "0" && code[index + 1] != "0" && code[index + 1] != "\\"
    }

    /// The index after the `\fi` of an `\iffalse`, conditionals inside it counted; `start` when it has none. A
    /// search that comes to the end of the text leaves in `unclosed` the starts of all conditionals it found to
    /// have no end, so that the text is not searched again for each of them (issue 334).
    static func endOfConditional(_ code: [Character], from start: Int, unclosed: inout Set<Int>) -> Int {
        if unclosed.contains(start) { return start }
        var open = [(start: start, hasElse: false)]
        var isNamed = false   // after `\newif`, whose argument only looks like a conditional
        var next = start
        while let command = LatexText.command(code, from: next) {
            next = command.end
            defer { isNamed = command.name == "newif" }
            if isNamed { continue }
            if command.name == "fi" {
                open.removeLast()
                if open.isEmpty { return command.end }
            } else if command.name == "else" {
                if open.count == 1 { return command.end }
                open[open.count - 1].hasElse = true
            } else if command.name.hasPrefix("if"), command.name != "iff", command.name != "ifthenelse" {
                open.append((command.end, false))
            }
        }
        unclosed.formUnion(open.filter { !$0.hasElse }.map(\.start))
        return start
    }

    /// The `$` that closes the math that starts at `start`: outside braces, before an empty line.
    static func closingDollar(_ code: [Character], from start: Int) -> Int? {
        var braces = 0
        var at = start
        while at < code.count {
            switch code[at] {
            case "\\": at += 1
            case "{": braces += 1
            case "}":
                braces -= 1
                if braces < 0 { return nil }
            case "$" where braces == 0: return at
            case "\n" where skipSpaceInParagraph(code, from: at) == at: return nil
            default: break
            }
            at += 1
        }
        return nil
    }

    /// Where `\end{name}` of the environment whose content starts at `start` is, and the index after it.
    static func endOfEnvironment(_ code: [Character], _ name: String, from start: Int) -> (start: Int, after: Int)? {
        var depth = 1
        var at = start
        while at < code.count {
            guard code[at] == "\\" else { at += 1; continue }
            var end = at + 1
            while end < code.count, code[end].isLetter { end += 1 }
            let word = String(code[(at + 1)..<end])
            if word == "begin" || word == "end", let (found, after) = LatexText.environmentName(code, from: end), found == name {
                depth += word == "begin" ? 1 : -1
                if depth == 0 { return (at, after) }
                at = after
                continue
            }
            at = max(end, at + 2)
        }
        return nil
    }

    /// Whether the command at `start` is the one a definition names, not a use of it.
    static func isDefined(_ code: [Character], at start: Int) -> Bool {
        var at = start - 1
        while at >= 0, code[at] == "{" || code[at] == "*" || code[at].isWhitespace { at -= 1 }
        var first = at
        while first >= 0, code[first].isLetter { first -= 1 }
        guard first >= 0, first < at, code[first] == "\\" else { return false }
        return definers.contains(String(code[(first + 1)...at]))
    }

    /// Commands after which the name of the command they define stands.
    static let definers: Set<String> = [
        "newcommand", "renewcommand", "providecommand", "DeclareRobustCommand", "def", "gdef", "edef", "xdef", "let",
        "NewDocumentCommand", "RenewDocumentCommand", "ProvideDocumentCommand", "DeclareDocumentCommand",
    ]

    /// The name that `\let\name=` or `\newcommand\name` before `start` gives the command there.
    static func alias(_ code: [Character], of start: Int) -> String? {
        func back(_ index: Int) -> Int {
            var at = index
            while at >= 0, code[at].isWhitespace { at -= 1 }
            return at
        }
        var last = back(start - 1)
        if last >= 0, code[last] == "=" { last = back(last - 1) }
        var first = last
        while first >= 0, code[first].isLetter { first -= 1 }
        guard first >= 0, first < last, code[first] == "\\", isDefined(code, at: first) else { return nil }
        return String(code[(first + 1)...last])
    }

    /// Where what prints nothing at the end of math starts: white space, a closing brace, a spacing command,
    /// `\nonumber` and the like, or `\label`, `\tag` or `\end` with its argument. Nil when something else ends it.
    private static func startOfUnprinted(_ text: ArraySlice<Character>) -> Int? {
        /// The index of the backslash of one of the commands, when its name ends the text before `end`.
        func command(_ names: Set<String>, before end: Int) -> Int? {
            guard let start = text[..<end].lastIndex(where: { !$0.isLetter }), text[start] == "\\" else { return nil }
            return names.contains(String(text[(start + 1)..<end])) ? start : nil
        }
        guard let last = text.last else { return nil }
        let index = text.endIndex - 1
        if "\\,;:! ".contains(last), text[..<index].last == "\\" { return index - 1 }
        if last.isWhitespace { return index }
        guard last == "}" else { return command(["nonumber", "notag", "qedhere", "quad", "qquad"], before: text.endIndex) }
        guard let brace = text[..<index].lastIndex(where: { $0 == "{" || $0 == "}" }), text[brace] == "{" else { return index }
        func beforeSpace(_ end: Int) -> Int { text[..<end].lastIndex { !$0.isWhitespace }.map { $0 + 1 } ?? text.startIndex }
        let end = beforeSpace(brace)
        if let start = command(["label", "tag", "end"], before: end) { return start }
        return text[..<end].last == "*" ? command(["tag"], before: end - 1) ?? index : index
    }

    /// Whether math ends with a period once what prints nothing after it is taken away. The period
    /// of `\right.` is a delimiter that is not there.
    static func endsWithPeriod(_ content: ArraySlice<Character>) -> Bool {
        var rest = content
        while let start = startOfUnprinted(rest) { rest = rest[..<start] }
        guard rest.last == "." else { return false }
        return String(rest).firstMatch(of: #/\\(?:right|left|middle|[bB]igg?[lrm]?)\s*\.$/#) == nil
    }
}
