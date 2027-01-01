import ArgumentParser
import Foundation

/// Whether the dependency tree fits an article: the port of `structure-metrics.py` (issue 328). Its numbers are
/// reports; none of them changes the exit code.
struct StructureMetrics {
    struct Arcs {
        let total: Int
        /// Those that take part in at least one crossing.
        let crossing: Int

        init(_ arcs: [(group: Int, arc: StructureCheck.Arc)]) {
            total = arcs.count
            crossing = Set(StructureCheck.crossings(arcs).flatMap { [$0.0.owner, $0.1.owner] }).count
        }

        var proportion: Double { total == 0 ? 0 : MoveMetrics.rounded(Double(crossing) / Double(total)) }
    }

    struct Score {
        var evaluated = 0
        var hits = 0
    }

    let tree: StructureTree
    let moves: MoveReport?

    /// `compare` is the directory of another labelling of the same article.
    init(_ tree: StructureTree, _ inputs: StructureInputs, compare: String?) throws {
        self.tree = tree
        moves = try MoveReport(tree, inputs, compare: compare)
    }

    private var check: StructureCheck { tree.check }

    // MARK: - The numbers

    private func count(_ holds: (Int, StructureCheck.Head) -> Bool) -> Int { check.heads.filter { holds($0.key, $0.value) }.count }

    private var relations: [(name: String, count: Int)] {
        let found = check.records.compactMap { $0.data.has("head") ? $0.data["relation"]?.string : nil }
        return StructureVocabulary.relations.map { name in (name, found.filter { $0 == name }.count) }
    }

    private var also: Int { check.records.reduce(0) { $0 + ($1.data["also"]?.array?.count ?? 0) } }

    /// The length of the sentence part of the right frontier at each position, in order of size.
    private var frontiers: [Int] { (1...tree.total).map { tree.frontier($0).count }.sorted() }

    private static func median(_ sorted: [Int]) -> JSONValue {
        let middle = sorted.count / 2
        return sorted.count % 2 == 1 ? .whole(sorted[middle]) : .decimal(Double(sorted[middle - 1] + sorted[middle]) / 2)
    }

    private static func mean(_ values: [Int]) -> JSONValue {
        let sum = values.reduce(0, +)
        return sum % values.count == 0 ? .whole(sum / values.count) : .decimal(MoveMetrics.rounded(Double(sum) / Double(values.count)))
    }

    /// For each order, how often its first open commitment is among those that are discharged next.
    private func ordering() -> [(order: StructureTree.Order, score: Score)] {
        struct Item { let id: String, kind: String, opened: Int, kept: Int?, section: Int }
        let items = check.commitments.compactMap { commitment -> Item? in
            guard commitment.kind != "future_work", let opened = commitment.opened.position else { return nil }
            return Item(id: commitment.id, kind: commitment.kind, opened: opened, kept: commitment.dischargedBy.compactMap(\.position).min(), section: tree.section(opened))
        }
        var scores: [StructureTree.Order: Score] = [:]
        for t in 1...tree.total {
            let open = items.filter { $0.opened <= t && ($0.kept ?? .max) > t }
            guard let next = open.compactMap(\.kept).min() else { continue }
            let here = tree.section(t)
            for order in StructureTree.Order.allCases {
                func key(_ item: Item) -> [Int] { StructureTree.key(item.kind, opened: item.opened, depth: tree.sharedDepth(item.section, here), order) }
                let first = open.dropFirst().reduce(open[0]) { key($1).lexicographicallyPrecedes(key($0)) ? $1 : $0 }
                scores[order, default: Score()].evaluated += 1
                if first.kept == next { scores[order]?.hits += 1 }
            }
        }
        return StructureTree.Order.allCases.map { ($0, scores[$0] ?? Score()) }
    }

    // MARK: - What is printed

    private struct Figures {
        let sentence: Arcs, paragraph: Arcs
        let median: JSONValue, mean: JSONValue, max: Int
        let before: Int, after: Int, pending: Int, roots: Int
        let warnings: Int
    }

