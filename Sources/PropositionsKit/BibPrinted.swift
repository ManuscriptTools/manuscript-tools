import Foundation

/// What the entries of BibTeX files print, as far as the files say it: each entry with the names of `@string`
/// replaced by what they stand for, followed by the entries it inherits from (`crossref`, and `xdata` of
/// biblatex) and by the members of an `@set`. A judgment of an entry was made for this text (issue 50): the same words in the entry can print
/// another journal or another year.
struct BibPrinted {
    /// The value of each name, as it is written, delimiters included; the names in it are replaced.
    private var strings: [String: String] = [:]
    /// The names that the file being read defines somewhere, for one that is used before its definition.
    private var later: [String: String] = [:]
    private var entries: [(key: String, text: String, parents: [String])] = []

    /// Takes the next file: its entries, and the bodies of its `@string`, each with the number of entries before it.
    mutating func take(_ text: [Character], _ found: [(key: String, offset: Int)], strings bodies: [(body: Range<Int>, before: Int)]) {
        var left = bodies[...]
        func define(_ body: Range<Int>) {
            guard let equals = text[body].firstIndex(of: "=") else { return }
            let name = String(text[body.lowerBound..<equals]).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            strings[name] = AuditCitations.collapsed(expanded(text, equals..<body.upperBound).dropFirst())
        }
        // An entry is read with the names that are defined before it; one defined later is better than none.
        let before = strings
        for item in bodies { define(item.body) }
        (later, strings) = (strings, before)
        for (index, item) in zip(found, BibFile.records(text)).enumerated() {
            while let next = left.first, next.before <= index { define(next.body); left.removeFirst() }
            let open = text[item.0.offset...].firstIndex { $0 == "{" || $0 == "(" }!
            let end = AuditCitations.record(text, at: open)?.end ?? text.count
            let written = AuditCitations.collapsed(expanded(text, item.0.offset..<end, from: open + 1))
            // Read from the text with the names replaced, so that `crossref = name` is followed too.
            let fields = BibFile.records(Array(written)).first?.fields ?? item.1.fields
            let parents = ["crossref", "xdata", "entryset"].compactMap { fields[$0] }.flatMap { $0.split(separator: ",") }
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            entries.append((item.0.key, written, parents))
        }
        for item in left { define(item.body) }
    }

    /// A stretch of a file with each name of `@string` in a value replaced. Values are read from `from` on.
    private func expanded(_ text: [Character], _ range: Range<Int>, from: Int? = nil) -> [Character] {
        var out = Array(text[range.lowerBound..<(from ?? range.lowerBound)])
        var index = from ?? range.lowerBound, depth = 0, isQuoted = false, isValue = false
        while index < range.upperBound {
            let ch = text[index]
            if depth == 0, !isQuoted {
                if ch == "=" || ch == "#" { isValue = true } else if ch == "," { isValue = false }
                if isValue, !ch.isWhitespace, !ch.isNumber, !"{}()\",#=".contains(ch) {
                    let start = index
                    while index < range.upperBound, !text[index].isWhitespace, !"{}()\",#=".contains(text[index]) { index += 1 }
                    let name = String(text[start..<index])
                    out += Array(strings[name.lowercased()] ?? later[name.lowercased()] ?? name)
                    continue
                }
            }
            if ch == "{" { depth += 1 } else if ch == "}" { depth = max(0, depth - 1) } else if ch == "\"", depth == 0 { isQuoted.toggle() }
            out.append(ch)
            index += 1
        }
        return out
    }

    /// What each entry prints, in the order in which they were taken.
    func texts() -> [String] {
        var exact: [JSONKey: Int] = [:], folded: [String: Int] = [:]
        for (index, entry) in entries.enumerated() {
            if exact[JSONKey(entry.key)] == nil { exact[JSONKey(entry.key)] = index }
            // BibTeX does not tell capitals in a `crossref` apart, biber does.
            if folded[entry.key.lowercased()] == nil { folded[entry.key.lowercased()] = index }
        }
        return entries.indices.map { index in
            var seen: Set<Int> = [index], waiting = [index], texts: [String] = []
            while let next = waiting.first {
                waiting.removeFirst()
                texts.append(entries[next].text)
                waiting += entries[next].parents.compactMap { exact[JSONKey($0)] ?? folded[$0.lowercased()] }.filter { seen.insert($0).inserted }
            }
            return texts.joined(separator: " ")
        }
    }
}
