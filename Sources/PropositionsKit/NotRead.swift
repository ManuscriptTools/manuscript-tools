/// What of a bibliography was not read, each with its name and the reason. Thousands of entries can have one reason,
/// so after 100 of them the rest are counted.
struct NotRead {
    static let most = 100

    private var named: [String] = []
    private var counts: [String: Int] = [:]
    /// The reasons that more than 100 have, in the order in which they passed it.
    private var many: [(one: String, more: String, reason: String)] = []

    var isEmpty: Bool { named.isEmpty }

    /// `name` is what follows `one`, such as `tide at refs.bib:3`; `reason` begins with "which".
    mutating func add(_ one: String, _ more: String, _ name: String, _ reason: String) {
        let count = counts["\(one) \(reason)", default: 0] + 1
        counts["\(one) \(reason)"] = count
        if count <= Self.most { named.append("the \(one) \(name), \(reason)") } else if count == Self.most + 1 { many.append((one, more, reason)) }
    }

    mutating func addEntry(_ name: String, _ reason: String) { add("entry", "entries", name, reason) }

    var lines: [String] {
        named + many.map { item in
            let left = counts["\(item.one) \(item.reason)"]! - Self.most
            return left == 1 ? "1 more \(item.one), \(item.reason)" : "\(left) more \(item.more), each of \(item.reason)"
        }
    }
}