    private func figures() -> Figures {
        let lengths = frontiers
        return Figures(
            sentence: Arcs(check.sentenceArcs), paragraph: Arcs(check.paragraphArcs),
            median: Self.median(lengths), mean: Self.mean(lengths), max: lengths.last ?? 0,
            before: count { if case let .at(head) = $1 { head < $0 } else { false } }, after: count { if case let .at(head) = $1 { head > $0 } else { false } },
            pending: count { $1 == .pending }, roots: count { $1 == .root },
            warnings: check.problems(of: "S8").filter { $0.severity == .warning }.count)
    }

    func json() -> [String] {
        let f = figures()
        func arcs(_ a: Arcs) -> JSONValue { PythonFiles.object(["total": .whole(a.total), "crossing": .whole(a.crossing), "proportion": .decimal(a.proportion)]) }
        let value = PythonFiles.object([
            "propositions": .whole(tree.total), "paragraphs": .whole(check.paragraphs.count), "sections": .whole(check.plan.count),
            "arcs": PythonFiles.object(["sentence": arcs(f.sentence), "paragraph": arcs(f.paragraph)]),
            "frontier": PythonFiles.object(["median": f.median, "mean": f.mean, "max": .whole(f.max)]),
            "heads": PythonFiles.object(["before": .whole(f.before), "after": .whole(f.after), "pending": .whole(f.pending), "roots": .whole(f.roots)]),
            "relations": .object(relations.map { JSONMember(key: $0.name, value: .whole($0.count)) }),
            "also": .whole(also), "s8_warnings": .whole(f.warnings),
            "ordering": .object(ordering().map {
                JSONMember(key: $0.order.rawValue, value: PythonFiles.object(["evaluated": .whole($0.score.evaluated), "hits": .whole($0.score.hits)]))
            }),
        ])
        return StructureRun.json(.object((value.members ?? []) + (moves.map { [JSONMember(key: "moves", value: $0.json)] } ?? [])))
    }

    func text() -> [String] {
        let f = figures()
        func arcs(_ name: String, _ a: Arcs) -> String { "\(name) arcs: \(a.total), crossing \(a.crossing) (\(Self.percent(a.proportion, places: 1)))" }
        return [
            "propositions \(tree.total), paragraphs \(check.paragraphs.count), sections \(check.plan.count)",
            arcs("sentence", f.sentence), arcs("paragraph", f.paragraph),
            "right frontier (sentence part): median \(f.median.pythonText), mean \(f.mean.pythonText), max \(f.max)",
            "heads: before \(f.before), after \(f.after), pending \(f.pending), roots \(f.roots)",
            "relations: " + relations.map { "\($0.name) \($0.count)" }.joined(separator: ", ") + "; also \(also)",
            "S8 warnings: \(f.warnings)",
        ] + ordering().map { "ordering \($0.order.rawValue): \($0.score.hits)/\($0.score.evaluated) hits" } + (moves?.text ?? [])
    }

    static func percent(_ value: Double, places: Int) -> String { String(format: "%.\(places)f%%", value * 100) }
}

/// What the labels of the sentences and of the paragraphs say, for an article that has moves.
struct MoveReport {
    private typealias Counts = [(label: String, count: Int)]

    private struct Prediction {
        let evaluated: Int
        let given: Double?
        let without: Double?

        init(_ rows: [MoveMetrics.Row]) {
            evaluated = rows.count
            given = MoveMetrics.leavingOneGroupOut(rows)
            without = MoveMetrics.leavingOneGroupOut(rows.map { .init(group: $0.group, condition: "", target: $0.target) })
        }

        var json: JSONValue { PythonFiles.object(["evaluated": .whole(evaluated), "current_move": .decimal(given), "no_condition": .decimal(without)]) }
        var text: String {
            func percent(_ value: Double?) -> String { value.map { StructureMetrics.percent($0, places: 0) } ?? "n/a" }
            return "(n \(evaluated)): given the move \(percent(given)), no condition \(percent(without))"
        }
    }

    private let moves: Counts
    private let types: Counts
    private let share: Double
    private let typeShare: Double
    private let withClaimType: Double?
    private let withRelation: Double?
    private let nextRelation: Prediction
    private let nextMove: Prediction
    private let agreement: (moves: MoveMetrics.Agreement, types: MoveMetrics.Agreement)?

