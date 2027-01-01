import Foundation

/// New files in one directory: all of them or none.
struct NewFiles {
    let directory: String
    private let files: [(target: ToolFiles.Target, text: String)]
    /// The directories on the path that are not there yet, the innermost first.
    private let missing: [String]

    /// Whether something has this name, a link that leads nowhere too.
    static func isTaken(_ path: String, _ workingDirectory: URL) -> Bool {
        var info = stat()
        return lstat(PythonFiles.url(path, workingDirectory).path, &info) == 0
    }

    /// Writes nothing, and finds what would stop the files from being written.
    init(_ files: [(name: String, text: String)], in directory: String, _ workingDirectory: URL) throws(ToolStop) {
        var ready: [(target: ToolFiles.Target, text: String)] = []
        for file in files {
            let target = try ToolFiles.target(StructureInputs.under(directory, file.name), makesDirectory: true, workingDirectory)
            guard target.mode == nil else { throw target.stop("a file of this name is there") }
            ready.append((target, file.text))
        }
        var missing: [String] = [], place = ready.first.map { PythonText.parent($0.target.place) } ?? "/"
        while PythonFiles.kind(place) == nil, place != "/" {
            missing.append(place)
            place = PythonText.parent(String(place.dropLast()))
        }
        (self.directory, self.files, self.missing) = (directory, ready, missing)
    }

    /// Makes the directory and puts the files in it. When one cannot be written, the ones before it and the
    /// directories that were made are taken away again.
    func write(rename: ToolFiles.Rename = Self.taking) throws(ToolStop) {
        do throws(ToolStop) {
            for place in missing.reversed() where mkdir(place, 0o777) != 0 && errno != EEXIST {
                throw ToolStop("cannot make the directory \(directory): \(String(cString: strerror(errno)))")
            }
            try ToolFiles.write(files, rename: rename)
        } catch {
            // Only an empty directory goes away.
            for place in missing { rmdir(place) }
            throw error
        }
    }

    /// Renames a file to a name that nothing has, in one step where the disk can do that.
    static func taking(_ from: String, _ to: String) -> Int32? {
        if renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 { return nil }
        guard errno == ENOTSUP else { return errno }
        return Darwin.rename(from, to) == 0 ? nil : errno
    }
}
