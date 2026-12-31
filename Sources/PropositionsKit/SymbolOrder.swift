import ArgumentParser
import Foundation

/// `propositions symbol-order`: every symbol a proposition uses is introduced by that proposition or by an
/// earlier one (issue 55, specification `symbol-order`, rule 5 of docs/SCHEMA.md). The rule is the ledger's
/// word for word: an entry of `mathematical_objects` is compared as it is written, and one that an earlier
/// proposition lists is introduced by that use. So each symbol is reported once, at its first use.
///
/// Whether the first use says enough to introduce the symbol is for the author to judge: a warning is no error.
enum SymbolOrder {
    struct Report {
        var warnings: [String] = []
        var unchecked: [String] = []
        var checked = 0
        var rule = CheckReport.Rule("order:symbols", unit: .proposition)

        var lines: [String] {
            warnings + unchecked + ["symbol-order: \(warnings.count) warning(s); \(checked) proposition(s) checked, \(unchecked.count) not checked"]
        }
    }

    /// The entries of a list of strings: none when the key is not there, nil when it holds anything else.
    private static func strings(_ value: JSONValue?) -> [String]? {
        guard let value else { return [] }
        guard let items = value.array else { return nil }
        let texts = items.compactMap(\.nonEmptyString)
        return texts.count == items.count ? texts : nil
    }

    /// The names of the environments of mathematics, or how they begin.
    private static let environments = OutlineLength.mathEnvironments.union(["xalignat", "xxalignat", "dmath", "dgroup", "darray", "IEEEeqnarray", "empheq"])

    /// Whether the text holds mathematics as LaTeX writes it, so that a proposition that lists no objects may
    /// use some all the same.
    static func holdsMathematics(_ text: String) -> Bool {
        let source = text.replacingOccurrences(of: "\\$", with: "")
        return ["$", "\\(", "\\[", "\\ensuremath"].contains(where: source.contains) || environments.contains { source.contains("\\begin{\($0)") }
    }

    static func check(propositions: [SectionPlacement.Proposition], abstract: Set<JSONKey>) -> Report {
        var report = Report()
        let units = CheckReport.names(of: propositions.map { ($0.line, $0.id, $0.retiredIsWellFormed) })
        // Where each symbol is introduced first by an `introduces`, to say so when that is too late.
        var home: [JSONKey: SectionPlacement.Proposition] = [:]
        for proposition in propositions where proposition.isLive && !abstract.contains(JSONKey(proposition.id)) {
            for symbol in strings(proposition.value["introduces"]) ?? [] where home[JSONKey(symbol)] == nil { home[JSONKey(symbol)] = proposition }
        }
        var known: Set<JSONKey> = []
        for (proposition, unit) in zip(propositions, units) {
            func skip(_ reason: String, said: Bool = true) {
                report.rule.skipped.append(.init(unit, reason))
                if said { report.unchecked.append("NOT CHECKED order:symbols: \(proposition.name): \(reason)") }
            }
            guard proposition.isLive else {
                skip(proposition.retiredIsWellFormed ? "it is retired" : "its retired block is not well formed", said: !proposition.retiredIsWellFormed)
                continue
            }
            // It says again what the article says, before the article has introduced anything (issue 235).
            guard !abstract.contains(JSONKey(proposition.id)) else { report.rule.nothingToCompare.append(unit); continue }
            let listed = strings(proposition.value["mathematical_objects"]), introduced = strings(proposition.value["introduces"])
            // Of two lists the one that can be read introduces its symbols all the same.
            defer { known.formUnion(((listed ?? []) + (introduced ?? [])).map { JSONKey($0) }) }
            guard let uses = listed, let introduces = introduced else {
                skip("its mathematical_objects or introduces is not a list of names")
                continue
            }
            let own = Set(introduces.map { JSONKey($0) })
            guard !uses.isEmpty else {
                if !proposition.value.has("mathematical_objects"), holdsMathematics(proposition.value["text"]?.string ?? "") {
                    skip("its text holds mathematics and it has no mathematical_objects")
                } else {
                    report.rule.nothingToCompare.append(unit)
                }
                continue
            }
            report.checked += 1
            report.rule.examined.append(unit)
            var said: Set<JSONKey> = []
            for symbol in uses where !own.contains(JSONKey(symbol)) && !known.contains(JSONKey(symbol)) && said.insert(JSONKey(symbol)).inserted {
                let shown = CiteOrder.visible(symbol)
                let (line, message) = home[JSONKey(symbol)].map { later in
                    ("uses \(shown), which \(later.name) introduces later", "it uses \(symbol), which \(later.id) introduces later")
                } ?? ("is the first to use \(shown), and no proposition introduces it", "it is the first to use \(symbol), and no proposition introduces it")
                report.warnings.append("WARN order:symbols: \(proposition.name) \(line)")
                report.rule.findings.append(.init(unit, "warning", message))
            }
        }
        return report
    }

