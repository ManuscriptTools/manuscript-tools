import CryptoKit
import Foundation

/// Identifiers in the form of RFC 9562, version 7: 48 bits of time in milliseconds, 12 bits and 62 bits.
enum UUIDv7 {
    static func text(milliseconds: UInt64, a: UInt64, b: UInt64) -> String {
        let high = (milliseconds & 0xFFFF_FFFF_FFFF) << 16 | 0x7000 | a & 0xFFF
        let low = 0b10 << 62 | b & (1 << 62 - 1)
        let digits = [high, low].map { value in
            let hex = String(value, radix: 16)
            return String(repeating: "0", count: 16 - hex.count) + hex
        }.joined()
        var out = ""
        for (index, digit) in digits.enumerated() {
            if [8, 12, 16, 20].contains(index) { out.append("-") }
            out.append(digit)
        }
        return out
    }

    /// Identifiers that are random and strictly increase (section 6.2, method 1: the 12 bits are a counter).
    struct Source {
        private static let counterMax: UInt64 = 0xFFF
        /// The time in milliseconds.
        var clock: () -> UInt64 = { UInt64(Date().timeIntervalSince1970 * 1000) }
        /// Where the counter starts in each millisecond. Its top bit is clear, which leaves room to count.
        var start: () -> UInt64 = { .random(in: 0..<0x800) }
        /// 62 random bits.
        var random: () -> UInt64 = { .random(in: 0..<(1 << 62)) }
        private var last: (time: UInt64, counter: UInt64)?

        init() {}

        mutating func next() -> String {
            let now = clock()
            if let last, now <= last.time {
                // The same millisecond, or a clock that was set back.
                self.last = last.counter < Self.counterMax ? (last.time, last.counter + 1) : (last.time + 1, start())
            } else {
                last = (now, start())
            }
            return UUIDv7.text(milliseconds: last!.time, a: last!.counter, b: random())
        }
    }

    /// The identifier that `propositions migrate ids` gives to an id of a file: the same one on every run.
    static func migrated(file: String, id: String) -> String {
        let digest = Array(SHA256.hash(data: Data("\(file)::\(id)".utf8)))
        func number(_ bytes: ArraySlice<UInt8>) -> UInt64 { bytes.reduce(0) { $0 << 8 | UInt64($1) } }
        // The time is fixed: 2026-05-16T00:00:00Z.
        return text(milliseconds: 1_778_889_600_000, a: number(digest[0..<2]), b: number(digest[2..<10]))
    }
}
