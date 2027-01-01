import Foundation

/// What stops a command, and the exit code it then has.
struct ToolStop: Error {
    let message: String
    var code: Int32 = 2

    init(_ message: String, code: Int32 = 2) { (self.message, self.code) = (message, code) }

    func result(_ notes: [String] = []) -> CommandResult { CommandResult(stderr: notes + ["error: \(message)"], exitCode: code) }
}

/// Files as the small tools of the ledger read and write them.
enum ToolFiles {
    /// The text of a file, each line end one line feed and a byte-order mark kept.
    static func text(_ path: String, _ workingDirectory: URL) throws(ToolStop) -> String {
        do throws(PythonFiles.Unreadable) {
            let data = try PythonFiles.bytes(PythonFiles.url(path, workingDirectory).path, shown: path, FilesRead())
            return PythonText.string(try PythonFiles.text(data))
        } catch { throw ToolStop("cannot read \(PythonText.path(path)): \(error.reason)") }
    }

    /// The lines of a text between its line feeds. The last one is empty when the text ends with a line feed.
    static func lines(_ text: String) -> [String] {
        text.utf8.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Writes a file in place, through a link too. With `new` it has to be one that is not there yet: false when it is.
    @discardableResult
    static func write(_ text: String, to path: String, new: Bool = false, _ workingDirectory: URL) throws(ToolStop) -> Bool {
        let handle = open(PythonFiles.url(path, workingDirectory).path, O_WRONLY | O_CREAT | (new ? O_EXCL : O_TRUNC), 0o666)
        guard handle >= 0 else {
            if new, errno == EEXIST { return false }
            throw ToolStop("cannot write \(PythonText.path(path)): \(String(cString: strerror(errno)))")
        }
        defer { close(handle) }
        do { try FileHandle(fileDescriptor: handle, closeOnDealloc: false).write(contentsOf: Data(text.utf8)) } catch {
            throw ToolStop("cannot write \(PythonText.path(path)): the system could not write it")
        }
        return true
    }

    /// The path with the links on it followed, as `Path.resolve` gives it.
    static func resolved(_ path: String, _ workingDirectory: URL) -> String {
        ReadingOrder.following(PythonFiles.url(path, workingDirectory).path)
    }

    /// Whether two texts are the same letter by letter: Swift takes two spellings of an accented letter for one.
    static func same(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

    /// The text in front of white space up to a width, as `f"{text:<width}"` writes it.
    static func padded(_ text: String, _ width: Int) -> String {
        text + String(repeating: " ", count: max(0, width - text.unicodeScalars.count))
    }

    /// The same with the white space in front.
    static func aligned(_ number: Int, _ width: Int) -> String {
        let text = String(number)
        return String(repeating: " ", count: max(0, width - text.count)) + text
    }

    /// The first characters of a text, counted as Python counts them.
    static func prefix(_ text: String, _ count: Int) -> String { PythonText.string(text.unicodeScalars.prefix(count)) }
}
