import Foundation

/// The sentences of a manuscript, to say which claim a citation belongs to when a ledger keeps the two as
/// propositions of their own (issue 50).
///
/// The text is read as `BodyReader` reads it, with statements, the items of lists, captions and notes as paragraphs
/// of their own, and the sentences end where `SentenceCount` ends them. What is not read so, such as a table, has no
/// sentence. An end that cannot be told counts as one, so that no citation is taken over it.
struct CitationSentences {
    /// A sentence: the file and the number of the sentence in it.
    struct Sentence: Hashable { let source: Int, number: Int }

    private struct Mark { let range: Range<Int>, sentence: Int, isWord: Bool }
    private struct File {
        var marks: [Mark] = []
        var notes: [(range: Range<Int>, around: Int?, host: Int?)] = []
    }

    private var files: [File] = []

    init(_ manuscript: Audit.Manuscript) {
        let names = EnvironmentNames(manuscript.sources)
        for source in manuscript.sources {
            let reader = BodyReader(source, names: names, context: nil, readsAll: true)
            var file = File(), number = 0
            for paragraph in reader.paragraphs {
                let marks = paragraph.marks[...]
                var end = 0
                for index in marks.indices {
                    if index == end, end > 0 { number += 1 }
                    if index >= end, SentenceCount.mayEnd(at: index, in: marks) { end = SentenceCount.afterStop(index, in: marks) }
                    let isWord = SentenceCount.isText(marks[index]) || SentenceCount.isDisplay(marks[index])
                    file.marks.append(Mark(range: reader.offsets(of: marks[index].range), sentence: number, isWord: isWord))
                }
                number += 1
            }
            file.marks.sort { $0.range.lowerBound < $1.range.lowerBound }
            file.notes = reader.notes.map { (reader.offsets(of: $0.range), $0.around, $0.host.map { reader.offsets(of: $0).lowerBound }) }
            files.append(file)
        }
    }

    /// The number of elements that come before the first one for which `isPast` is true.
    private static func count<Element>(_ all: [Element], before isPast: (Element) -> Bool) -> Int {
        var low = 0, high = all.count
        while low < high { let mid = (low + high) / 2; if isPast(all[mid]) { high = mid } else { low = mid + 1 } }
        return low
    }

    private func sentence(at offset: Int, in source: Int) -> Sentence? {
        let marks = files[source].marks, index = Self.count(marks) { $0.range.lowerBound > offset } - 1
        return index >= 0 && marks[index].range.contains(offset) ? Sentence(source: source, number: marks[index].sentence) : nil
    }

    /// The sentences that a citation belongs to, the nearest first, with the place of the citation in each: its own,
    /// and for one in a note that of the mark of the note.
    func sentences(ofCitationAt offset: Int, in source: Int) -> [(sentence: Sentence, place: Int)] {
        var found = sentence(at: offset, in: source).map { [($0, offset)] } ?? []
        let notes = files[source].notes
        var next: Int? = Self.count(notes) { $0.range.lowerBound > offset } - 1
        while let index = next, index >= 0 {
            let note = notes[index]
            if note.range.contains(offset) {
                guard let host = note.host.flatMap({ sentence(at: $0, in: source) }) else { break }
                found.append((host, note.range.lowerBound))
            }
            next = note.around
        }
        return found
    }

    /// The sentences that some words stand in, each with the first and the last place of a word of them.
    func words(_ span: CitationTexts.Span) -> [Sentence: ClosedRange<Int>] {
        let marks = files[span.source].marks
        var found: [Sentence: ClosedRange<Int>] = [:]
        for mark in marks[Self.count(marks) { $0.range.lowerBound >= span.range.lowerBound }...].prefix(while: { $0.range.lowerBound < span.range.upperBound }) where mark.isWord {
            let sentence = Sentence(source: span.source, number: mark.sentence), at = mark.range.lowerBound
            found[sentence] = (found[sentence]?.lowerBound ?? at)...at
        }
        return found
    }
}
