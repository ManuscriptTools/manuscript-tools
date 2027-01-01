import Foundation

/// Statistics on the labels of an article: the port of `_lib/move_metrics.py` (issue 328). A label is compared
/// as Python compares the keys of a dictionary, and every rate is rounded to four places as Python rounds it.
enum MoveMetrics {
    struct Agreement {
        let count: Int
        let raw: Double?
        /// Nil also when the two would agree by chance alone.
        let kappa: Double?
    }

    /// A row of a prediction: the group that is left out for it, what is known, and what is to be predicted.
    struct Row {
        let group: Int
        let condition: String
        let target: String
    }

    /// `round(value, 4)`: the decimal of four places that is nearest to the number as it is stored.
    static func rounded(_ value: Double) -> Double { Double(String(format: "%.4f", value)) ?? value }

    /// How often each value occurs, the values in the order in which they were first met.
    private struct Counter<Value: Hashable> {
        private(set) var values: [Value] = []
        private(set) var counts: [Value: Int] = [:]

        init(_ items: some Sequence<Value>) { for item in items { add(item) } }

        mutating func add(_ item: Value) {
            if counts[item] == nil { values.append(item) }
            counts[item, default: 0] += 1
        }
    }

    /// Cramér's V of two labellings; nil when either has fewer than two categories.
    static func cramersV(_ pairs: [(PythonKey, PythonKey)]) -> Double? {
        let rows = Counter(pairs.map(\.0)), columns = Counter(pairs.map(\.1))
        let smaller = min(rows.values.count, columns.values.count) - 1
        guard smaller >= 1 else { return nil }
        let cells = Counter(pairs.map { [$0.0, $0.1] }), n = Double(pairs.count)
        var chi2 = 0.0
        for a in rows.values {
            for b in columns.values {
                let expected = Double(rows.counts[a]! * columns.counts[b]!) / n
                let off = Double(cells.counts[[a, b]] ?? 0) - expected
                chi2 += off * off / expected
            }
        }
        return rounded((chi2 / Double(pairs.count * smaller)).squareRoot())
    }

    /// Raw agreement and Cohen's kappa.
    static func agreement(_ pairs: [(String, String)]) -> Agreement {
        let keys = pairs.map { (JSONKey($0.0), JSONKey($0.1)) }, n = pairs.count
        guard n > 0 else { return Agreement(count: 0, raw: nil, kappa: nil) }
        let observed = Double(keys.filter { $0.0 == $0.1 }.count) / Double(n)
        let first = Counter(keys.map(\.0)), second = Counter(keys.map(\.1))
        let chance = Double(first.values.reduce(0) { $0 + first.counts[$1]! * (second.counts[$1] ?? 0) }) / Double(n * n)
        return Agreement(count: n, raw: rounded(observed), kappa: chance == 1 ? nil : rounded((observed - chance) / (1 - chance)))
    }

    /// The share of the rows whose target is among the three most frequent of the other groups, given the
    /// condition. Without a row of another group with the condition, all the rows of the other groups count.
    static func leavingOneGroupOut(_ rows: [Row]) -> Double? {
        struct Part: Hashable { let group: Int?, condition: JSONKey? }
        guard !rows.isEmpty else { return nil }
        var tables: [Part: [JSONKey: Int]] = [:]
        for row in rows {
            for group in [nil, row.group] { for condition in [nil, JSONKey(row.condition)] {
                tables[Part(group: group, condition: condition), default: [:]][JSONKey(row.target), default: 0] += 1
            } }
        }
        /// The targets of the other groups, the most frequent first and those of one count by code points.
        func best(without group: Int, _ condition: JSONKey?) -> [JSONKey] {
            let own = tables[Part(group: group, condition: condition)] ?? [:]
            let rest = (tables[Part(group: nil, condition: condition)] ?? [:]).map { ($0.key, $0.value - (own[$0.key] ?? 0)) }.filter { $0.1 > 0 }
            return rest.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.scalars.lexicographicallyPrecedes($1.0.scalars) }.prefix(3).map(\.0)
        }
        var known: [Part: [JSONKey]] = [:], hits = 0
        for row in rows {
            let part = Part(group: row.group, condition: JSONKey(row.condition))
            let answer = known[part] ?? { let given = best(without: row.group, part.condition); return given.isEmpty ? best(without: row.group, nil) : given }()
            known[part] = answer
            if answer.contains(JSONKey(row.target)) { hits += 1 }
        }
        return rounded(Double(hits) / Double(rows.count))
    }
}
