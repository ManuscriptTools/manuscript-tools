import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The few places where macOS and Linux differ, so that the package builds with a Swift toolchain on both (issue 328).
enum Platform {
    /// The SHA-256 of the data: from CryptoKit where it is there, otherwise from `plainSHA256`.
    static func sha256(_ data: Data) -> [UInt8] {
        #if canImport(CryptoKit)
        return Array(SHA256.hash(data: data))
        #else
        return plainSHA256(data)
        #endif
    }

    static func sha256Text(_ data: Data) -> String { sha256(data).map { String(format: "%02x", $0) }.joined() }

    /// Gives the file another name that nothing has, in the step that looks whether it is free. Nil when that is
    /// done, otherwise the error number: EEXIST when the name is taken, ENOTSUP when the disk cannot do it.
    static func renameToFreeName(_ from: String, _ to: String) -> Int32? {
        #if canImport(Darwin)
        return renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? nil : errno
        #else
        return linkToFreeName(from, to)
        #endif
    }

    /// The same with a second name: `link` takes no name that is taken.
    static func linkToFreeName(_ from: String, _ to: String) -> Int32? {
        guard link(from, to) == 0 else { return [EPERM, EMLINK, ENOSYS].contains(errno) ? ENOTSUP : errno }
        return unlink(from) == 0 ? nil : errno
    }

    /// The times of the last writing and of the last change.
    static func times(_ info: stat) -> [timespec] {
        #if canImport(Darwin)
        return [info.st_mtimespec, info.st_ctimespec]
        #else
        return [info.st_mtim, info.st_ctim]
        #endif
    }

    /// SHA-256 as FIPS 180-4 writes it.
    static func plainSHA256(_ data: Data) -> [UInt8] {
        var state: [UInt32] = [0x6a09_e667, 0xbb67_ae85, 0x3c6e_f372, 0xa54f_f53a, 0x510e_527f, 0x9b05_688c, 0x1f83_d9ab, 0x5be0_cd19]
        var message = [UInt8](data)
        message.append(0x80)
        message += [UInt8](repeating: 0, count: (120 - message.count % 64) % 64)
        message += (0..<8).map { UInt8(truncatingIfNeeded: (UInt64(data.count) &* 8) >> (56 - 8 * UInt64($0))) }
        func rotated(_ value: UInt32, _ count: UInt32) -> UInt32 { value >> count | value << (32 - count) }
        var words = [UInt32](repeating: 0, count: 64)
        for block in stride(from: 0, to: message.count, by: 64) {
            for index in 0..<16 { words[index] = (0..<4).reduce(0) { $0 << 8 | UInt32(message[block + 4 * index + $1]) } }
            for index in 16..<64 {
                let early = words[index - 15], late = words[index - 2]
                let first = rotated(early, 7) ^ rotated(early, 18) ^ (early >> 3)
                let second = rotated(late, 17) ^ rotated(late, 19) ^ (late >> 10)
                words[index] = words[index - 16] &+ first &+ words[index - 7] &+ second
            }
            var (a, b, c, d) = (state[0], state[1], state[2], state[3])
            var (e, f, g, h) = (state[4], state[5], state[6], state[7])
            for index in 0..<64 {
                let mixed = rotated(e, 6) ^ rotated(e, 11) ^ rotated(e, 25)
                let chosen = (e & f) ^ (~e & g)
                let one = h &+ mixed &+ chosen &+ rounds[index] &+ words[index]
                let two = (rotated(a, 2) ^ rotated(a, 13) ^ rotated(a, 22)) &+ ((a & b) ^ (a & c) ^ (b & c))
                (h, g, f, e, d, c, b, a) = (g, f, e, d &+ one, c, b, a, one &+ two)
            }
            for (index, value) in [a, b, c, d, e, f, g, h].enumerated() { state[index] &+= value }
        }
        return state.flatMap { word in (0..<4).map { UInt8(truncatingIfNeeded: word >> (24 - 8 * UInt32($0))) } }
    }

    private static let rounds: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]
}

extension String {
    /// The parts of the text between its line feeds. A carriage return before a line feed stays in its part.
    /// `components(separatedBy:)` does this on macOS; on Linux it finds no line feed in CRLF, which is one
    /// character there, and gives the whole text as one part (issue 337).
    var feedLines: [String] { unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map { String($0) } }
}
