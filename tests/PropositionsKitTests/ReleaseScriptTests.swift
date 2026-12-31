import Foundation
import Testing
@testable import PropositionsKit

/// The gates of scripts/release-signed.sh that need no signing identity, run with stand-ins
/// for swift, git, codesign, xcrun, ditto and gh. Nothing is signed, tagged or published.
struct ReleaseScriptTests {
    let script = repositoryRoot.appendingPathComponent("scripts/release-signed.sh").path

    struct Outcome {
        let exitCode: Int32
        let output: String
        let calls: String
    }

    static let binaries = ["propositions", "tschema-check", "cite-check"]

    /// Runs the script with stand-in tools. `notary` is the status the stand-in notarytool reports,
    /// for the binary `refused` only when it is given. The stand-in build leaves out `unbuilt`, and
    /// `stale` reports another version. `old` is there before the build, with the right version.
    /// Each stand-in binary has its own content, so that one in the place of another shows.
    func run(version: String?, notary: String = "Accepted", refused: String = "", unbuilt: String = "", stale: String = "", old: String = "",
             dirty: Bool = false, tagElsewhere: Bool = false,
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
            "git": """
                echo "git $*" >> "\(log)"
                case "$1" in
                  status) [ -z "$STUB_DIRTY" ] || echo " M Sources/changed.swift" ;;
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
        if dirty { environment["STUB_DIRTY"] = "1" }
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
        let calls = outcome.calls.components(separatedBy: "\n")
        let test = try #require(calls.firstIndex { $0.hasPrefix("swift test") })
        let build = try #require(calls.firstIndex { $0.hasPrefix("swift build") })
        let notarize = try #require(calls.firstIndex { $0.hasPrefix("xcrun notarytool submit") })
        #expect(test < build && build < notarize)  // the tests ran before the build and the notarization
        #expect(!outcome.calls.contains("git tag"))
        #expect(!outcome.calls.contains("git push"))
        #expect(!outcome.calls.contains("gh release"))
    }

    // spec-example: citation-order / an accepted notarization is tagged and published
    @Test func `An accepted notarization is tagged and published`() throws {
        let outcome = try run(version: PropositionsVersion.current, notary: "Accepted")
        #expect(outcome.exitCode == 0)
        let calls = outcome.calls.components(separatedBy: "\n")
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
            #expect(outcome.output.components(separatedBy: "\n").contains("  \(name) sha256=\(hash)"), "\(name)")
        }
        #expect(calls.filter { $0.hasPrefix("asset ") } == Self.binaries.flatMap { ["asset \($0)", "asset \($0).sha256"] })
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
    }
}