    static func run(jsonl: String, structure: String?, report path: String?, workingDirectory: URL) -> CommandResult {
        let files = FilesRead()
        func resolve(_ path: String) -> URL { path.hasPrefix("/") ? URL(fileURLWithPath: path) : workingDirectory.appendingPathComponent(path) }
        func stop(_ message: String) -> CommandResult {
            let result = CommandResult(stderr: ["error: \(message)"], exitCode: 2)
            return result.reporting(.stopped("symbol-order", rules: [("order:symbols", .proposition)], reason: result.reason),
                                    to: path, workingDirectory: workingDirectory, inputs: files.asked)
        }
        let ledger = resolve(jsonl), beside = ledger.deletingLastPathComponent().appendingPathComponent("structure.json")
        let sections = structure.map(resolve) ?? beside
        guard let text = files.text(ledger) else { return stop("cannot read the ledger \(CiteOrder.visible(jsonl))") }
        do {
            let propositions = try SectionPlacement.propositions(ledger: text)
            // Without the abstract a symbol that only the abstract uses would count as introduced: a file that is
            // there and cannot be used stops the run. A link to nothing is there.
            var abstract: Set<String>?, info = stat()
            if structure != nil || lstat(sections.path, &info) == 0 {
                guard let list = files.text(sections) else { return stop("cannot read the structure file \(CiteOrder.visible(structure ?? "structure.json"))") }
                abstract = try SectionPlacement.abstract(structure: list, ledger: text)
            }
            var report = check(propositions: propositions, abstract: Set((abstract ?? []).map { JSONKey($0) }))
            if abstract == nil { report.rule.scope.append("the abstract is not known: there is no structure file, so what it uses counts as introduced") }
            let named = [(jsonl, ledger), (structure ?? FilesRead.beside(jsonl, "structure.json"), sections)]
            return CommandResult(stdout: report.lines, exitCode: report.unchecked.isEmpty ? 0 : 1)
                .reporting(CheckReport(command: "symbol-order", inputs: files.inputs(named.filter { files.asked.contains($0.1) }), rules: [report.rule]),
                           to: path, workingDirectory: workingDirectory, inputs: files.asked)
        } catch {
            return stop((error as? SectionPlacement.Failure)?.message ?? "\(error)")
        }
    }
}

struct SymbolOrderOptions: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "symbol-order",
        abstract: "Warn about every symbol that is used before a proposition introduces it.",
        discussion: """
            A symbol is an entry of a proposition's mathematical_objects, compared as it is written. It is \
            introduced when the proposition itself lists it under introduces, or when an earlier one lists it \
            under introduces or mathematical_objects. So each symbol is reported once, at its first use, with the \
            later proposition that introduces it when there is one. The order is that of the ledger's lines; \
            ledger-order says whether it is the reading order. A proposition that is retired is left out, and so \
            is one of the abstract, the section that the structure file gives that role: what it uses introduces \
            nothing. Without that file the abstract is judged like any other section. A proposition whose text holds mathematics and that has no mathematical_objects is not \
            checked.
            Warnings do not fail the command: the author judges whether the sentence says what the symbol is.
            Exit codes: 0 every proposition was read, with or without warnings; 1 one was not checked; 2 the ledger \
            or a structure file that is there cannot be read or used, or an argument is wrong.
            """)

    @Option(help: "The ledger.")
    var jsonl = CiteOrderRun.defaultLedger

    @Option(help: "The structure file, for the abstract (default: structure.json in the ledger's directory).")
    var structure: String?

    @OptionGroup var report: ReportFileOption
}
