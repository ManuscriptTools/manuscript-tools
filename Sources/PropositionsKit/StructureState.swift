import ArgumentParser
import Foundation

/// What an article owes its reader at a position: the port of `structure-state.py` (issue 328).
struct StructureState {
    struct Commitment {
        let id: String
        let kind: String
        let openedAt: Int
        let openedBy: String
        let paragraph: String
        let section: String
    }

    let tree: StructureTree
    /// The position, itself included.
    let t: Int
    let order: StructureTree.Order

    private var check: StructureCheck { tree.check }
    private var paragraph: Int { tree.paragraph(t) }
    private var section: Int { tree.section(t) }

    /// `at` is the id of a proposition that is not retired, or `end`.
    init(_ tree: StructureTree, at: String, order: StructureTree.Order) throws {
        guard let t = at == "end" ? tree.total : tree.check.ledger.positions[JSONKey(at)] else {
            throw StructureCheck.Failure(message: "--at \(at) is not a non-retired ledger proposition")
        }
        (self.tree, self.t, self.order) = (tree, t, order)
    }

    private var relation: String? { tree.check.heads[t] == .root ? "root" : tree.record(t)["relation"]?.string }

    /// The root of the paragraph, nil when it comes after `t` or is not written yet.
    private var root: Int? { tree.root(paragraph).flatMap { $0 <= t ? $0 : nil } }

    private var pending: [Int] {
        (1...t).filter { check.heads[$0] == .pending || (tree.head($0) ?? 0) > t }
    }

    /// The commitments opened up to `t`: those not discharged by then, in order, and the future work.
    private func commitments() -> (open: [Commitment], future: [Commitment]) {
        var open: [(item: Commitment, key: [Int])] = [], future: [Commitment] = []
        for commitment in check.commitments {
            guard let position = commitment.opened.position, position <= t else { continue }
            let home = tree.section(position)
            let item = Commitment(id: commitment.id, kind: commitment.kind, openedAt: position, openedBy: tree.id(position),
                                  paragraph: check.paragraphs[tree.paragraph(position)].id, section: check.plan[home].id)
            if item.kind == "future_work" {
                future.append(item)
            } else if !commitment.dischargedBy.contains(where: { ($0.position ?? .max) <= t }) {
                open.append((item, StructureTree.key(item.kind, opened: position, depth: tree.sharedDepth(home, section), order)))
            }
        }
        // Both were met in the order of the records, so that two with one key keep the order in which they were opened.
        let sorted = open.enumerated().sorted { ($0.element.key + [$0.offset]).lexicographicallyPrecedes($1.element.key + [$1.offset]) }
        return (sorted.map(\.element.item), future)
    }

    private var thesisSeen: Bool {
        (check.structure["thesis"]?.array ?? []).contains { entry in
            entry.string.flatMap { check.ledger.positions[JSONKey($0)] }.map { $0 <= t } ?? false
        }
    }

    private var entryOfSection: JSONValue { check.structure["sections"]?.array?[check.plan[section].entry] ?? .null }

    // MARK: - What is printed

