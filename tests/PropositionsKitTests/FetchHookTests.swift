import Foundation
import Testing
@testable import PropositionsKit

/// plugins/propositions/hooks/fetch-cli.sh and run-cli.sh, run by /bin/bash with stand-ins for
/// curl, codesign and uname. Nothing is downloaded: the stand-in curl writes a fixed payload
/// where the hook asks, compressed when the address ends in `.gz`. The stand-in codesign checks the arguments it is given, not a signature:
/// that Apple's tool accepts the requirement is checked by hand against a release
/// (docs/RELEASE-FLOW.md).
struct FetchHookTests {
    /// The stand-in binary is a shell script, so that run-cli.sh can run it. It prints how many
    /// arguments it got and each of them, and exits with STUB_EXIT. On entry it makes the file
    /// STUB_MARKER names, so that a test can tell whether it ran, whatever was printed.
    static let payload = "#!/bin/sh\n[ -z \"$STUB_MARKER\" ] || : > \"$STUB_MARKER\"\necho \"$#\"\nfor a in \"$@\"; do echo \"[$a]\"; done\nexit \"${STUB_EXIT:-0}\"\n"
    static let team = "TEAMID1234"
    static let hash = sha256(payload)
    static let goodLock = lock(team: team)

    /// The systems for which a release has a binary, as the two words that `uname` prints for each, with the line
    /// of the lock that names its hash and the end of its address.
    static let systems: [(uname: String, key: String, address: String)] = [
                          ("Darwin arm64", "sha256", ""), ("Darwin x86_64", "sha256", ""),
                          ("Linux x86_64", "linux-x86_64", "-linux-x86_64.gz"), ("Linux aarch64", "linux-aarch64", "-linux-aarch64.gz"),
                          ("Linux arm64", "linux-aarch64", "-linux-aarch64.gz")]

    /// The stand-in file is the binary of every system, unless `only` says for which line of the lock it is.
    static func lock(version: String = "9.9.9", hash: String = hash, team: String, only: String? = nil) -> String {
        let of = { (key: String) in only == nil || only == key ? hash : sha256(key) }
        return "version=\(version)\nsha256=\(of("sha256"))\nteam=\(team)\n" + linux(of("linux-x86_64"), of("linux-aarch64"))
    }

    static func linux(_ x86: String = hash, _ arm: String = hash) -> String { "linux-x86_64=\(x86)\nlinux-aarch64=\(arm)\n" }

    /// The requirement the hook has to hand to codesign for a team, character for character.
    static func requirement(team: String) -> String {
        "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and "
            + "certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"\(team)\""
    }

    /// What is at a path after a run. Only a confirmed absence is `nothing`.
    enum Entry: Equatable {
        case nothing
        case file(content: String, executable: Bool)
        case other(String)
    }

    struct Outcome {
        let exitCode: Int32
        let output: String
        let calls: [String]
        /// Whether the stand-in binary was started.
        let ran: Bool
        /// What is at `bin/propositions-<pinned hash>` under the data directory.
        let binary: Entry
        /// Every other entry under the data directory, and under the directory a linked `bin` names.
        let others: [String]
    }

    /// What is put in place before the run, at the pinned path unless `name` says otherwise.
    enum Existing {
        case file(String, mode: Int)
        case directory
        /// A link at the pinned path to a matching executable kept elsewhere.
        case linkToPinned
    }

    static func sha256(_ text: String) -> String {
        Platform.sha256Text(Data(text.utf8))
    }

    static func entry(at url: URL) -> Entry {
        var info = stat()
        guard lstat(url.path, &info) == 0 else {
            return errno == ENOENT ? .nothing : .other("lstat failed: \(errno)")
        }
        guard info.st_mode & S_IFMT == S_IFREG else { return .other("mode \(String(info.st_mode & S_IFMT, radix: 8))") }
        guard let data = FileManager.default.contents(atPath: url.path) else { return .other("unreadable file") }
        return .file(content: String(decoding: data, as: UTF8.self), executable: info.st_mode & 0o100 != 0)
    }