    /// Nil when no record has a move that is a text.
    init?(_ tree: StructureTree, _ inputs: StructureInputs, compare: String?) throws {
        let records = tree.check.records.map(\.data)
        let labelled = records.compactMap { record in record["move"]?.string.map { (record: record, move: $0) } }
        if labelled.isEmpty { return nil }
        let typed = tree.firsts.indices.compactMap { index in tree.entry(index)["type"]?.string.map { (id: tree.check.paragraphs[index].id, type: $0) } }
        (moves, types) = (Self.counts(labelled.map(\.move)), Self.counts(typed.map(\.type)))
        share = MoveMetrics.rounded(Double(labelled.count) / Double(records.count))
        typeShare = MoveMetrics.rounded(Double(typed.count) / Double(tree.firsts.count))
        let claims = tree.field("claim_type")
        withClaimType = MoveMetrics.cramersV(try labelled.compactMap { item in
            guard let id = item.record["prop_id"]?.string, let claim = claims[JSONKey(id)] else { return nil }
            guard let key = PythonKey(claim) else { throw StructureCheck.Failure(message: "the `claim_type` of \(id) is a list or an object") }
            return (PythonKey(item.move), key)
        })
        withRelation = MoveMetrics.cramersV(labelled.compactMap { item in item.record["relation"]?.string.map { (PythonKey(item.move), PythonKey($0)) } })
        (nextRelation, nextMove) = Self.predictions(tree)
        agreement = try compare.map { directory in
            let other = try Self.labels(inputs, directory)
            func both(_ own: [(id: String, label: String)], _ others: [PythonKey: String]) -> MoveMetrics.Agreement {
                MoveMetrics.agreement(own.compactMap { item in others[PythonKey(item.id)].map { (item.label, $0) } })
            }
            return (both(labelled.map { ($0.record["prop_id"]?.string ?? "", $0.move) }, other.moves), both(typed.map { ($0.id, $0.type) }, other.types))
        }
    }

    private static func counts(_ labels: [String]) -> Counts {
        Dictionary(grouping: labels) { JSONKey($0) }.values.map { ($0[0], $0.count) }.sorted { LinkCatalog.precedes($0.0, $1.0) }
    }

    /// For each sentence with a move, what comes next in its paragraph: the relation, and the move where the next one has it.
    private static func predictions(_ tree: StructureTree) -> (relation: Prediction, move: Prediction) {
        var relations: [MoveMetrics.Row] = [], moves: [MoveMetrics.Row] = []
        for paragraph in tree.firsts.indices {
            let positions = tree.positions(paragraph)
            for position in positions {
                guard let move = tree.record(position)["move"]?.string else { continue }
                let next = position + 1 < positions.upperBound ? tree.record(position + 1) : nil
                let relation = next.map { $0.has("head") ? $0["relation"]?.string ?? "ROOT" : "ROOT" } ?? "END"
                relations.append(.init(group: paragraph, condition: move, target: relation))
                if let target = next.map({ $0["move"]?.string }) ?? "END" { moves.append(.init(group: paragraph, condition: move, target: target)) }
            }
        }
        return (Prediction(relations), Prediction(moves))
    }

    /// The moves and the types of another labelling, by id. It is read and not judged.
    private static func labels(_ inputs: StructureInputs, _ directory: String) throws -> (moves: [PythonKey: String], types: [PythonKey: String]) {
        func named(_ name: String) -> (path: String, shown: String) { let path = StructureInputs.under(directory, name); return (path, path) }
        func labels(_ entries: [JSONValue], _ id: String, _ label: String) -> [PythonKey: String] {
            entries.reduce(into: [:]) { found, entry in
                if let text = entry[label]?.string, let key = PythonKey(entry[id] ?? .null) { found[key] = text }
            }
        }
        let records = try inputs.records(named("discourse.jsonl")).map(\.data)
        let paragraphs = try inputs.article(named("structure.json"))["paragraphs"] ?? .array([])
        guard let entries = paragraphs.array, entries.allSatisfy(\.isObject) else {
            throw StructureCheck.Failure(message: "structure.json: `paragraphs` is not a list of objects")
        }
        return (labels(records, "prop_id", "move"), labels(entries, "id", "type"))
    }

