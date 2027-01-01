import Foundation

/// The files that the commands on the structure sidecars read: the ledger, the two sidecars beside it and the
/// vocabulary. Each has its path in a message as Python writes it, and in a report as the command was given it.
final class StructureInputs {
    private let files: FilesRead
    private let workingDirectory: URL
    /// What was read, for a report; the bytes that are judged are the ones it has the digest of.
    private(set) var read: [CheckReport.Input] = []

    /// Whether a path leads to one of the files that were read, by another name, in other letter case or through a link.
    func includes(_ path: String) -> Bool { files.asked.contains { ToolFiles.isOneFile($0.path, path, workingDirectory) } }

    init(_ workingDirectory: URL, _ files: FilesRead = FilesRead()) {
        self.files = files
        self.workingDirectory = workingDirectory
    }

    /// The words of an error of this class, of `StructureCheck` or of `MoveVocabulary`.
    static func message(_ error: any Error) -> String {
        (error as? StructureCheck.Failure)?.message ?? (error as? MoveVocabulary.Failure)?.message ?? "\(error)"
    }

    /// The text of a file; `missing` is what a message calls it when it is not there.
    func text(_ path: String, shown: String? = nil, missing: String) throws -> String {
        let url = PythonFiles.url(path, workingDirectory)
        guard PythonFiles.kind(url.path) == .file else { throw StructureCheck.Failure(message: "\(missing): \(path)") }
        guard let data = files.data(url), let text = FilesRead.text(data) else {
            throw StructureCheck.Failure(message: "\(path): cannot be read as UTF-8 text")
        }
        read.append(.init(path: shown ?? path, bytes: data))
        return text
    }

    /// The path of a file in a directory as Python writes it.
    static func under(_ directory: String, _ name: String) -> String { PythonText.path(FilesRead.under(PythonText.path(directory), name)) }

    static func name(_ path: String) -> String { PythonText.parts(path).last ?? "" }

    /// The ledger, the records and the structure file, read in this order; a sidecar without a path of its own is beside the ledger.
    func article(jsonl: String, structure: String?, discourse: String?) throws -> (StructureCheck.Ledger, [StructureCheck.Record], JSONValue) {
        let ledgerPath = PythonText.path(jsonl)
        func beside(_ given: String?, _ name: String) -> (path: String, shown: String) {
            given.map { (PythonText.path($0), $0) } ?? (PythonText.path(PythonText.parent(ledgerPath) + name), FilesRead.beside(jsonl, name))
        }
        let ledgerText = try text(ledgerPath, shown: jsonl, missing: "ledger not found")
        let ledger: StructureCheck.Ledger
        do {
            ledger = try StructureCheck.ledger(ledgerText)
        } catch let failure as StructureCheck.Failure {
            throw StructureCheck.Failure(message: "\(ledgerPath): \(failure.message)")
        }
        let records = try records(beside(discourse, "discourse.jsonl"), positions: ledger.positions)
        return (ledger, records, try article(beside(structure, "structure.json")))
    }

    func records(_ file: (path: String, shown: String), positions: [JSONKey: Int] = [:]) throws -> [StructureCheck.Record] {
        try StructureCheck.records(try text(file.path, shown: file.shown, missing: "discourse sidecar not found"),
                                   file: Self.name(file.path), positions: positions)
    }

    func article(_ file: (path: String, shown: String)) throws -> JSONValue {
        try StructureCheck.structure(try text(file.path, shown: file.shown, missing: "structure sidecar not found"), file: Self.name(file.path))
    }

    func vocabulary(_ given: String?) throws -> MoveVocabulary {
        guard let given else {
            throw StructureCheck.Failure(message: "the sidecars have moves or paragraph types; name their vocabulary with "
                + "--vocabulary (catalog/vocabulary.yaml in the directory of the propositions plugin)")
        }
        let path = PythonText.path(given)
        return try MoveVocabulary(try text(path, shown: given, missing: "vocabulary not found"), name: Self.name(path))
    }
}
