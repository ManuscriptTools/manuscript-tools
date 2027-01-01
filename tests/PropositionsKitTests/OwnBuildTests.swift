import Foundation
import Testing
@testable import PropositionsKit

/// `run-cli.sh` where no release has a binary for the system: it runs the one that the user built and put at
/// `own/<binary>` of the plugin's data directory, and no other file, and says so (issue 328).
struct OwnBuildTests {
    /// What is at a path before the launcher runs.
    enum Place { case nothing, program(String, mode: Int = 0o755), link(to: String) }

    /// A build that says it has `version`, and exits with 4 when it runs a subcommand.
    static func build(_ version: String = "9.9.9") -> String {
        "#!/bin/sh\nif [ \"$1\" = --version ]; then echo \(version); exit 0; fi\necho own\nfor a in \"$@\"; do echo \"[$a]\"; done\nexit 4\n"
    }

    static let plugins = ["propositions": "propositions", "flow": "propositions", "tschema-check": "tschema-check", "cite-check": "cite-check"]

    static func run(_ plugin: String = "propositions", pinned: Place, own: Place, ownDirectory: String = "own", system: String? = nil) throws -> (exit: Int32, out: String, err: String, path: String) {
        let box = try Manuscript(["build": build(), "hooks/cli.lock": FetchHookTests.goodLock])
        defer { withExtendedLifetime(box) {} }
        let manager = FileManager.default, binary = try #require(plugins[plugin]), data = box.root.appending(path: "\(plugin)-test")
        func put(_ place: Place, at url: URL) throws {
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            switch place {
            case .nothing: break
            case .program(let text, let mode):
                try text.write(to: url, atomically: true, encoding: .utf8)
                try manager.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
            case .link(let target): try manager.createSymbolicLink(atPath: url.path, withDestinationPath: target)
            }
        }
        try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.root.appending(path: "build").path)
        try put(pinned, at: data.appending(path: "bin/\(binary)-\(FetchHookTests.hash)"))
        try put(own, at: data.appending(path: "\(ownDirectory)/\(binary)"))
        if ownDirectory != "own" { try manager.createSymbolicLink(atPath: data.appending(path: "own").path, withDestinationPath: ownDirectory) }
        let script = box.root.appending(path: "hooks/run-cli.sh")
        try manager.copyItem(at: repositoryRoot.appending(path: "plugins/\(plugin)/hooks/run-cli.sh"), to: script)
        let process = Process(), out = Pipe(), err = Pipe()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [script.path, data.path, "validate", "a b"]
        if let system { try put(.program("#!/bin/sh\ncase \"$1\" in -s) echo \(system) ;; *) echo other ;; esac\n"), at: box.root.appending(path: "tools/uname")) }
        process.environment = ["PATH": "\(box.root.appending(path: "tools").path):/usr/bin:/bin"]
        (process.standardOutput, process.standardError) = (out, err)
        try process.run()
        let texts = [out, err].map { String(decoding: $0.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self) }
        process.waitUntilExit()
        return (process.terminationStatus, texts[0], texts[1], data.appending(path: "own/\(binary)").path)
    }

    @Test(arguments: plugins.keys.sorted()) func `The user's own build runs where nothing is at the pinned path, and that is said`(plugin: String) throws {
        let ran = try Self.run(plugin, pinned: .nothing, own: .program(Self.build()))
        #expect(ran.exit == 4 && ran.out == "own\n[validate]\n[a b]\n")
        #expect(ran.err == "\(plugin): YOUR OWN BUILD of v9.9.9 runs (\(ran.path)); it has no pinned SHA-256\n")
    }

    // spec-example: citation-order / when a build of the user's own runs
    @Test func `The pinned binary goes first, and nothing stands in for it but a build of its version`() throws {
        let build = Place.program(Self.build())
        let first = try Self.run(pinned: .program(FetchHookTests.payload), own: build)
        #expect(first.exit == 0 && first.out == "2\n[validate]\n[a b]\n" && first.err.isEmpty)
        let refused: [(String, Place, Place, String, String)] = [
            ("another hash", .program("#!/bin/sh\necho other\n"), build, "own", "does not have the pinned SHA-256"),
            ("a link to nothing at the pinned path", .link(to: "nowhere"), build, "own", "is not installed"),
            ("another version", .nothing, .program(Self.build("9.9.8")), "own", "v9.9.9 is not installed yet; it is fetched in the background after a session starts; "),
            ("a file that cannot be run", .nothing, .program(Self.build(), mode: 0o644), "own", "is not a file of your own that can be run"),
            ("a link", .nothing, .link(to: "../../build"), "own", "is not a file of your own that can be run"),
            ("a linked directory", .nothing, build, "elsewhere", "is not a file of your own that can be run"),
        ]
        for (name, pinned, own, directory, reason) in refused {
            let ran = try Self.run(pinned: pinned, own: own, ownDirectory: directory)
            #expect(ran.exit == 3 && ran.out.hasPrefix("propositions: NOT RUN (") && ran.out.contains(reason) && ran.err.isEmpty, "\(name): \(ran)")
        }
    }

    // spec-example: citation-order / when a build of the user's own runs
    @Test func `Where no release has a binary, a build of another version has to be built again`() throws {
        let ran = try Self.run(pinned: .nothing, own: .program(Self.build("9.9.8")), system: "FreeBSD")
        #expect(ran.exit == 3 && ran.out.contains("is not the command-line tool v9.9.9, which this version of the plugin needs; build it again") && ran.err.isEmpty, "\(ran)")
    }

    /// What a user without the binary reads has to lead to one of the two.
    @Test(arguments: plugins.keys.sorted()) func `Without a binary the line says what to do on each system`(plugin: String) throws {
        let ran = try Self.run(plugin, pinned: .nothing, own: .nothing)
        #expect(ran.exit == 3 && ran.out == "\(plugin): NOT RUN (the command-line tool v9.9.9 is not installed; on macOS, and on Linux with an x86-64 or ARM64 processor, it is fetched in the background after a session starts; on any other system build it and put it at \(ran.path))\n")
    }
}
