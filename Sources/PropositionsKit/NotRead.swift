/// Strings and entries of a bibliography that were not read, each with the reason. Thousands of entries can have one
/// reason, so after 100 of them the rest are counted.
struct NotRead {
    static let most = 100

    private var named: [Message] = []
    private var counts: [JSONKey: Int] = [:]
    /// The reasons that more than 100 have, in the order in which they passed it.
    private var many: [(key: JSONKey, one: String, more: String, reason: Message)] = []

    /// `name` is what follows `one`, such as `tide at refs.bib:3`; `reason` begins with "which".
    mutating func add(_ one: String, _ more: String, _ name: Message, _ reason: Message) {
        let key = JSONKey("\(one) \(reason.whole)"), count = counts[key, default: 0] + 1
        counts[key] = count
        if count <= Self.most { named.append("the \(one) \(name), \(reason)") } else if count == Self.most + 1 { many.append((key, one, more, reason)) }
    }

    mutating func addEntry(_ name: Message, _ reason: Message) { add("entry", "entries", name, reason) }

    var lines: [Message] {
        named + many.map { item in
            let left = counts[item.key]! - Self.most
            return left == 1 ? "1 more \(item.one), \(item.reason)" : "\(left) more \(item.more), each of \(item.reason)"
        }
    }
}

/// The records of the files of a bibliography that have no end, and the entries without a key (issue 333).
struct UnreadRecords {
    private var records: [(one: String, more: String, reason: Message, file: String, line: Int)] = []

    /// `directive` is `string`, `comment` or `preamble` for a record that is no entry.
    mutating func add(_ directive: String?, file: String, line: Int) {
        if let directive {
            records.append(("@\(directive)", "@\(directive)", "which has no end", file, line))
        } else {
            records.append(("entry", "entries", "which has no end or no key that can be read", file, line))
        }
    }

    /// Each with its line, after 100 of a kind their number.
    var lines: [Message] {
        var all = NotRead()
        for record in records { all.add(record.one, record.more, "at \(at: record.file, record.line)", record.reason) }
        return all.lines
    }

    /// For each file the number of each kind.
    var byFile: [Message] {
        var counts: [JSONKey: Int] = [:]
        func key(_ file: String, _ one: String) -> JSONKey { JSONKey("\(one) \(file)") }
        for record in records { counts[key(record.file, record.one), default: 0] += 1 }
        return records.compactMap { record in
            guard let count = counts.removeValue(forKey: key(record.file, record.one)) else { return nil }
            return count == 1 ? "the \(record.one) at \(record.file), \(record.reason)" : "\(count) \(record.more) at \(record.file), each of \(record.reason)"
        }
    }
}
