import Foundation

/// The moves and paragraph types that `catalog/vocabulary.yaml` defines: the port of `_lib/move_vocabulary.py`.
///
/// The file is read by `CatalogFile`, a strict reader of the form it has: a vocabulary is never guessed at.
struct MoveVocabulary {
    typealias Failure = CatalogFile.Failure

    let moves: Entries
    let paragraphTypes: Entries

    /// The entries of one list: the label (`zh`) of each id, and the ids in the order of the file.
    struct Entries {
        fileprivate(set) var ids: [String] = []
        fileprivate(set) var labels: [JSONKey: String] = [:]

        var count: Int { ids.count }
        func contains(_ id: JSONKey) -> Bool { labels[id] != nil }
        /// The label of a value of the sidecars, nil for one that is no id of the list.
        func label(_ value: JSONValue?) -> String? { value?.string.flatMap { labels[JSONKey($0)] } }
    }

    /// Reads and checks the text of a vocabulary; `name` is the file as a message names it.
    init(_ text: String, name: String) throws {
        let data: JSONValue
        do {
            data = try CatalogFile.parse(text)
        } catch let failure as Failure {
            throw Failure(message: "\(name): invalid vocabulary (\(failure.message))")
        }
        guard let members = data.members else { throw Failure(message: "\(name): not a mapping") }
        let unknown = members.map(\.key).filter { !["moves", "paragraph_types"].contains($0) }.sorted(by: MoveVocabulary.precedes)
        guard unknown.isEmpty else {
            throw Failure(message: "\(name): unknown top-level key(s) \(unknown.joined(separator: ", "))")
        }
        moves = try MoveVocabulary.entries("moves", data["moves"], name)
        paragraphTypes = try MoveVocabulary.entries("paragraph_types", data["paragraph_types"], name)
    }

    private static func precedes(_ a: String, _ b: String) -> Bool {
        a.unicodeScalars.map(\.value).lexicographicallyPrecedes(b.unicodeScalars.map(\.value))
    }

    private static func entries(_ list: String, _ value: JSONValue?, _ source: String) throws -> Entries {
        guard let items = value?.array else { throw Failure(message: "\(source): `\(list)` must be a list") }
        var entries = Entries()
        for (index, item) in items.enumerated() {
            guard let id = item["id"]?.string, isID(id) else {
                throw Failure(message: "\(source): \(list) entry \(index + 1) has an invalid id \(PythonText.repr(item["id"]))")
            }
            let label = "\(source): \(list) `\(id)`"
            let unknown = (item.members ?? []).map(\.key).filter { !["id", "does", "zh", "not"].contains($0) }.sorted(by: precedes)
            guard unknown.isEmpty else { throw Failure(message: "\(label) has unknown key(s) \(unknown.joined(separator: ", "))") }
            guard !entries.contains(JSONKey(id)) else { throw Failure(message: "\(label) is repeated") }
            for key in ["does", "zh"] {
                guard let text = item[key]?.string, !PythonText.stripped(text).isEmpty else {
                    throw Failure(message: "\(label) needs a non-empty `\(key)`")
                }
            }
            entries.ids.append(id)
            entries.labels[JSONKey(id)] = item["zh"]?.string
        }
        return entries
    }

    /// `[a-z0-9]+(-[a-z0-9]+)*`
    private static func isID(_ text: String) -> Bool {
        text.utf8.split(separator: UInt8(ascii: "-"), omittingEmptySubsequences: false).allSatisfy { part in
            !part.isEmpty && part.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) }
        }
    }
}
