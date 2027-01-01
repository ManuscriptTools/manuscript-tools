import Foundation
import Testing
@testable import PropositionsKit

/// The form in which texts are compared (`MatchText`), and the vocabularies, against the Python they come from.
struct MatchTextTests {
    // spec-example: ledger-validation / a text is normalized alike in both languages
    @Test
    func `A text is normalized alike in both languages`() throws {
        // Texts put together from the pieces that some step reads, so that steps meet one another.
        let pieces = ["\\[", "\\]", "\\begin{equation}", "\\end{equation*}", "$$", "$", "\\quad", "\\qquad", "\\,", "\\;", "\\!", "\\:", "\\text{", "\\paragraph{", "\\subsection{", "\\section{",
                      "\\section*{", "\\textbf{", "\\emph{", "\\textit{", "}", ".}", "..}", "{", "%", "\\%", "\\\\%", "\\\\\\%", "\n", "\r", "\\item", "\\noindent", "\\begin{align*}", "\\begin{proof}[x]", "\\begin{lemma}[",
                      "\\end{cases}", "\\begin{aligned}", "&=", "& =", "&", " & ", "\\\\", "\\", "[", "]", "Case A", "Case", "x", "ab", "abc", "a-b_9", ":", ": ", ". ", ".", ",", ";", " ", "  ", "\t", "\u{A0}", "\u{3000}", "\u{85}",
                      "\u{1C}", "\u{200B}", "σ", "ρ", "σ-constant + log u, v", "η", "Ω", "≤", "→", "·", "µ", "中文", "é", "e\u{301}", "\u{301}", "½", "٣", "_", "*", "-", "+", "\u{1D702}", "\\alpha", "itemize", "= "]
        var random = Seeded(state: 25)
        let texts = pieces + (0..<600).map { _ in (0..<Int.random(in: 1...14, using: &random)).map { _ in pieces.randomElement(using: &random)! }.joined() }
        let answer = try RecordedPython.value("normalize_for_match", texts)
        let rows = try #require(answer as? [[String]])
        #expect(rows.count == texts.count)
        for (text, row) in zip(texts, rows) {
            #expect(MatchText.normalized(text) == Array(row[0].utf8), "\(text.debugDescription) is \(row[0].debugDescription) in Python, \(String(decoding: MatchText.normalized(text), as: UTF8.self).debugDescription) here")
            #expect(MatchText.uncommented(text) == Array(row[1].utf8), "\(text.debugDescription) without its comment marks")
        }
    }

    @Test func `A run of bytes is found where it stands`() {
        func holds(_ text: String, _ part: String) -> Bool { ByteNeedle(Array(part.utf8)).isIn(Array(text.utf8)) }
        #expect(holds("abcabd", "abd") && holds("abc", "") && holds("aaab", "aab") && holds("x", "x") && holds("中文字", "文"))
        #expect(!holds("abcab", "abd") && !holds("", "a") && !holds("ab", "abc"))
    }

    // spec-example: ledger-validation / the vocabularies are those of the Python validators
    @Test
    func `The vocabularies are those of the Python validators`() throws {
        let answer = try RecordedPython.value("vocabularies of the validators")
        let lists = try #require(answer as? [Any])
        #expect(lists[0] as? [[[String]]] == LedgerVocabulary.profiles.map { [[$0.name], $0.claimTypes, $0.evidenceClasses] })
        #expect(lists[1] as? [String] == LedgerVocabulary.verificationMethods)
        #expect(lists[2] as? [String] == LedgerVocabulary.typesWithoutAsserts)
    }
}

typealias Seeded = PythonToolRuns.Dice
