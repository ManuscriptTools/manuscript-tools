import Foundation
import Testing
@testable import PropositionsKit

/// Three things that the ledgers were written and read with are read as the Python tools read them
/// (specification umbrella-marketplace-layout). The tools are gone; what they gave is `RecordedPython`.
struct ParityTests {
    // spec-example: umbrella-marketplace-layout / a location is read alike in both languages
    @Test
    func `A location is read alike in both languages`() throws {
        let cases = ["L12", "main.tex:L214", "main.tex:L501-L507", "parts/a.tex:L4-L9", "main.tex:12", "L0", "L9-L3",
                     "12", "L", "a b.tex:L1", "a.tex:b.tex:L1", "L1-", "L1-L2-L3", "", "../shared/defs.tex:L2",
                     "/parts/a.tex:L1", "/main.tex:L1", "L٣", "parts/a.tex:L٤-L٥", "L½", " L3\t", "\u{200B}L3",
                     "\u{FEFF}L3", "L3\u{1C}", "L3\u{A0}", "Lx", "L-1", "L 3", "l3", ".tex:L1", "a.tex:"]
        let answer = try RecordedPython.value("parse_location_v16", cases)
        let rows = try #require(answer as? [Any])
        for (raw, row) in zip(cases, rows) {
            let swift = Location.parse(raw)
            guard let triple = row as? [Any] else {
                #expect(swift == nil, "Python refuses \(raw.debugDescription), Swift reads it")
                continue
            }
            // Python maps the prefix `main.tex` to "no file"; Swift keeps it and ReadingOrder maps it.
            let file = triple[0] as? String
            #expect(swift?.start == triple[1] as? Int, "start of \(raw.debugDescription)")
            #expect(swift?.end == triple[2] as? Int, "end of \(raw.debugDescription)")
            #expect((swift?.file == "main.tex" ? nil : swift?.file) == file, "file of \(raw.debugDescription)")
        }
    }

    // spec-example: umbrella-marketplace-layout / lines are counted alike in both languages
    @Test
    func `Lines are counted alike in both languages`() throws {
        let texts = ["a\nb\nc", "a\r\nb\r\nc\r\n", "a\rb\rc", "one\u{0C}x\u{0B}two\nthree", "a\u{2028}b\nc\u{85}d\n", "", "\n\n", "x\r\n\ry"]
        let manuscript = try Manuscript(Dictionary(uniqueKeysWithValues: texts.enumerated().map { ("t\($0.offset).tex", $0.element) }))
        // The Python side is the function that refresh-prop-locations.py counted every location with.
        let answer = try RecordedPython.value("read_tex_lines", texts.indices.map { manuscript.root.appendingPathComponent("t\($0).tex").path }, key: texts)
        let rows = try #require(answer as? [[String]])
        for (text, row) in zip(texts, rows) {
            var swift = LatexLine.splitLines(text)
            while swift.last == "" { swift.removeLast() }
            #expect(swift == row, "lines of \(text.debugDescription)")
        }
    }

    // spec-example: umbrella-marketplace-layout / a retired block is judged alike in both languages
    @Test
    func `A retired block is judged alike in both languages`() throws {
        let good: [String: Any] = ["since": "2026-11-01", "mechanism": "removed", "match": "exact", "reason": "r"]
        var blocks: [Any] = [good, NSNull(), false, true, 0, "x", [String: Any](), ["mechanism": "removed", "reason": "r"]]
        for (key, value) in [("since", "2026-02-30"), ("since", "2026-2-3"), ("mechanism", "deleted"), ("match", "fuzzy"), ("reason", "  ")] {
            var block = good
            block[key] = value
            blocks.append(block)
        }
        blocks.append(["since": "2026-11-01", "mechanism": "comment_env", "match": "by_reading", "reason": "moved"])
        let answer = try RecordedPython.value("retired_problem", blocks)
        let rows = try #require(answer as? [Bool])
        for (block, expected) in zip(blocks, rows) {
            #expect(Ledger.isRetired(block) == expected, "retired block \(block)")
        }
    }
}
