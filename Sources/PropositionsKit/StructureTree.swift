import ArgumentParser
import Foundation

/// An article whose sidecars passed the checks that the commands on its tree depend on: the port of
/// `load_checked` of `structure-state.py` and of `_lib/structure_tree.py` (issue 328).
struct StructureTree {
    /// The sidecars fail a check that the answer depends on.
    struct Unfit: Error { let message: String }

    let check: StructureCheck
    /// The first positions of the paragraphs and of the sections.
    let firsts: [Int]
    let sectionFirsts: [Int]

    /// Judges the sidecars as a draft, without the vocabulary, and stops when the tree cannot be relied on.
    init(_ inputs: StructureInputs, _ files: StructureFileOptions) throws {
        try self.init(inputs, jsonl: files.jsonl, structure: files.structure, discourse: files.discourse)
    }

    init(_ inputs: StructureInputs, jsonl: String, structure: String? = nil, discourse: String? = nil) throws {
        let (ledger, records, article) = try inputs.article(jsonl: jsonl, structure: structure, discourse: discourse)
        let check = try StructureCheck(ledger: ledger, records: records, structure: article, partial: true, vocabulary: nil)
        var failing = ["S1", "S2", "S3"].filter { check.status(of: $0) == "FAIL" }
        if check.problems(of: "S5").contains(where: { $0.severity == .error && !$0.leavesPlanUsable }) { failing.append("S5") }
        guard failing.isEmpty else {
            let count = failing.reduce(0) { $0 + check.problems(of: $1).filter { $0.severity == .error }.count }
            throw Unfit(message: "the sidecars fail \(failing.joined(separator: ", ")) (\(count) error(s)); run `propositions validate structure` and fix them first")
        }
        // Past S1 every live row has a record, in order, unless two rows have one id.
        guard records.count == ledger.live.count else {
            throw StructureCheck.Failure(message: "\(PythonText.path(jsonl)): two propositions that are not retired have one id")
        }
        self.check = check
        firsts = check.paragraphs.map(\.first)
        sectionFirsts = check.plan.map(\.first)
    }

    var total: Int { check.ledger.live.count }

    /// The id and the record of the proposition at a position.
    func id(_ position: Int) -> String { check.ledger.live[position - 1].name }
    func record(_ position: Int) -> JSONValue { check.records[position - 1].data }

    func paragraph(_ position: Int) -> Int { StructureCheck.unit(firsts, position) }
    func section(_ position: Int) -> Int { StructureCheck.unit(sectionFirsts, position) }

    /// The positions of a paragraph.
    func positions(_ paragraph: Int) -> Range<Int> {
        firsts[paragraph]..<(paragraph + 1 < firsts.count ? firsts[paragraph + 1] : total + 1)
    }

    /// The position of a head; nil for a root and for a head that is still pending.
    func head(_ position: Int) -> Int? { if case let .at(head)? = check.heads[position] { head } else { nil } }

    /// The root of a paragraph, nil when a draft does not have it yet.
    func root(_ paragraph: Int) -> Int? { positions(paragraph).first { check.heads[$0] == .root } }

    /// The relation by which a proposition hangs, as the link catalog names it.
    func relation(_ position: Int) -> String {
        switch check.heads[position] {
        case nil, .root?: "ROOT"
        case .pending?: "pending"
        case .at?: record(position)["relation"]?.string ?? ""
        }
    }

    /// The entry of a paragraph in `structure.json`.
    func entry(_ paragraph: Int) -> JSONValue { check.structure["paragraphs"]?.array?[paragraph] ?? .null }

    /// Whether a record has a `move` or a paragraph a `type`, whatever they hold.
    var isLabelled: Bool { check.records.contains { $0.data.has("move") } || firsts.indices.contains { entry($0).has("type") } }

    /// A field of the propositions by id. Of two rows with one id, the later one that has the field counts.
    func field(_ name: String) -> [JSONKey: JSONValue] {
        var values: [JSONKey: JSONValue] = [:]
        for row in check.ledger.rows { if let id = row.id.string, let value = row.value[name] { values[JSONKey(id)] = value } }
        return values
    }

