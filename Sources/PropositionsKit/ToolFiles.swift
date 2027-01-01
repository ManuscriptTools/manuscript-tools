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

    // MARK: - Writing

    /// A file that may be written: one that is not there yet, or a regular file that is replaced.
    struct Target {
        let shown: String
        let place: String
        /// The permissions of the file that is there; nil when there is none.
        let mode: mode_t?

        func stop(_ reason: String) -> ToolStop { ToolStop("cannot write \(shown): \(reason)") }
    }

    /// The file at a path, when it may be written. A symbolic link is refused, whatever it leads to. The directory
    /// has to be there, unless the command makes it.
    static func target(_ path: String, makesDirectory: Bool = false, _ workingDirectory: URL) throws(ToolStop) -> Target {
        let shown = PythonText.path(path), place = PythonFiles.url(path, workingDirectory).path
        var info = stat()
        let found = lstat(place, &info) == 0, code = errno
        let target = Target(shown: shown, place: place, mode: found ? info.st_mode & 0o7777 : nil)
        func system(_ code: Int32) -> ToolStop { target.stop(String(cString: strerror(code))) }
        guard found else {
            guard code == ENOENT else { throw system(code) }
            guard makesDirectory || PythonFiles.kind(PythonText.parent(place)) == .directory else { throw system(ENOENT) }
            return target
        }
        switch info.st_mode & S_IFMT {
        case S_IFREG: break
        case S_IFLNK: throw target.stop("it is a symbolic link")
        case S_IFDIR: throw system(EISDIR)
        default: throw target.stop("it is not a regular file")
        }
        guard access(place, W_OK) == 0 else { throw system(errno) }
        return target
    }

    /// Writes files that `target` allowed. Each is first written whole beside its place and handed to the disk; then
    /// all are put in place. A file that cannot be written so leaves every file as it was.
    static func write(_ files: [(target: Target, text: String)]) throws(ToolStop) {
        var ready: [(target: Target, temporary: String)] = []
        defer { for file in ready { unlink(file.temporary) } }
        for file in files { ready.append((file.target, try stage(file.text, file.target))) }
        var done: [String] = []
        for file in ready {
            guard rename(file.temporary, file.target.place) == 0 else {
                let reason = String(cString: strerror(errno))
                throw file.target.stop(done.isEmpty ? reason : "\(reason). Written before it: \(done.joined(separator: ", "))")
            }
            done.append(file.target.shown)
            settle(file.target)
        }
    }

    static func write(_ text: String, to path: String, _ workingDirectory: URL) throws(ToolStop) {
        try write([(try target(path, workingDirectory), text)])
    }

    /// The same for a file that must not be there yet: false when something has its name, a link to nothing too.
    static func create(_ text: String, at path: String, _ workingDirectory: URL) throws(ToolStop) -> Bool {
        let target = Target(shown: PythonText.path(path), place: PythonFiles.url(path, workingDirectory).path, mode: nil)
        var info = stat()
        if lstat(target.place, &info) == 0 { return false }
        let temporary = try stage(text, target)
        defer { unlink(temporary) }
        // The name is taken in the same step that looks whether it is free.
        guard renamex_np(temporary, target.place, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST { return false }
            throw target.stop(String(cString: strerror(errno)))
        }
        settle(target)
        return true
    }

    /// Writes the text to a new file in the directory of the target, with the permissions of the file it replaces.
    private static func stage(_ text: String, _ target: Target) throws(ToolStop) -> String {
        let temporary = PythonText.parent(target.place) + ".propositions-\(UUID().uuidString).tmp"
        let created = FlowRenumberWrite.create(temporary, Data(text.utf8), mode: target.mode), code = errno
        switch created {
        case .done: return temporary
        case .notCreated: throw target.stop(String(cString: strerror(code)))
        case .unfinished:
            unlink(temporary)
            throw target.stop("the system could not write it whole, and nothing was changed")
        }
    }

    /// Hands the new name to the disk, so that it is still there after a crash.
    private static func settle(_ target: Target) {
        let directory = open(PythonText.parent(target.place), O_RDONLY)
        guard directory >= 0 else { return }
        fsync(directory)
        close(directory)
    }

    /// Whether two paths lead to one file: under another name, in other letter case, through a link of either kind.
    /// Of two files that are not there yet, those are one that would stand in one directory under names that
    /// differ in letter case at most.
    static func isOneFile(_ a: String, _ b: String, _ workingDirectory: URL) -> Bool {
        let first = PythonFiles.url(a, workingDirectory), second = PythonFiles.url(b, workingDirectory)
        let found = (ReadingOrder.identity(first), ReadingOrder.identity(second))
        if found.0 != nil || found.1 != nil { return found.0 == found.1 }
        func alike(_ a: String, _ b: String) -> Bool { a.compare(b, options: .caseInsensitive) == .orderedSame }
        let places = (resolved(a, workingDirectory), resolved(b, workingDirectory))
        if alike(places.0, places.1) { return true }
        func name(_ path: String) -> String { PythonText.parts(path).last ?? "" }
        func directory(_ path: String) -> [UInt64]? { ReadingOrder.identity(URL(fileURLWithPath: PythonText.parent(path)), of: S_IFDIR) }
        return alike(name(places.0), name(places.1)) && directory(places.0).map { $0 == directory(places.1) } ?? false
    }

    /// Whether a path, its links followed, stands in a directory whose links were followed too.
    static func isInside(_ path: String, _ directory: String) -> Bool {
        directory == "/" || path.utf8.starts(with: (directory + "/").utf8)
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