    func json() -> [String] {
        func opened(_ item: Commitment) -> [JSONMember] {
            [JSONMember(key: "opened_at", value: .whole(item.openedAt)), JSONMember(key: "opened_by", value: .string(item.openedBy))]
        }
        func id(_ item: Commitment) -> JSONMember { JSONMember(key: "id", value: .string(item.id)) }
        let (open, future) = commitments()
        let sentences: [JSONValue] = tree.frontier(t).map { PythonFiles.object(["level": .string("sentence"), "position": .whole($0), "id": .string(tree.id($0))]) }
        let paragraphs: [JSONValue] = tree.paragraphFrontier(paragraph).map { PythonFiles.object(["level": .string("paragraph"), "id": .string(check.paragraphs[$0].id)]) }
        let sections: [JSONValue] = tree.ancestors(section).map { PythonFiles.object(["level": .string("section"), "id": .string(check.plan[$0].id)]) }
        func place(_ position: Int) -> JSONValue { PythonFiles.object(["position": .whole(position), "prop_id": .string(tree.id(position))]) }
        return StructureRun.json(PythonFiles.object([
            "position": .whole(t), "total": .whole(tree.total), "prop_id": .string(tree.id(t)), "relation": .text(relation),
            "section": PythonFiles.object(["id": .string(check.plan[section].id), "heading": entryOfSection["heading"] ?? .null, "role": .string(check.plan[section].role)]),
            "paragraph": PythonFiles.object(["id": .string(check.paragraphs[paragraph].id), "root": root.map(place) ?? .null]),
            "frontier": .array(sentences + paragraphs + sections),
            "pending": .array(pending.map(place)),
            "open_commitments": .array(open.map { item in
                .object([id(item), JSONMember(key: "kind", value: .string(item.kind))] + opened(item) + [
                    JSONMember(key: "since", value: .whole(t - item.openedAt)),
                    JSONMember(key: "scope", value: PythonFiles.object(["paragraph": .string(item.paragraph), "section": .string(item.section)])),
                ])
            }),
            "future_work": .array(future.map { .object([id($0)] + opened($0)) }),
            "thesis_seen": .bool(thesisSeen), "order": .string(order.rawValue), "warnings": .array([]),
        ]))
    }

    func text() -> [String] {
        let (open, future) = commitments()
        let sentences = tree.frontier(t).map { "#\($0)" }
        let upper = tree.paragraphFrontier(paragraph).map { check.paragraphs[$0].id } + tree.ancestors(section).map { check.plan[$0].id }
        var out = [
            "position: \(t)/\(tree.total)  #\(t) \(tree.id(t))",
            "section: \(check.plan[section].id) \"\(entryOfSection["heading"]?.string ?? "")\" (\(check.plan[section].role))",
            "paragraph: \(check.paragraphs[paragraph].id) (\(root.map { "root #\($0)" } ?? "root not written yet"))",
            "relation: \(relation ?? "None")",
            "right frontier: \(sentences.joined(separator: " > ")) | \(upper.joined(separator: " > "))",
        ]
        if !pending.isEmpty {
            out.append("pending (the next proposition is usually their head): " + pending.map { "#\($0)" }.joined(separator: ", "))
        }
        out.append(open.isEmpty ? "open commitments: none" : "open commitments (\(order.rawValue) order):")
        for (index, item) in open.enumerated() {
            out.append("  \(index + 1). \(item.id)  \(item.kind)  opened at #\(item.openedAt) (\(t - item.openedAt) since)  scope \(item.section)/\(item.paragraph)")
        }
        if !future.isEmpty {
            out.append("future work (not kept in this article):")
            out += future.map { "  - \($0.id)  opened at #\($0.openedAt)" }
        }
        return out + ["thesis: \(thesisSeen ? "stated" : "not yet stated")"]
    }
}

struct StructureStateOptions: ResultCommand {
    static let configuration = CommandConfiguration(
        commandName: "state",
        abstract: "Report what the article owes the reader at a position.",
        discussion: """
            Prints the place of the position in its section and paragraph, the right frontier, the heads that \
            are still pending, the commitments that were opened and not yet discharged, the future work, and \
            whether the thesis has been stated. The sidecars are read as a draft: a head may be pending.
            Exit codes: 0 the state is printed; 1 the sidecars fail S1, S2, S3 or the plan of S5 \
            (`propositions validate structure`); 2 an input is missing or invalid, --at names no proposition \
            that is not retired, or an argument is wrong.
            """)

    @OptionGroup var files: StructureFileOptions

    @Option(help: "The id of a proposition, or end.")
    var at: String

    @Option(help: "How open commitments are ordered: kind, or scope, which puts those of the innermost shared section first within a kind.")
    var order = StructureTree.Order.scope

    @Option(help: "What is printed: text or json.")
    var format = StructureFormat.text

    func result(workingDirectory: URL) -> CommandResult {
        StructureRun.result(unfit: 1) {
            let state = try StructureState(StructureTree(StructureInputs(workingDirectory), files), at: at, order: order)
            return format == .json ? state.json() : state.text()
        }
    }
}