    // MARK: - What is printed

    var json: JSONValue {
        func counts(_ counts: Counts) -> JSONValue { .object(counts.map { JSONMember(key: $0.label, value: .whole($0.count)) }) }
        func agreed(_ a: MoveMetrics.Agreement) -> JSONValue { PythonFiles.object(["n": .whole(a.count), "raw": .decimal(a.raw), "kappa": .decimal(a.kappa)]) }
        let value = PythonFiles.object([
            "labelled_propositions": .whole(moves.reduce(0) { $0 + $1.count }), "proposition_share": .decimal(share),
            "labelled_paragraphs": .whole(types.reduce(0) { $0 + $1.count }), "paragraph_share": .decimal(typeShare),
            "counts": counts(moves), "type_counts": counts(types),
            "association": PythonFiles.object(["claim_type": .decimal(withClaimType), "relation": .decimal(withRelation)]),
            "next_relation": nextRelation.json, "next_move": nextMove.json,
        ])
        let compared = agreement.map { [JSONMember(key: "agreement", value: PythonFiles.object(["moves": agreed($0.moves), "types": agreed($0.types)]))] }
        return .object((value.members ?? []) + (compared ?? []))
    }

    var text: [String] {
        func list(_ counts: Counts) -> String { counts.map { "\($0.label) \($0.count)" }.joined(separator: ", ") }
        func line(_ name: String, _ a: MoveMetrics.Agreement) -> String {
            guard let raw = a.raw else { return "\(name): nothing labelled in both" }
            return "\(name): n \(a.count), raw agreement \(String(format: "%.2f", raw)), Cohen's kappa \(a.kappa.map { String(format: "%.2f", $0) } ?? "n/a")"
        }
        return [
            "moves labelled: \(moves.reduce(0) { $0 + $1.count }) propositions (\(StructureMetrics.percent(share, places: 1))), "
                + "\(types.reduce(0) { $0 + $1.count }) paragraphs (\(StructureMetrics.percent(typeShare, places: 1)))",
            "move counts: " + list(moves),
            "type counts: " + (types.isEmpty ? "none" : list(types)),
            "Cramér's V: move and claim_type \(JSONValue.decimal(withClaimType).pythonText), move and relation \(JSONValue.decimal(withRelation).pythonText)",
            "next relation, top-3 leaving one paragraph out " + nextRelation.text,
            "next move, top-3 leaving one paragraph out " + nextMove.text,
        ] + (agreement.map { [line("agreement on moves", $0.moves), line("agreement on types", $0.types)] } ?? [])
    }
}

extension JSONValue {
    /// A number with a decimal point, as `json.dumps` writes a float; null for nil.
    static func decimal(_ value: Double?) -> JSONValue { value.flatMap { try? JSONValue.parse("\($0)") } ?? .null }
}

struct StructureMetricsOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "metrics",
        abstract: "Report whether the dependency tree fits the article.",
        discussion: """
            Counts the arcs and those that cross, the length of the right frontier, the heads, the relations \
            and the warnings of S8, and how often each order of open commitments names the one that is \
            discharged next. When records have a move, it also counts the moves and the paragraph types, and \
            reports how they go with the claim types and the relations. No number changes the exit code.
            Exit codes: 0 the numbers are printed; 1 the sidecars fail S1, S2, S3 or the plan of S5 \
            (`propositions validate structure`); 2 an input is missing or invalid, or an argument is wrong.
            """)

    @OptionGroup var files: StructureFileOptions

    @Option(help: ArgumentHelp("The directory of another labelling (discourse.jsonl, structure.json): also report the agreement on moves and types.",
                               valueName: "directory"))
    var compareMoves: String?

    @Option(help: "What is printed: text or json.")
    var format = StructureFormat.text

    func result(workingDirectory: URL) -> CommandResult {
        StructureRun.result(unfit: 1) {
            let inputs = StructureInputs(workingDirectory)
            let metrics = try StructureMetrics(StructureTree(inputs, files), inputs, compare: compareMoves)
            return format == .json ? metrics.json() : metrics.text()
        }
    }
}