    // MARK: - The right frontier

    /// `t`, and then each node that the walk from `t` along the heads meets and that is not after `t`; the root
    /// at the end when it has appeared.
    private static func frontier(_ t: Int, root: Int?, head: (Int) -> Int?) -> [Int] {
        var nodes: [Int] = [], seen: Set<Int> = [], current: Int? = t
        while let here = current, seen.insert(here).inserted {
            if here <= t { nodes.append(here) }
            current = head(here)
        }
        if let root, root <= t, !nodes.contains(root) { nodes.append(root) }
        return nodes
    }

    func frontier(_ position: Int) -> [Int] {
        Self.frontier(position, root: root(paragraph(position)), head: head)
    }

    func paragraphFrontier(_ paragraph: Int) -> [Int] {
        let all = check.paragraphs
        return Self.frontier(paragraph, root: all.firstIndex { $0.section == all[paragraph].section && $0.head == nil }) { all[$0].head }
    }

    /// A section, its parent, and so on up to a section of the top level.
    func ancestors(_ section: Int) -> [Int] {
        Array(sequence(first: section) { check.parents[$0] })
    }

    /// The depth of the deepest section that holds both, 1 for one of the top level; 0 when none does.
    func sharedDepth(_ a: Int, _ b: Int) -> Int {
        let above = Set(ancestors(a))
        return ancestors(b).first(where: above.contains).map { ancestors($0).count } ?? 0
    }

    // MARK: - The order of open commitments

    enum Order: String, ExpressibleByArgument, CaseIterable { case kind, scope }

    private static let urgency = ["announcement", "hypothesis", "plan", "question", "aim", "setup"]

    /// What an open commitment is ordered by: its kind; with `scope`, the depth it shares with the position; and
    /// the place where it was opened.
    static func key(_ kind: String, opened: Int, depth: Int, _ order: Order) -> [Int] {
        [urgency.firstIndex(of: kind) ?? urgency.count, order == .scope ? -depth : 0, opened]
    }
}

/// The options that name the ledger and its sidecars.
struct StructureFileOptions: ParsableArguments {
    @Option(help: "The ledger (main.jsonl).")
    var jsonl: String

    @Option(help: "The structure file (default: structure.json beside the ledger).")
    var structure: String?

    @Option(help: "The discourse file (default: discourse.jsonl beside the ledger).")
    var discourse: String?
}

enum StructureFormat: String, ExpressibleByArgument, CaseIterable { case text, json }

/// Runs a command on the tree: what it prints, or the error and its exit code.
enum StructureRun {
    static func result(unfit: Int32, _ work: () throws -> [String]) -> CommandResult {
        do {
            return CommandResult(stdout: try work(), exitCode: 0)
        } catch let stop as StructureTree.Unfit {
            return CommandResult(stderr: ["error: \(stop.message)"], exitCode: unfit)
        } catch {
            return CommandResult(stderr: ["error: \(StructureInputs.message(error))"], exitCode: 2)
        }
    }

    /// `json.dumps(value, ensure_ascii=False, indent=1)`.
    static func json(_ value: JSONValue) -> [String] { PythonFiles.dumps(value.asPythonWrites, indent: 1) }
}

extension JSONValue {
    static func text(_ value: String?) -> JSONValue { value.map(JSONValue.string) ?? .null }
    static func whole(_ value: Int?) -> JSONValue { value.map(PythonFiles.number) ?? .null }

    /// The value with each number as Python writes it once it has read it: `1.10` is `1.1`.
    var asPythonWrites: JSONValue {
        switch self {
        case let .number(number):
            .number(JSONNumber(negative: number.negative, integer: Substring(number.digits), fraction: "", exponent: number.exponent,
                               literal: PythonText.jsonScalar(self)))
        case let .array(items): .array(items.map(\.asPythonWrites))
        case let .object(members): .object(members.map { JSONMember(key: $0.key, value: $0.value.asPythonWrites) })
        default: self
        }
    }
}
