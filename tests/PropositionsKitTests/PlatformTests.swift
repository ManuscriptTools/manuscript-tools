import Foundation
import Testing
@testable import PropositionsKit
#if canImport(CryptoKit)
import CryptoKit
#endif

/// What stands in for the functions that only macOS has (issue 328).
struct PlatformTests {
    @Test func `The SHA-256 of the package is that of the standard`() {
        #expect(Platform.plainSHA256(Data()).map { PythonFiles.hex($0) }.joined() == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(Platform.plainSHA256(Data("abc".utf8)).map { PythonFiles.hex($0) }.joined() == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        let long = Data(repeating: UInt8(ascii: "a"), count: 1_000_000)
        #expect(Platform.plainSHA256(long).map { PythonFiles.hex($0) }.joined() == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
    }

    #if canImport(CryptoKit)
    @Test func `It is that of CryptoKit for every length around a block`() {
        for count in 0...260 {
            let data = Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 37 &+ count) })
            #expect(Platform.plainSHA256(data) == Array(SHA256.hash(data: data)), "\(count) bytes")
        }
    }
    #endif

    /// On Linux Foundation gives a CRLF text back as one part when it splits it at line feeds; `feedLines` does not.
    @Test func `A text is split at each line feed, on every system`() throws {
        #expect("a\r\nb\r\n\nc".feedLines == ["a\r", "b\r", "", "c"] && "".feedLines == [""] && "a\n".feedLines == ["a", ""])
        #expect("a\u{2028}b\rc\n\u{301}d".feedLines == ["a\u{2028}b\rc", "\u{301}d"])
        for directory in ["Sources", "tests"] {
            let root = repositoryRoot.appendingPathComponent(directory)
            for name in try FileManager.default.subpathsOfDirectory(atPath: root.path) where name.hasSuffix(".swift") {
                let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
                #expect(!text.contains("components(separatedBy: \"\\n\"" + ")"), "\(directory)/\(name)")
            }
        }
    }

    @Test(arguments: [Platform.renameToFreeName, Platform.linkToFreeName])
    func `A file gets a name that is free and none that is taken`(rename: @Sendable (String, String) -> Int32?) throws {
        let box = try Manuscript(["a": "one\n", "b": "two\n"])
        let path = { (name: String) in box.root.appendingPathComponent(name).path }
        #expect(rename(path("a"), path("b")) == EEXIST)
        #expect(rename(path("a"), path("c")) == nil && rename(path("gone"), path("d")) == ENOENT)
        #expect(try FileManager.default.contentsOfDirectory(atPath: box.root.path).sorted() == ["b", "c"])
        #expect(try String(contentsOf: box.root.appendingPathComponent("b"), encoding: .utf8) == "two\n")
    }
}
