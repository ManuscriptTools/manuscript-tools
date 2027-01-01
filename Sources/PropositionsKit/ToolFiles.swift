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
    /// has to take new files, and to be there, unless the command makes it.
    static func target(_ path: String, makesDirectory: Bool = false, _ workingDirectory: URL) throws(ToolStop) -> Target {
        let shown = PythonText.path(path), given = PythonFiles.url(path, workingDirectory).path
        // What the command makes is made where the links and the `..` of the path lead.
        let place = makesDirectory ? joined(ReadingOrder.following(PythonText.parent(given)), PythonText.parts(given).last ?? "") : given
        var info = stat()
        let found = lstat(place, &info) == 0, code = errno
        let target = Target(shown: shown, place: place, mode: found ? info.st_mode & 0o7777 : nil)
        func system(_ code: Int32) -> ToolStop { target.stop(String(cString: strerror(code))) }
        guard found || code == ENOENT else { throw system(code) }
        var directory = PythonText.parent(place)
        while makesDirectory, PythonFiles.kind(directory) == nil, directory != "/" {
            var link = stat()
            if lstat(directory, &link) == 0 { throw target.stop("\(directory) leads nowhere") }
            directory = PythonText.parent(String(directory.dropLast()))
        }
        guard PythonFiles.kind(directory) == .directory else { throw system(PythonFiles.kind(directory) == nil ? ENOENT : ENOTDIR) }
        // The file is first written beside its place, so that a file that may be written is not enough.
        func requireDirectory() throws(ToolStop) { if access(directory, W_OK | X_OK) != 0 { throw system(errno) } }
        guard found else { try requireDirectory(); return target }
        switch info.st_mode & S_IFMT {
        case S_IFREG: break
        case S_IFLNK: throw target.stop("it is a symbolic link")
        case S_IFDIR: throw system(EISDIR)
        default: throw target.stop("it is not a regular file")
        }
        guard access(place, W_OK) == 0 else { throw system(errno) }
        try requireDirectory()
        return target
    }

    private static func joined(_ directory: String, _ name: String) -> String { (directory == "/" ? "" : directory) + "/" + name }

    /// Renames a file, and gives the error of the system when it cannot. A test gives its own.
    typealias Rename = (_ from: String, _ to: String) -> Int32?

    /// Writes files that `target` allowed. Each is first written whole beside its place and handed to the disk; then
    /// all are put in place, in this order. When one cannot be, those before it are put back, so that a run that
    /// fails leaves every file as it was.
    static func write(_ files: [(target: Target, text: String)], rename: Rename = { Darwin.rename($0, $1) == 0 ? nil : errno }) throws(ToolStop) {
        var ready: [(target: Target, temporary: String, earlier: String?)] = []
        defer { for file in ready { unlink(file.temporary); file.earlier.map { _ = unlink($0) } } }
        for file in files {
            ready.append((file.target, try stage(file.text, file.target), nil))
            // One file alone is replaced or is not; of several, each is kept until the last is in place.
            if files.count > 1, file.target.mode != nil { ready[ready.count - 1].earlier = try keep(file.target) }
        }
        for (index, file) in ready.enumerated() {
            if let code = rename(file.temporary, file.target.place) {
                var left: [String] = []
                for before in ready.indices.prefix(index).reversed() {
                    let (target, _, earlier) = ready[before]
                    if let earlier {
                        guard let _ = rename(earlier, target.place) else { continue }
                        // The file that was there is not thrown away, and the message says where it is.
                        ready[before].earlier = nil
                        left.append("\(target.shown) is the new one, and the one before it is \(earlier)")
                    } else if unlink(target.place) != 0 { left.append("\(target.shown) is there") }
                }
                throw file.target.stop("\(String(cString: strerror(code))); " + (left.isEmpty ? "nothing was changed" : left.joined(separator: "; ")))
            }
            settle(file.target)
        }
    }

    /// Another name for the file that is there, or a copy where the disk has no second names.
    private static func keep(_ target: Target) throws(ToolStop) -> String {
        let name = temporaryName(target)
        if link(target.place, name) == 0 { return name }
        guard let data = FileManager.default.contents(atPath: target.place), case .done = FlowRenumberWrite.create(name, data, mode: target.mode) else {
            unlink(name)
            throw target.stop("the file that is there cannot be kept until all are written, and nothing was changed")
        }
        return name
    }

    private static func temporaryName(_ target: Target) -> String { PythonText.parent(target.place) + ".propositions-\(UUID().uuidString).tmp" }

    static func write(_ text: String, to path: String, _ workingDirectory: URL) throws(ToolStop) {
        try write([(try target(path, workingDirectory), text)])
    }

    /// The same for a file that must not be there yet: false when something has its name, a link to nothing too.
    static func create(_ text: String, at path: String, _ workingDirectory: URL,
                       rename: Rename = { renamex_np($0, $1, UInt32(RENAME_EXCL)) == 0 ? nil : errno }) throws(ToolStop) -> Bool {
        let target = Target(shown: PythonText.path(path), place: PythonFiles.url(path, workingDirectory).path, mode: nil)
        var info = stat()
        if lstat(target.place, &info) == 0 { return false }
        let temporary = try stage(text, target)
        defer { unlink(temporary) }
        // The name is taken in the same step that looks whether it is free.
        switch rename(temporary, target.place) {
        case nil: break
        case EEXIST: return false
        case ENOTSUP:
            // exFAT and FAT32 cannot do that: the file is made under its name, and removed when it is not whole.
            let created = FlowRenumberWrite.create(target.place, Data(text.utf8), mode: nil), code = errno
            switch created {
            case .done: break
            case .notCreated:
                if code == EEXIST { return false }
                throw target.stop(String(cString: strerror(code)))
            case .unfinished:
                unlink(target.place)
                throw target.stop("the system could not write it whole, and nothing was changed")
            }
        case let code?: throw target.stop(String(cString: strerror(code)))
        }
        settle(target)
        return true
    }

    /// Writes the text to a new file in the directory of the target, with the permissions of the file it replaces.
    private static func stage(_ text: String, _ target: Target) throws(ToolStop) -> String {
        let temporary = temporaryName(target)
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

    /// Whether a file would stand at a directory or above it; letter case counts for nothing, as on most volumes.
    static func isAtOrAbove(_ file: String, _ directory: String) -> Bool {
        let parts = (PythonText.parts(file), PythonText.parts(directory))
        return parts.0.count <= parts.1.count && zip(parts.0, parts.1).allSatisfy { $0.compare($1, options: .caseInsensitive) == .orderedSame }
    }

    /// The nearest directory at or above one that holds `.git`, or the directory itself when none does; links followed.
    static func repository(of directory: String) -> String {
        let start = ReadingOrder.following(directory)
        var parts = PythonText.parts(start)
        while true {
            let place = "/" + parts.joined(separator: "/")
            if PythonFiles.kind(place + "/.git") != nil { return place }
            if parts.isEmpty { return start }
            parts.removeLast()
        }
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
