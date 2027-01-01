import Foundation
import Testing
@testable import PropositionsKit

/// The gates of scripts/release-signed.sh that need no signing identity, run with stand-ins
/// for swift, swiftly, container, git, codesign, xcrun, ditto and gh. Nothing is signed, tagged or published.
struct ReleaseScriptTests {
    let script = repositoryRoot.appendingPathComponent("scripts/release-signed.sh").path

    struct Outcome {
        let exitCode: Int32
        let output: String
        let calls: String
    }

    static let binaries = ["propositions", "tschema-check", "cite-check"]
    static let architectures = ["x86_64", "aarch64"]
    static let linuxSwift = "6.4.1"
    static let linuxSDK = "swift-6.4.1-RELEASE_static-linux-0.1.0"

    /// Runs the script with stand-in tools. `notary` is the status the stand-in notarytool reports,
    /// for the binary `refused` only when it is given. The stand-in build leaves out `unbuilt`, and
    /// `stale` reports another version. `old` is there before the build, with the right version.
    /// The stand-in Linux build leaves out `unbuiltLinux`, and the stand-in Linux reports another version
    /// for `staleLinux`; both are written `<architecture>/<binary>`. `linuxCode` is how `outline approve`
    /// ends there, and `changedLater` is a change of the working tree during the build.
    /// Each stand-in binary has its own content, so that one in the place of another shows.
    func run(version: String?, notary: String = "Accepted", refused: String = "", unbuilt: String = "", stale: String = "", old: String = "",
             unbuiltLinux: String = "", staleLinux: String = "", linuxSwift: String? = linuxSwift, linuxSDK: String = linuxSDK,
             linuxCode: Int = 2, changedLater: Bool = false, dirty: Bool = false, tagElsewhere: Bool = false,
             developerID: String? = "TESTID") throws -> Outcome {
        let fm = FileManager.default
        let box = fm.temporaryDirectory.appendingPathComponent("release-test-\(UUID().uuidString)")
        let tools = box.appendingPathComponent("tools")
        let built = box.appendingPathComponent("built")
        try fm.createDirectory(at: tools, withIntermediateDirectories: true)
        try fm.createDirectory(at: built, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: box) }
        if !old.isEmpty {
            let left = built.appendingPathComponent(old)
            try "#!/bin/sh\necho \(PropositionsVersion.current)\n# \(old)\n".write(to: left, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: left.path)
        }
        let log = box.appendingPathComponent("calls.log").path
        let current = PropositionsVersion.current
        let stubs: [String: String] = [
            "swift": """
                echo "swift $*" >> "\(log)"
                case "$*" in
                  *--show-bin-path*) echo "\(built.path)" ;;
                  build*) for name in \(Self.binaries.joined(separator: " ")); do
                      [ "$name" != "\(unbuilt)" ] || continue
                      reported="\(current)"; [ "$name" != "\(stale)" ] || reported=0.0.1
                      printf '#!/bin/sh\\necho %s\\n# %s\\n' "$reported" "$name" > "\(built.path)/$name"; /bin/chmod +x "\(built.path)/$name"
                    done ;;
                esac
                """,
            // The last argument names the version of Swift. A build is stripped into another file.
            "swiftly": """
                echo "swiftly $*" >> "\(log)"
                case "$*" in *x86_64-swift-linux-musl*) a=x86_64 ;; *aarch64-swift-linux-musl*) a=aarch64 ;; *) a= ;; esac
                case "$*" in
                  "run swift sdk list"*) echo swift-6.4.0-RELEASE_static-linux-0.1.0; echo "\(linuxSDK)" ;;
                  *--show-bin-path*) echo "\(built.path)/$a" ;;
                  "run swift build"*) mkdir -p "\(built.path)/$a"; for name in \(Self.binaries.joined(separator: " ")); do
                      [ "$a/$name" = "\(unbuiltLinux)" ] || printf 'debug\n# %s %s\n' "$a" "$name" > "\(built.path)/$a/$name"
                    done ;;
                  "run llvm-objcopy --strip-all"*) sed 1d "$4" > "$5" ;;
                esac
                """,
            // container run --rm --arch <machine> -v <directory>:/built:ro <image> /built/<binary> --version
            "container": """
                case "$*" in *" -e TZ=Asia/Taipei "*" /built/propositions outline approve "*) echo "container $4 zone" >> "\(log)"; exit \(linuxCode) ;; esac
                echo "container $4 $7 ${8##*/} $9" >> "\(log)"
                [ "${8%/*}" = /built ] && a=$(sed -n "s/^# \\(.*\\) ${8##*/}$/\\1/p" "${6%:/built:ro}/${8##*/}") || exit 1
                [ "$a/${8##*/}" = "\(staleLinux)" ] && echo 0.0.1 || echo "\(current)"
                """,
            "git": """
                echo "git $*" >> "\(log)"
                case "$1" in
                  status) [ -z "$STUB_DIRTY" ] && { [ -z "$STUB_LATER" ] || [ "$(grep -c '^git status' "\(log)")" = 1 ]; } || echo " M Sources/changed.swift" ;;
                  rev-parse) case "$*" in
                      *--verify*) [ -n "$STUB_TAG_ELSEWHERE" ] || exit 1 ;;
                      *"^{commit}"*) echo ffffffffffffffff ;;
                      *) echo 0123456789abcdef ;;
                    esac ;;
                esac
                """,
            "codesign": "for last; do :; done; echo \"codesign $1 ${last##*/}\" >> \"\(log)\"",
            "ditto": "echo \"ditto\" >> \"\(log)\"; : > \"$4\"",
            "xcrun": """
                echo "xcrun $1 $2 ${3##*/}" >> "\(log)"
                status="\(notary)"; [ -z "\(refused)" ] || [ "${3##*/}" = "\(refused)-notarize.zip" ] || status=Accepted
                printf '{"id":"x","status":"%s"}\\n' "$status"
                """,
            "gh": """
                echo "gh $1 $2" >> "\(log)"
                for a in "$@"; do
                  [ -f "$a" ] || continue
                  echo "asset ${a##*/}" >> "\(log)"
                  case "$a" in *.gz) hash=$(gzip -dc "$a" | shasum -a 256); hash=${hash%% *}
                    [ "$hash" != "$(cat "${a%.gz}.sha256")" ] || echo "packed $(gzip -dc "$a") ${a##*/} $hash" >> "\(log)" ;; esac
                  [ -f "$a.sha256" ] || continue
                  hash=$(shasum -a 256 "$a"); hash=${hash%% *}
                  [ "$hash" != "$(cat "$a.sha256")" ] || echo "hash $(sed -n 's/^# //p' "$a") ${a##*/} $hash" >> "\(log)"
                done
                """,
        ]
        for (name, body) in stubs {
            let url = tools.appendingPathComponent(name)
            try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script]
        var environment = ["PATH": "\(tools.path):/usr/bin:/bin", "NOTARY_PROFILE": "test-profile",
                           "HOME": box.path, "TMPDIR": box.path]
        if let version { environment["VERSION"] = version }
        if let developerID { environment["DEVELOPER_ID"] = developerID }
        if let linuxSwift { environment["LINUX_SWIFT"] = linuxSwift }
        if dirty { environment["STUB_DIRTY"] = "1" }
        if changedLater { environment["STUB_LATER"] = "1" }
        if tagElsewhere { environment["STUB_TAG_ELSEWHERE"] = "1" }
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let calls = (try? String(contentsOfFile: log, encoding: .utf8)) ?? ""
        return Outcome(exitCode: process.terminationStatus, output: String(decoding: data, as: UTF8.self), calls: calls)
    }

    // spec-example: citation-order / the release script refuses a version that is not the package's
    @Test func `The release script refuses a version that is not the package's`() throws {
        let outcome = try run(version: "9.9.9")
        #expect(outcome.exitCode == 1)
        #expect(outcome.output.contains("VERSION (9.9.9) differs from Sources/PropositionsKit/Version.swift"))
        #expect(outcome.calls.isEmpty)  // it stopped before any tool ran

        let missing = try run(version: nil)
        #expect(missing.exitCode != 0)
        #expect(missing.output.contains("VERSION is required"))
        #expect(missing.calls.isEmpty)
    }

    // spec-example: citation-order / a notarization that is not accepted publishes nothing
    @Test func `A notarization that is not accepted publishes nothing`() throws {
        let outcome = try run(version: PropositionsVersion.current, notary: "Invalid")
        #expect(outcome.exitCode == 1)
        #expect(outcome.output.contains("the notarization of propositions was not accepted (status: Invalid)"))
        let calls = outcome.calls.feedLines
        let test = try #require(calls.firstIndex { $0.hasPrefix("swift test") })
        let build = try #require(calls.firstIndex { $0.hasPrefix("swift build") })
        let notarize = try #require(calls.firstIndex { $0.hasPrefix("xcrun notarytool submit") })
        #expect(test < build && build < notarize)  // the tests ran before the build and the notarization
        #expect(!outcome.calls.contains("git tag"))
        #expect(!outcome.calls.contains("git push"))
        #expect(!outcome.calls.contains("gh release"))
    }

    @Test func `A command that crashes in a Linux without time zones publishes nothing`() throws {
        let outcome = try run(version: PropositionsVersion.current, linuxCode: 133)
        #expect(outcome.exitCode == 1 && outcome.output.contains("in Linux x86_64, propositions outline approve exits with 133, not 2"))
        #expect(!outcome.calls.contains("xcrun") && !outcome.calls.contains("git tag") && !outcome.calls.contains("gh release"))
    }

    @Test func `A working tree that changed during the build is not tagged`() throws {
        let outcome = try run(version: PropositionsVersion.current, changedLater: true)
        #expect(outcome.exitCode == 1 && outcome.output.contains("changed during the build; nothing was tagged or published"))
        #expect(outcome.calls.contains("xcrun notarytool submit") && !outcome.calls.contains("git tag") && !outcome.calls.contains("git push") && !outcome.calls.contains("gh release"))
    }

    // spec-example: citation-order / an accepted notarization is tagged and published
    @Test func `An accepted notarization is tagged and published`() throws {
        let outcome = try run(version: PropositionsVersion.current, notary: "Accepted")
        #expect(outcome.exitCode == 0)
        let calls = outcome.calls.feedLines
        let test = try #require(calls.firstIndex { $0.hasPrefix("swift test") })
        let notarize = try #require(calls.lastIndex { $0.hasPrefix("xcrun notarytool submit") })
        let tag = try #require(calls.firstIndex { $0.hasPrefix("git tag propositions-cli-v\(PropositionsVersion.current)") })
        let release = try #require(calls.firstIndex(of: "gh release create"))
        #expect(test < notarize && notarize < tag && tag < release)
        // Each of the three was signed, verified and submitted, and is in the release with its hash.
        for name in Self.binaries {
            #expect(calls.contains("codesign --force \(name)") && calls.contains("codesign --verify \(name)"), "\(name)")
            #expect(calls.contains("xcrun notarytool submit \(name)-notarize.zip"), "\(name)")
            // The asset is this binary, its .sha256 is that of the asset, and the script printed the same.
            let hash = try #require(calls.first { $0.hasPrefix("hash \(name) \(name) ") }, "\(name)").suffix(64)
            #expect(outcome.output.feedLines.contains("  \(name) sha256=\(hash)"), "\(name)")
        }
        // Each Linux one was built with the version of Swift that was given, ran in Linux on its own
        // architecture, and is in the release, compressed, with the hash of the unpacked file.
        for architecture in Self.architectures {
            let options = "--swift-sdk \(Self.linuxSDK) --triple \(architecture)-swift-linux-musl"
            #expect(calls.contains { $0.hasPrefix("swiftly run swift build -c release \(options) ")
                && $0.hasSuffix(" --only-use-versions-from-resolved-file +\(Self.linuxSwift)") }, "\(architecture)")
            #expect(try #require(calls.firstIndex(of: "container \(architecture == "aarch64" ? "arm64" : "amd64") zone")) < tag)
            for name in Self.binaries {
                let ran = "container \(architecture == "aarch64" ? "arm64" : "amd64") docker.io/library/alpine:3 \(name) --version"
                #expect(try #require(calls.firstIndex(of: ran), "\(ran)") < tag)
                let asset = "\(name)-linux-\(architecture)"
                let hash = try #require(calls.first { $0.hasPrefix("packed # \(architecture) \(name) \(asset).gz ") }, "\(asset)").suffix(64)
                #expect(outcome.output.feedLines.contains("  \(asset) sha256=\(hash)"), "\(asset)")
            }
        }
        let assets = Self.binaries.flatMap { [$0, "\($0).sha256"] }
            + Self.architectures.flatMap { a in Self.binaries.flatMap { ["\($0)-linux-\(a).gz", "\($0)-linux-\(a).sha256"] } }
        #expect(calls.filter { $0.hasPrefix("asset ") } == assets.map { "asset \($0)" })
    }

    // spec-example: citation-order / one of the three binaries is not good
    @Test(arguments: binaries)
    func `Nothing is published when one of the three is missing, reports another version or is not accepted`(name: String) throws {
        let current = PropositionsVersion.current
        for (outcome, message) in [(try run(version: current, unbuilt: name), "the build did not produce"),
                                   (try run(version: current, unbuilt: name, old: name), "the build did not produce"),
                                   (try run(version: current, stale: name), "the built \(name) reports 0.0.1, not \(current)"),
                                   (try run(version: current, notary: "Invalid", refused: name), "the notarization of \(name) was not accepted (status: Invalid)")] {
            #expect(outcome.exitCode == 1 && outcome.output.contains(message), "\(outcome.output)")
            for call in ["git tag", "git push", "gh release"] { #expect(!outcome.calls.contains(call), "\(message): \(call)") }
        }
    }

    // spec-example: citation-order / one of the Linux binaries is not good
    @Test(arguments: architectures.flatMap { a in binaries.map { "\(a)/\($0)" } })
    func `Nothing is published when a Linux one is missing or reports another version in Linux`(one: String) throws {
        let current = PropositionsVersion.current
        let parts = one.components(separatedBy: "/")
        for (outcome, message) in [(try run(version: current, unbuiltLinux: one), "the build for Linux \(parts[0]) did not produce"),
                                   (try run(version: current, staleLinux: one), "in Linux \(parts[0]), \(parts[1]) reports 0.0.1, not \(current)")] {
            #expect(outcome.exitCode == 1 && outcome.output.contains(message), "\(outcome.output)")
            for call in ["xcrun", "git tag", "git push", "gh release"] { #expect(!outcome.calls.contains(call), "\(message): \(call)") }
        }
    }

    // spec-example: citation-order / the release script refuses a tree or a tag that is not the commit it builds
    @Test func `The release script refuses a tree or a tag that is not the commit it builds`() throws {
        let dirty = try run(version: PropositionsVersion.current, dirty: true)
        #expect(dirty.exitCode == 1)
        #expect(dirty.output.contains("the working tree is not clean"))
        #expect(!dirty.calls.contains("swift"))            // nothing was tested or built
        #expect(!dirty.calls.contains("gh release"))

        let tagged = try run(version: PropositionsVersion.current, tagElsewhere: true)
        #expect(tagged.exitCode == 1)
        #expect(tagged.output.contains("exists and names another commit"))
        #expect(!tagged.calls.contains("swift"))
        #expect(!tagged.calls.contains("git push"))

        let unsigned = try run(version: PropositionsVersion.current, developerID: nil)
        #expect(unsigned.exitCode != 0)
        #expect(unsigned.output.contains("DEVELOPER_ID is required"))
        #expect(unsigned.calls.isEmpty)

        let noLinux = try run(version: PropositionsVersion.current, linuxSwift: nil)
        #expect(noLinux.exitCode != 0)
        #expect(noLinux.output.contains("LINUX_SWIFT is required"))
        #expect(noLinux.calls.isEmpty)

        let noSDK = try run(version: PropositionsVersion.current, linuxSDK: "swift-6.4.10-RELEASE_static-linux-0.1.0")
        #expect(noSDK.exitCode == 1)
        #expect(noSDK.output.contains("there is no Static Linux SDK of Swift 6.4.1 on this Mac"))
        #expect(!noSDK.calls.contains("--triple") && !noSDK.calls.contains("git tag") && !noSDK.calls.contains("gh release"))
    }
}
