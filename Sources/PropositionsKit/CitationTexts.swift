import Foundation

/// Where the texts of the propositions of a ledger stand in the manuscript, and which citations stand in them
/// (issue 50).
///
/// A text is looked for in the form in which the ledger's validator compares it (`MatchText`), in each file of the
/// input tree, and each place has its offsets, so that a citation is taken for a proposition only when it stands
/// in its words: a line of the ledger may be an old one, and one line may hold the words of several propositions.
struct CitationTexts {
    /// Words of the manuscript: a file, by its index, and the offsets of their characters.
    struct Span: Equatable {
        let source: Int
        let range: Range<Int>
    }

    enum Placement {
        case at([Span])
        /// Why the text has no place.
        case none(String)
    }

    static let ledgerFirst = "bring the ledger into line with the manuscript first"

    private let citations: CitationPlaces
    private let files: [File]
    /// For each file the places of `citations.places`, by offset.
    private let cited: [[(offset: Int, place: Int)]]

    private struct File {
        let text: MatchText.Bytes
        /// For each byte of the text the character of the file it stands for.
        let characters: [Int]

        init(_ source: Audit.Source) {
            var bytes = MatchText.Bytes(), index: [Int] = []
            for (offset, character) in source.text.enumerated() {
                for byte in character.utf8 { bytes.append(byte); index.append(offset) }
            }
            let normal = MatchText.normalized(MatchText.Text(bytes: bytes, places: index))
            (text, characters) = (normal.bytes, normal.places!)
        }

        func spans(of needle: MatchText.Bytes) -> [Range<Int>] {
            var found: [Range<Int>] = [], from = 0
            text.withUnsafeBytes { text in
                needle.withUnsafeBytes { needle in
                    while from + needle.count <= text.count,
                          let at = memmem(text.baseAddress! + from, text.count - from, needle.baseAddress!, needle.count) {
                        let start = at - UnsafeMutableRawPointer(mutating: text.baseAddress!)
                        found.append(characters[start]..<(characters[start + needle.count - 1] + 1))
                        from = start + 1
                    }
                }
            }
            return found
        }
    }

    init(_ citations: CitationPlaces) {
        self.citations = citations
        let sources = citations.manuscript.sources
        files = sources.map(File.init)
        var cited = [[(offset: Int, place: Int)]](repeating: [], count: sources.count)
        for (index, place) in citations.places.enumerated() { cited[place.stretch[0]].append((place.offset, index)) }
        self.cited = cited.map { $0.sorted { ($0.offset, $0.place) < ($1.offset, $1.place) } }
    }

    /// The citations that stand in some words, as indices of `places`, in the order of the text.
    func places(in span: Span) -> [Int] {
        let all = cited[span.source]
        var low = 0, high = all.count
        while low < high { let mid = (low + high) / 2; if all[mid].offset < span.range.lowerBound { low = mid + 1 } else { high = mid } }
        return all[low...].prefix { $0.offset < span.range.upperBound }.map(\.place)
    }

    /// Where a text stands: the only place there is or, of several, those at the location. A place counts when
    /// the citations of the text are read there; in a comment they are not.
    func place(_ text: String, citing wanted: [(key: String, note: String)], location: String?) -> Placement {
        let needle = MatchText.normalized(text)
        guard !needle.isEmpty else { return .none("its text prints nothing, so its place is not known") }
        let all = files.indices.flatMap { index in files[index].spans(of: needle).map { Span(source: index, range: $0) } }
        guard !all.isEmpty else { return .none("its text is not found in the manuscript; " + Self.ledgerFirst) }
        var missing: (key: String, note: String)?
        let whole = all.filter { span in
            let here = places(in: span).map { citations.places[$0] }
            let lost = wanted.first { item in !here.contains { JSONKey($0.key) == JSONKey(item.key) && JSONKey($0.note) == JSONKey(item.note) } }
            missing = missing ?? lost
            return lost == nil
        }
        guard !whole.isEmpty else {
            return .none("the citation of \(missing!.key)\(missing!.note.isEmpty ? "" : " \(missing!.note)") is not read where its text stands")
        }
        guard whole.count > 1 else { return .at(whole) }
        let order = citations.manuscript.order
        if let location = location.flatMap(Location.parse), let name = order.name(of: location.file), let index = order.files.firstIndex(of: name) {
            let source = citations.manuscript.sources[index]
            let here = whole.filter { span in
                span.source == index && source.line(of: span.range.lowerBound) <= location.end && location.start <= source.line(of: span.range.upperBound - 1)
            }
            if !here.isEmpty { return .at(here) }
        }
        return .none("its text stands at \(whole.count) places in the manuscript and at none of them where its location says; " + Self.ledgerFirst)
    }

    /// The offset after which only white space, punctuation and comments stand before some words.
    func beginning(before span: Span) -> Int {
        let source = citations.manuscript.sources[span.source], comments = source.code.comments
        var at = span.range.lowerBound
        var low = 0, high = comments.count
        while low < high { let mid = (low + high) / 2; if comments[mid].upperBound <= at { low = mid + 1 } else { high = mid } }
        while at > 0 {
            if low > 0, comments[low - 1].upperBound == at { low -= 1; at = comments[low].lowerBound; continue }
            guard CitationPlaces.isBetween(source.text[at - 1]) else { break }
            at -= 1
        }
        return at
    }
}