    static func listing(of directory: URL, prefix: String = "") -> [String] {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: directory.path, isDirectory: &isDirectory) else { return [] }
        guard let enumerator = fm.enumerator(atPath: directory.path) else { return ["\(prefix)<cannot be listed>"] }
        return enumerator.compactMap { $0 as? String }.map { prefix + $0 }
    }

    /// Runs one of the two scripts from a copy of the hooks directory. `dataName` nil leaves
    /// CLAUDE_PLUGIN_DATA unset (and gives run-cli.sh an empty first argument). `lock` nil leaves
    /// no lock file; `lockMode` is its permission. `plugin` is the one whose scripts are run.
    func run(plugin: String = "propositions", script name: String = "fetch-cli.sh", arguments: [String] = [], dataName: String? = "propositions-test",
             lock: String? = goodLock, lockMode: Int = 0o644, signer: String = team, existing: Existing? = nil,
             binIsLink: Bool = false, partial: [String: TimeInterval] = [:], environment extra: [String: String] = [:]) throws -> Outcome {
        let fm = FileManager.default
        let box = fm.temporaryDirectory.appendingPathComponent("hook-test-\(UUID().uuidString)")
        let tools = box.appendingPathComponent("tools")
        let hooks = box.appendingPathComponent("hooks")
        let elsewhere = box.appendingPathComponent("elsewhere")
        for directory in [tools, hooks, elsewhere] {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        defer {
            try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: hooks.appendingPathComponent("cli.lock").path)
            try? fm.removeItem(at: box)
        }
        let log = box.appendingPathComponent("calls.log").path
        let script = hooks.appendingPathComponent(name)
        try fm.copyItem(at: repositoryRoot.appendingPathComponent("plugins/\(plugin)/hooks/\(name)"), to: script)
        if let lock {
            let url = hooks.appendingPathComponent("cli.lock")
            try lock.write(to: url, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: lockMode], ofItemAtPath: url.path)
        }
        try Self.payload.write(to: box.appendingPathComponent("payload"), atomically: true, encoding: .utf8)
        let stubs: [String: String] = [
            "curl": """
                printf 'curl' >> "\(log)"; for a in "$@"; do printf ' [%s]' "$a" >> "\(log)"; done; echo >> "\(log)"
                [ -z "$STUB_CURL_FAIL" ] || { echo "curl: (22) stand-in failure" >&2; exit 22; }
                out=""; while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
                printf '%s' "$out" > "\(box.path)/downloaded-to"
                if [ -n "${STUB_PAYLOAD+set}" ]; then printf '%s' "$STUB_PAYLOAD" > "$out"; else /bin/cat "\(box.path)/payload" > "$out"; fi
                case "$out" in *.gz) [ -n "$STUB_NOT_PACKED" ] || { gzip -c "$out" > "$out.packed" && mv "$out.packed" "$out"; } ;; esac
                """,
            // Accepts exactly: --verify --strict -R=<the requirement for the signer's team> <the file curl wrote>.
            "codesign": """
                echo "codesign $# $1 $2" >> "\(log)"
                [ -z "$STUB_BAD_SIGNATURE" ] || { echo "stand-in: invalid signature" >&2; exit 1; }
                [ "$#" = 4 ] && [ "$1" = "--verify" ] && [ "$2" = "--strict" ] && [ "$3" = "-R=$STUB_REQUIREMENT" ] && [ -f "$4" ] && [ "$4" = "$(/bin/cat "\(box.path)/downloaded-to")" ]
                """,
            "uname": "set -- \"$1\" ${STUB_UNAME-Darwin arm64}; [ \"$1\" = -s ] && echo \"$2\" || echo \"$3\"",
        ]
        for (stub, body) in stubs {
            let url = tools.appendingPathComponent(stub)
            try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        var environment = ["PATH": "\(tools.path):/usr/bin:/bin", "HOME": box.path, "TMPDIR": box.path,
                           "STUB_REQUIREMENT": Self.requirement(team: signer),
                           "STUB_MARKER": box.appendingPathComponent("ran").path]
        let data = box.appendingPathComponent(dataName ?? "unused")
        let bin = data.appendingPathComponent("bin")
        let binary = plugin == "flow" ? "propositions" : plugin
        let pinned = bin.appendingPathComponent("\(binary)-\(Self.hash)")
        if dataName != nil {
            environment["CLAUDE_PLUGIN_DATA"] = data.path
            try fm.createDirectory(at: data, withIntermediateDirectories: true)
            if binIsLink { try fm.createSymbolicLink(at: bin, withDestinationURL: elsewhere) }
            if existing != nil { try fm.createDirectory(at: bin, withIntermediateDirectories: true) }
            for (name, age) in partial {
                try fm.createDirectory(at: bin, withIntermediateDirectories: true)
                let url = bin.appendingPathComponent(name)
                try Data("part".utf8).write(to: url)
                try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -age)], ofItemAtPath: url.path)
            }
            switch existing {
            case .file(let content, let mode):
                try content.write(to: pinned, atomically: true, encoding: .utf8)
                try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: pinned.path)
            case .directory:
                try fm.createDirectory(at: pinned.appendingPathComponent("inside"), withIntermediateDirectories: true)
            case .linkToPinned:
                let real = elsewhere.appendingPathComponent("real")
                try Self.payload.write(to: real, atomically: true, encoding: .utf8)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: real.path)
                try fm.createSymbolicLink(at: pinned, withDestinationURL: real)
            case nil:
                break
            }
        }
        environment.merge(extra) { _, new in new }
        if let first = extra["STUB_BIN"] { environment["PATH"] = "\(first):" + environment["PATH"]! }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path] + (name == "run-cli.sh" ? [dataName == nil ? "" : data.path] : []) + arguments
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let skipped: Set<String> = binIsLink ? ["bin"] : ["bin", "bin/\(binary)-\(Self.hash)"]
        let others = Self.listing(of: data).filter { !skipped.contains($0) }
            + Self.listing(of: elsewhere, prefix: "elsewhere/")
        let calls = ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        return Outcome(exitCode: process.terminationStatus, output: String(decoding: output, as: UTF8.self),
                       calls: calls, ran: fm.fileExists(atPath: box.appendingPathComponent("ran").path), binary: binIsLink ? .other("bin is a link") : Self.entry(at: pinned),
                       others: others.sorted())
    }

    static func lines(_ text: String) -> [String] { text.split(separator: "\n").map(String.init) }

    /// What Claude is told by a hook that runs in the background: the `additionalContext` of its one line of
    /// JSON. Any other text of such a hook reaches nobody.
    static func told(_ output: String) throws -> String {
        try #require(lines(output).count == 1, "\(output)")
        let object = try #require(try JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: [String: String]])
        let hook = try #require(object["hookSpecificOutput"])
        #expect(hook["hookEventName"] == "SessionStart")
        return try #require(hook["additionalContext"])
    }

    // MARK: fetch-cli.sh

    // spec-example: citation-order / the hook installs the binary that has the pinned hash and team
    @Test(arguments: [team, "OTHERTEAM9"])
    func `Installs the binary that has the pinned hash and the team of the lock`(lockTeam: String) throws {
        let outcome = try run(lock: Self.lock(team: lockTeam), signer: lockTeam)
        #expect(outcome.exitCode == 0)
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(try Self.told(outcome.output) == "propositions: installed the command-line tool v9.9.9")
        #expect(outcome.others.isEmpty)
        // One download, and every argument curl got: -q first, redirects followed, HTTPS only, the
        // limits, the output in the data directory's bin, the release's address. Nothing else.
        let downloads = outcome.calls.filter { $0.hasPrefix("curl") }
        try #require(downloads.count == 1)
        let expected = /curl \[-q\] \[-fsL\] \[--proto\] \[=https\] \[--connect-timeout\] \[5\] \[--speed-limit\] \[1000\] \[--speed-time\] \[60\] \[--max-time\] \[600\] \[--max-filesize\] \[52428800\] \[-o\] \[[^\[\]]*\/propositions-test\/bin\/\.fetch\.[A-Za-z0-9]+\] \[https:\/\/github\.com\/ManuscriptTools\/manuscript-tools\/releases\/download\/propositions-cli-v9\.9\.9\/propositions\]/
        #expect(downloads[0].wholeMatch(of: expected) != nil, "\(downloads[0])")
        #expect(!outcome.ran)
        #expect(outcome.calls.contains("codesign 4 --verify --strict"))
    }

    // spec-example: citation-order / each system gets its own binary
    @Test(arguments: systems.indices) func `Each system gets the binary of its own line of the lock`(index: Int) throws {
        let (uname, key, address) = Self.systems[index]
        let outcome = try run(lock: Self.lock(team: Self.team, only: key), environment: ["STUB_UNAME": uname])
        #expect(outcome.exitCode == 0 && outcome.others.isEmpty && !outcome.ran)
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(try Self.told(outcome.output) == "propositions: installed the command-line tool v9.9.9")
        let downloads = outcome.calls.filter { $0.hasPrefix("curl") }
        #expect(downloads.count == 1 && downloads[0].hasSuffix("/propositions-cli-v9.9.9/propositions\(address)]"), "\(downloads)")
        #expect(outcome.calls.contains { $0.hasPrefix("codesign") } == uname.hasPrefix("Darwin"))
        let ran = try run(script: "run-cli.sh", arguments: ["locations"], lock: Self.lock(team: Self.team, only: key),
                          existing: .file(Self.payload, mode: 0o755), environment: ["STUB_UNAME": uname])
        #expect(ran.exitCode == 0 && ran.ran)
        // The same file is not the binary of another system.
        for other in Set(Self.systems.map(\.key)) where other != key {
            let wrong = try run(lock: Self.lock(team: Self.team, only: other), environment: ["STUB_UNAME": uname])
            #expect(wrong.binary == .nothing && wrong.others.isEmpty)
            #expect(try Self.told(wrong.output).contains("pinned SHA-256"))
        }
    }

    // spec-example: citation-order / a Linux download that is not good
    @Test(arguments: [(["STUB_NOT_PACKED": "1"], "could not unpack"), (["STUB_PAYLOAD": "other\n"], "pinned SHA-256"), (["STUB_CURL_FAIL": "1"], "could not download")] as [([String: String], String)])
    func `On Linux nothing is installed when the download is not good`(environment: [String: String], message: String) throws {
        let outcome = try run(existing: .file("cut off", mode: 0o755), environment: environment.merging(["STUB_UNAME": "Linux x86_64"]) { $1 })
        #expect(outcome.exitCode == 0 && outcome.binary == .nothing && outcome.others.isEmpty)
        #expect(try Self.told(outcome.output).contains(message))
    }

    /// Alpine and other small systems have `sha256sum` and no `shasum`.
    @Test func `A system without shasum compares with sha256sum`() throws {
        let box = try Manuscript(["bin/shasum": "#!/bin/sh\nexit 127\n", "bin/sha256sum": "#!/bin/sh\n/usr/bin/shasum -a 256 \"$1\"\n"])
        for name in ["shasum", "sha256sum"] { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.root.appending(path: "bin/\(name)").path) }
        let tools = ["STUB_UNAME": "Linux x86_64", "STUB_BIN": box.root.appending(path: "bin").path]
        let fetched = try run(environment: tools)
        #expect(fetched.binary == .file(content: Self.payload, executable: true), "\(fetched.output)")
        #expect(try run(script: "run-cli.sh", arguments: ["locations"], existing: .file(Self.payload, mode: 0o755), environment: tools).ran)
    }

    // spectra-scenario: citation-order / A slow download delays no session
    @Test func `The hook runs in the background`() throws {
        let url = repositoryRoot.appendingPathComponent("plugins/propositions/hooks/hooks.json")
        let object = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
        let hooks = try #require(object["hooks"]?["SessionStart"]?.first?["hooks"] as? [[String: Any]])
        try #require(hooks.count == 1)
        #expect(hooks[0]["async"] as? Bool == true && (hooks[0]["command"] as? String)?.hasSuffix("/hooks/fetch-cli.sh") == true)
    }

    // spec-example: citation-order / the hook is silent when the pinned binary is already there
    @Test func `Does nothing and prints nothing when the pinned binary is already there`() throws {
        let outcome = try run(existing: .file(Self.payload, mode: 0o755))
        #expect(outcome.exitCode == 0)
        #expect(outcome.output.isEmpty)
        #expect(outcome.calls.isEmpty)
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(outcome.others.isEmpty)
    }

    // spec-example: citation-order / partial files of earlier downloads
    @Test func `The partial file of a download that was killed goes, that of a running one stays`() throws {
        let outcome = try run(partial: [".fetch.old123": 7200, ".fetch.new123": 300, "propositions-other": 7200])
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(outcome.others == ["bin/.fetch.new123", "bin/propositions-other"])
    }

    // spec-example: citation-order / the hook replaces what is not the pinned binary
    @Test(arguments: [("cut off", 0o755), (payload, 0o644)])
    func `Replaces a file with other content, or one that cannot be run`(content: String, mode: Int) throws {
        let outcome = try run(existing: .file(content, mode: mode))
        #expect(outcome.exitCode == 0)
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(outcome.calls.contains { $0.hasPrefix("curl ") })
        #expect(outcome.others.isEmpty)
    }

    // spec-example: citation-order / the hook leaves the binary of another pin alone
    @Test func `Leaves the binary of another pin where it is`() throws {
        let other = "f".padding(toLength: 64, withPad: "f", startingAt: 0)
        // The lock names another hash; the file at the first pin's path stands for another pin's binary.
        let outcome = try run(lock: Self.lock(hash: other, team: Self.team), existing: .file(Self.payload, mode: 0o755),
                              environment: ["STUB_CURL_FAIL": "1"])
        #expect(outcome.exitCode == 0)
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
        #expect(try Self.told(outcome.output).contains("could not download"))
        #expect(outcome.others.isEmpty)
    }

    // spec-example: citation-order / a failed check leaves no binary
    @Test(arguments: [
        (["STUB_PAYLOAD": "something else\n"], team, "pinned SHA-256"),
        (["STUB_PAYLOAD": ""], team, "pinned SHA-256"),
        ([:], "OTHERTEAM9", "Developer ID signature of the pinned team"),
        (["STUB_BAD_SIGNATURE": "1"], team, "Developer ID signature of the pinned team"),
        (["STUB_CURL_FAIL": "1"], team, "could not download"),
    ] as [([String: String], String, String)])
    func `Installs nothing, and leaves nothing in its place, when a check fails`(
        environment: [String: String], signer: String, message: String
    ) throws {
        let outcome = try run(signer: signer, existing: .file("cut off", mode: 0o755), environment: environment)
        #expect(outcome.exitCode == 0)
        #expect(outcome.binary == .nothing)
        #expect(try Self.told(outcome.output).contains(message))
        #expect(outcome.others.isEmpty)
    }

    // spec-example: citation-order / the hook does nothing outside its own data directory
    @Test(arguments: [
        ("propositions-test", ["STUB_UNAME": "FreeBSD amd64"]),
        ("propositions-test", ["STUB_UNAME": "Linux riscv64"]),
        ("codex-openai-codex", [:]),
        ("my-propositions", [:]),
    ])
    func `Leaves everything as it is on another system or in a directory named for another plugin`(
        dataName: String, environment: [String: String]
    ) throws {
        let outcome = try run(dataName: dataName, existing: .file("cut off", mode: 0o755), environment: environment)
        #expect(outcome.exitCode == 0)
        #expect(outcome.output.isEmpty)
        #expect(outcome.calls.isEmpty)
        #expect(outcome.binary == .file(content: "cut off", executable: true))
        #expect(outcome.others.isEmpty)
    }

    @Test func `Does nothing without a plugin data directory`() throws {
        let outcome = try run(dataName: nil)
        #expect(outcome.exitCode == 0)
        #expect(outcome.output.isEmpty)
        #expect(outcome.calls.isEmpty)
        #expect(outcome.others.isEmpty)
    }

    // spec-example: citation-order / the hook writes through no link and into no directory
    @Test func `Fetches nothing when the directory for the binary is a link`() throws {
        let outcome = try run(binIsLink: true)
        #expect(outcome.exitCode == 0)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(try Self.told(outcome.output).contains("is a link"))
        #expect(outcome.calls.isEmpty)
        #expect(outcome.others.isEmpty)
    }

    @Test func `Fetches nothing when a directory is where the binary goes`() throws {
        let outcome = try run(existing: .directory)
        #expect(outcome.exitCode == 0)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(try Self.told(outcome.output).contains("cannot remove"))
        #expect(outcome.calls.isEmpty)
        #expect(outcome.others == ["bin/propositions-\(Self.hash)/inside"])
    }

    // spec-example: citation-order / the hook says what it needs
    @Test(arguments: ["curl", "gzip"]) func `Says which of the two programs it needs is missing`(program: String) throws {
        // A PATH with links to what the script calls, and without that one.
        let box = try Manuscript(["hooks/cli.lock": Self.goodLock]), manager = FileManager.default
        defer { withExtendedLifetime(box) {} }
        let tools = box.root.appending(path: "tools"), script = box.root.appending(path: "hooks/fetch-cli.sh")
        try manager.createDirectory(at: tools, withIntermediateDirectories: true)
        for name in ["dirname", "basename", "uname", "tr", "wc", "cut", "rm", "mkdir", "find", "mktemp", "curl", "gzip"] where name != program {
            let found = try #require(["/usr/bin/", "/bin/"].map { $0 + name }.first { manager.isExecutableFile(atPath: $0) }, "\(name)")
            try manager.createSymbolicLink(atPath: tools.appending(path: name).path, withDestinationPath: found)
        }
        try manager.copyItem(at: repositoryRoot.appending(path: "plugins/propositions/hooks/fetch-cli.sh"), to: script)
        let process = Process(), pipe = Pipe(), data = box.root.appending(path: "propositions-test")
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [script.path]
        process.environment = ["PATH": tools.path, "CLAUDE_PLUGIN_DATA": data.path]
        (process.standardOutput, process.standardError) = (pipe, pipe)
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        #expect(process.terminationStatus == 0 && Self.lines(output).count == 1)
        #expect(try Self.told(output).contains("\(program) is not installed, so the command-line tool was not fetched"), "\(output)")
        #expect(!manager.fileExists(atPath: data.path))
    }

    static let unusableLocks: [(String?, Int, String)] = [
        ("version=9.9.9\nsha256=\(hash)\nteam=\(team)\n", 0o644, "linux-x86_64"),
        ("version=9.9.9\nsha256=\(hash)\nteam=\(team)\nlinux-x86_64=\(hash)\n", 0o644, "linux-aarch64"),
        ("version=9.9.9\nsha256=\(hash)\nteam=\(team)\nlinux-aarch64=\(hash)\nlinux-x86_64=\(hash)\n", 0o644, "linux-x86_64"),
        ("version=9.9.9\nsha256=\(hash)\nteam=\(team)\n\(linux("abc"))", 0o644, "linux-x86_64"),
        ("version=9.9.9\nsha256=\(hash)\nteam=\(team)\n\(linux(hash, hash.uppercased()))", 0o644, "linux-aarch64"),
        ("version=1.0;rm\nsha256=\(hash)\nteam=\(team)\n", 0o644, "version"),
        ("version=1.0\nsha256=\(hash)\nteam=\(team)\n", 0o644, "version"),
        ("version=1..0\nsha256=\(hash)\nteam=\(team)\n", 0o644, "version"),
        ("version=1.0.0.0\nsha256=\(hash)\nteam=\(team)\n", 0o644, "version"),
        ("version=1.0.0\nsha256=abc\nteam=\(team)\n", 0o644, "sha256"),
        ("version=1.0.0\nsha256=\(hash.uppercased())\nteam=\(team)\n", 0o644, "sha256"),
        ("version=9.9.9\nsha256=\(hash)\nteam=\n", 0o644, "team"),
        ("version=9.9.9\nsha256=\(hash)\nteam=short\n", 0o644, "team"),
        ("version=9.9.9\nversion=2.0.0\nsha256=\(hash)\nteam=\(team)\n\(linux())", 0o644, "form"),
        (goodLock + "extra=1\n", 0o644, "form"),
        (goodLock + "\n", 0o644, "form"),
        (goodLock + "\0", 0o644, "form"),
        ("version=9.9.9\0\nsha256=\(hash)\nteam=\(team)\n", 0o644, "form"),
        ("sha256=\(hash)\nversion=9.9.9\nteam=\(team)\n", 0o644, "version"),
        ("", 0o644, "version"),
        (nil, 0o644, "form"),
        // A file without permission to read is unreadable only to a user who is not root.
    ] + (getuid() == 0 ? [] : [(goodLock, 0o000, "form")])

    // spec-example: citation-order / an unusable lock file fetches nothing
    @Test(arguments: unusableLocks)
    func `Fetches nothing when the lock file is unusable`(lock: String?, mode: Int, part: String) throws {
        let outcome = try run(lock: lock, lockMode: mode)
        #expect(outcome.exitCode == 0)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(try Self.told(outcome.output).contains("no usable \(part)"))
        #expect(outcome.calls.isEmpty)
        #expect(outcome.binary == .nothing)
        #expect(outcome.others.isEmpty)
    }

    @Test func `A lock file without a final newline is read`() throws {
        let outcome = try run(lock: String(Self.goodLock.dropLast()))
        #expect(outcome.binary == .file(content: Self.payload, executable: true))
    }

    // spec-example: citation-order / the repository's lock file has the five fields
    @Test func `The lock file has a version, a hash for each system and the signing team`() throws {
        let lock = try String(contentsOf: repositoryRoot.appendingPathComponent("plugins/propositions/hooks/cli.lock"),
                              encoding: .utf8)
        // Five lines, with or without the newline after the fifth, and nothing after it.
        var lines = lock.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.count == 6, lines[5].isEmpty { lines.removeLast() }
        try #require(lines.count == 5)
        #expect(lines[0].wholeMatch(of: /version=[0-9]+\.[0-9]+\.[0-9]+/) != nil)
        #expect(lines[1].wholeMatch(of: /sha256=[0-9a-f]{64}/) != nil)
        #expect(lines[2] == "team=6W377FS7BS")
        #expect(lines[3].wholeMatch(of: /linux-x86_64=[0-9a-f]{64}/) != nil && lines[4].wholeMatch(of: /linux-aarch64=[0-9a-f]{64}/) != nil)
        #expect(Set([lines[1], lines[3], lines[4]].map { $0.suffix(64) }).count == 3)
    }

    // MARK: run-cli.sh

    // spec-example: citation-order / the launcher runs the pinned binary with the arguments it is given
    @Test(arguments: [0, 1, 2] as [Int32])
    func `Runs the pinned binary with the arguments it is given and exits as it does`(status: Int32) throws {
        let outcome = try run(script: "run-cli.sh", arguments: ["cite-order", "--tex", "a b.tex"],
                              existing: .file(Self.payload, mode: 0o755), environment: ["STUB_EXIT": "\(status)"])
        #expect(outcome.exitCode == status)
        #expect(outcome.output == "3\n[cite-order]\n[--tex]\n[a b.tex]\n")
        #expect(outcome.ran)
    }

    // spec-example: citation-order / the launcher runs nothing but the pinned binary
    @Test(arguments: [
        (Existing?.none, false, "is not installed"),
        (.file("#!/bin/sh\necho 1\n", mode: 0o755), false, "does not have the pinned SHA-256"),
        (.file(payload, mode: 0o644), false, "is not installed"),
        (.directory, false, "is not installed"),
        (.linkToPinned, false, "is not installed"),
        (.file(payload, mode: 0o755), true, "is not installed"),
    ] as [(Existing?, Bool, String)])
    func `Runs nothing, and says so with exit 3, when the pinned binary is not there`(
        existing: Existing?, binIsLink: Bool, message: String
    ) throws {
        // With a linked `bin`, the matching executable is put behind the link.
        let outcome = try run(script: "run-cli.sh", arguments: ["cite-order"], existing: existing, binIsLink: binIsLink)
        #expect(outcome.exitCode == 3)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(outcome.output.hasPrefix("propositions: NOT RUN ("))
        #expect(outcome.output.contains(message))
        #expect(!outcome.ran)
    }

    @Test(arguments: ["codex-openai-codex", nil] as [String?])
    func `Runs nothing for a directory named for another plugin, or for none`(dataName: String?) throws {
        let outcome = try run(script: "run-cli.sh", arguments: ["cite-order"], dataName: dataName,
                              existing: .file(Self.payload, mode: 0o755))
        #expect(outcome.exitCode == 3)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(outcome.output.hasPrefix("propositions: NOT RUN (the plugin's data directory"))
        #expect(!outcome.ran)
    }

    // spec-example: citation-order / the launcher runs nothing with an unusable lock
    @Test(arguments: unusableLocks.filter { $0.2 != "sha256" })
    func `Runs nothing with an unusable lock, though the binary is there`(lock: String?, mode: Int, part: String) throws {
        // Every row but the two with another `sha256` value. The matching executable is in place,
        // so only the lock's form can stop the launcher.
        let outcome = try run(script: "run-cli.sh", arguments: ["cite-order"], lock: lock, lockMode: mode,
                              existing: .file(Self.payload, mode: 0o755))
        #expect(outcome.exitCode == 3)
        #expect(Self.lines(outcome.output).count == 1)
        #expect(outcome.output.hasPrefix("propositions: NOT RUN ("))
        #expect(outcome.output.contains("cli.lock"))
        #expect(!outcome.ran)
    }

    @Test func `Runs nothing without a subcommand`() throws {
        let outcome = try run(script: "run-cli.sh", existing: .file(Self.payload, mode: 0o755))
        #expect(outcome.exitCode == 3)
        #expect(outcome.output.hasPrefix("propositions: NOT RUN (usage"))
        #expect(!outcome.ran)
    }

    static let citeOrderCall = #""${CLI[@]}" cite-order --jsonl="$JSONL" --tex="$TEX""#
    static let outlineCheckCall = #""${CLI[@]}" outline check -- "$LEDGER""#
    /// The line that names the launcher, and the calls through it: the skill holds each inside a code fence, exactly once.
    static let launcherLine =
        ##"CLI=(bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}")   # the launcher"##
    static let launcherCalls = [
        launcherLine, citeOrderCall, outlineCheckCall,
        #""${CLI[@]}" validate ledger --jsonl="$JSONL" --meta="$META" --tex="$TEX""#,
        ##""${CLI[@]}" validate structure --jsonl="$JSONL" --vocabulary="$VOCABULARY"   # add --partial for a draft"##,
        #""${CLI[@]}" validate verification --records="$LEDGER/verification.jsonl" --ledger="$JSONL""#,
        #""${CLI[@]}" overlap --jsonl="$JSONL" --tex="$TEX""#,
        #""${CLI[@]}" placement --jsonl="$JSONL""#,
        #""${CLI[@]}" placeholders --tex="$TEX""#,
        #""${CLI[@]}" single-sentence-paragraphs --tex="$TEX" --jsonl="$JSONL""#,
        #""${CLI[@]}" symbol-order --jsonl="$JSONL""#,
    ]

    /// What keeps a skill's text from calling the tool other than through the launcher. Inside a
    /// code fence (backticks or tildes, indented or not), the lines that name the tool, its
    /// launcher, a subcommand or the data directory are the lines of `launcherCalls`, each exactly
    /// once; prose outside a fence may name them.
    static func launcherProblems(in skill: String) -> [String] {
        var problems: [String] = []
        var fenced = false
        var counts = Dictionary(uniqueKeysWithValues: launcherCalls.map { ($0, 0) })
        let names = ["run-cli.sh", "CLI[@]", "$CLI", "cite-order", "CLAUDE_PLUGIN_DATA", "propositions outline", "bin/propositions"]
        for line in skill.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let start = line.drop { $0 == " " || $0 == "\t" }
            if start.hasPrefix("```") || start.hasPrefix("~~~") { fenced.toggle(); continue }
            guard fenced else { continue }
            if counts[line] != nil { counts[line, default: 0] += 1; continue }
            if names.contains(where: line.contains) || start.wholeMatch(of: /propositions(?:[\s;|&<>()].*)?/) != nil
                || line.hasSuffix("\\") && line.contains("propositions") {
                problems.append("a command line other than the launcher calls: \(line)")
            }
        }
        for call in launcherCalls where counts[call] != 1 {
            problems.append("the launcher call occurs \(counts[call] ?? 0) times inside code fences, not once: \(call)")
        }
        if skill.contains(".claude/plugins/data") { problems.append("a fixed path to a data directory") }
        return problems
    }

    /// The launcher's line and the calls, each in a fence of its own, as the skill writes them.
    static let bothCalls = launcherCalls.map { "```bash\n\($0)\n```\n" }.joined(separator: "\nMore.\n\n")
    static func calls(without call: String) -> String { bothCalls.replacingOccurrences(of: call, with: "true") }

    // spec-example: citation-order / the skill calls the binary only through the launcher
    @Test func `The skill calls the binary only through the launcher`() throws {
        let skill = try String(
            contentsOf: repositoryRoot.appendingPathComponent("plugins/propositions/skills/prop-validate/SKILL.md"),
            encoding: .utf8)
        #expect(Self.launcherProblems(in: skill) == [])
    }

    @Test(arguments: [
        "```bash\npropositions cite-order  --jsonl \"$JSONL\" --tex \"$TEX\"\n```",
        "```bash\npropositions \\\n  cite-order\n```",
        "```bash\npropositions\n```",
        "```bash\n\"$HOME/.claude/plugins/data/propositions-x/bin/propositions-abc\" cite-order\n```",
        "```bash\n[ -x \"$CLI\" ] && \"$CLI\" cite-order\n```",
        "~~~bash\npropositions cite-order\n~~~",
        "   ```bash\n   propositions cite-order\n   ```",
        "```bash\n\(citeOrderCall)\n```",
        // The outline check: a second call, a call with other spacing, a call by another path.
        "```bash\n\(outlineCheckCall)\n```",
        "```bash\n\"${CLI[@]}\" outline check  -- \"$LEDGER\"\n```",
        "```bash\nbash \"$PLUGIN_ROOT/hooks/run-cli.sh\" \"${CLAUDE_PLUGIN_DATA}\" outline check -- \"$LEDGER\"\n```",
        "```bash\n\"${CLI[@]}\" placeholders --tex=\"$TEX\" --write\n```",
        "```bash\npropositions outline check -- \"$LEDGER\"\n```",
        // A line that starts with `propositions` and goes on with a shell operator, not a space.
        "```bash\npropositions;\n```",
        "```bash\npropositions|tee out.txt\n```",
        "~~~\n  propositions&&true\n~~~",
        "```bash\npropositions&&x\n```",
    ])
    func `A second way of calling the tool in the skill is found`(block: String) throws {
        let skill = "Text.\n\n\(Self.bothCalls)\n\(block)\n"
        #expect(!Self.launcherProblems(in: skill).isEmpty)
        #expect(Self.launcherProblems(in: "Text.\n\n\(Self.bothCalls)").isEmpty)
        #expect(!Self.launcherProblems(in: "No call at all.\n").isEmpty)
    }

    /// "Starts with `propositions`" means the command name: the word followed by the end of the
    /// line, white space or a shell operator. A line that starts with a longer word, such as a
    /// variable, is not a call. A backquote is not a shell operator: a command substitution written
    /// right after the word makes it part of a longer word. This is the rule for a line's first
    /// word only; a line that ends with a backslash is reported whenever it contains the word.
    @Test(arguments: ["```bash\npropositions_tmp=1\n```", "```bash\npropositionsX --jsonl a\n```",
                      "```bash\npropositions`printf X` --jsonl a\n```"])
    func `A longer word that begins with propositions is not a call of the tool`(block: String) {
        #expect(Self.launcherProblems(in: "Text.\n\n\(Self.bothCalls)\n\(block)\n") == [])
    }

    /// A line continued with a backslash is reported when it contains `propositions` anywhere, a
    /// longer word included: the boundary of the first word does not apply to it.
    @Test(arguments: ["```bash\npropositions_tmp=1 \\\n  true\n```", "```bash\nx propositionsX \\\n  y\n```"])
    func `A continued line that contains propositions is reported`(block: String) {
        #expect(Self.launcherProblems(in: "Text.\n\n\(Self.bothCalls)\n\(block)\n")
                    == ["a command line other than the launcher calls: \(block.split(separator: "\n")[1])"])
    }

    /// Each of the calls is required inside a fence: missing, written only in prose, or
    /// written twice, it is named.
    @Test(arguments: [
        (calls(without: outlineCheckCall), [missing(outlineCheckCall, 0)]),
        (calls(without: outlineCheckCall) + "\nRun `\(outlineCheckCall)`.\n\n\(outlineCheckCall)\n", [missing(outlineCheckCall, 0)]),
        ("\(bothCalls)\n```bash\n\(outlineCheckCall)\n```\n", [missing(outlineCheckCall, 2)]),
        (calls(without: citeOrderCall), [missing(citeOrderCall, 0)]),
        (calls(without: launcherLine), [missing(launcherLine, 0)]),
    ])
    func `A launcher call that is missing or repeated is named`(skill: String, expected: [String]) {
        #expect(Self.launcherProblems(in: skill) == expected)
    }

    static func missing(_ call: String, _ times: Int) -> String {
        "the launcher call occurs \(times) times inside code fences, not once: \(call)"
    }
}
