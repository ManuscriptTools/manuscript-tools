import Foundation
import Testing
@testable import PropositionsKit

/// The outcomes of a whole article from reports that the real commands write (issue 71).
@Suite struct ObligationEndToEndTests {
    private typealias Case = ObligationCase

    @Test func `One entry of each outcome, from reports of the real commands`() throws {
        var article = Case()
        try article.readEverything()
        article.rows[4]["cites"] = [Case.id(2), Case.id(4), "nothing"]  // and so the readings of 5 are of an earlier version
        let run = try article.write().check(), found = try run.outcomes()
        #expect(found.of("truth.numbers-match-artifact", 1) == "not_applicable")
        #expect(found.of("truth.numbers-match-artifact", 4) == "passed")
        #expect(found.of("index.cites-resolve", 5) == "failed" && found.why("index.cites-resolve", 5) == "cites undefined nothing")
        #expect(found.of("index.cites-resolve", 1) == "not_applicable" && found.of("index.cites-resolve", 4) == "passed")
        #expect(found.of("support.cites-imply", 4) == "passed" && found.of("support.cites-imply", 5) == "unverified")
        #expect(found.why("support.cites-imply", 5) == "no proofread record that counts supports proofread:L4; no cross_model record that counts supports proofread:L4")
        // A reading of docs/READINGS.md: 5 was compared as it was before, and so 2 and 4 were compared with an earlier version of it.
        #expect((1...5).map { found.of("consistency.no-contradiction", $0) } == ["passed", "unverified", "passed", "unverified", "unverified"])
        #expect(found.why("consistency.no-contradiction", 4)
            == "no proofread record that counts supports proofread:contradiction; no cross_model record that counts supports proofread:contradiction")
        #expect(found.of("index.profile-fits-manuscript", 4) == "not_applicable" && found.of("index.data-claims-carry-data-class", 4) == "passed")
        #expect(found.of("truth.references-exist") == "passed" && found.of("truth.cited-work-agrees", 4) == "passed")
        #expect(found.exitCode == 1 && found.json["sound"] == .bool(false) && found.json["preconditions_hold"] == .bool(false))

        let text = run.command()
        #expect(text.exitCode == 1 && text.stderr.isEmpty && text.stdout.last == "the article is not sound")
        #expect(text.stdout.contains("FAILED index.cites-resolve (ledger:R2): Every id in the proposition's cites names a proposition in the ledger."))
        #expect(text.stdout.contains("    \(Case.id(5)): cites undefined nothing"))
        #expect(text.stdout.contains("Obligations: not to be trusted while a precondition is failed or unverified"))
    }

    /// With the readings, the records of cite-check and one judgement.
    // spectra-scenario: article-obligations / An article is sound
    @Test func `An article in order is sound, and one entry without a check keeps it from being so`() throws {
        var article = Case()
        try article.readEverything()
        let run = try article.write().check(), found = try run.outcomes()
        #expect(found.count("failed") == 0, "\(run.command().stdout.joined(separator: "\n"))")
        let sound = run.command()
        #expect(sound.exitCode == 0 && sound.stdout.last == "the article is sound", "\(sound)")
        #expect(sound.stdout.count == 4, "\(sound.stdout)")

        let shipped = try String(contentsOfFile: Case.table, encoding: .utf8)
        try run.write("table.yaml", shipped.replacingOccurrences(of: "check: works:found", with: "check: gap\n    owner: 7"))
        let waiting = run.command(table: "table.yaml")
        #expect(waiting.exitCode == 1 && waiting.stdout.last == "the article is not sound", "\(waiting)")
        #expect(waiting.stdout.contains("    article: no check yet (#7)"), "\(waiting)")
    }

    /// The plugin cite-check is another one: without it nothing else stops.
    // spec-example: article-obligations / an article whose citations were not checked
    // spectra-scenario: article-obligations / The citations were not checked against the works
    @Test func `Without the records of cite-check four entries are unverified and no other`() throws {
        var article = Case()
        article.works = nil
        // One proposition whose support lies outside the paper, so that each of the four has something to ask.
        article.rows[4]["evidence_class"] = "external"
        try article.readEverything()
        let run = try article.write().check(), found = try run.outcomes()
        #expect(found.count("failed") == 0 && found.entries("unverified") == ["truth.references-exist", "truth.external-support-found", "truth.cited-work-agrees", "truth.citations-outside-agree"],
                "\(run.command().stdout.joined(separator: "\n"))")
        #expect(found.of("truth.external-support-found", 4) == "not_applicable" && found.of("truth.external-support-found", 5) == "unverified")
    }

    /// The warning is judged by the author as every other one, or taken away by naming the work.
    // spec-example: cited-works / the author judges that the support needs no citation
    @Test func `A proposition with support outside the paper and without a citation waits for the author`() throws {
        let entry = "truth.external-support-found", message = "its support lies outside the paper, and it cites no work"
        var article = Case()
        article.rows[4]["evidence_class"] = "external"
        let open = try article.write().check(["works"]).outcomes()
        #expect(open.of(entry, 5) == "unverified" && open.of(entry, 4) == "not_applicable")
        article.records = [Case.record("human", "supported", on: 5, judges: ("works:named", message), inputs: try article.inputs(5))]
        let judged = try article.write().check(["records", "works"]).outcomes()
        #expect(judged.of(entry, 5) == "passed", "\(judged.why(entry, 5))")
    }

    /// A record judges the finding with its message, and no other: not one whose key begins with the same 80 characters,
    /// and not one on another number of entries, even when the record names the files as they are now.
    @Test func `A judgement of one warning settles no warning that reads much the same`() throws {
        let entry = "truth.references-exist", long = String(repeating: "k", count: 85)
        func found(_ refs: String, _ cited: [String], judged: [String]) throws -> (outcome: String?, why: String, messages: [String]) {
            var article = Case()
            article.files["manuscript/refs.bib"]! += refs
            article.tex = article.tex.replacing("\n\\bibliography", with: cited.map { "\nIt was seen before \\cite{\($0)}.\n" }.joined() + "\n\\bibliography")
            let inputs = try article.inputs(5, files: ["../main.tex": "manuscript", "../refs.bib": "artifact"])
            article.records = judged.map { Case.record("human", "supported", on: 5, judges: ("works:found", $0), inputs: inputs) }
            let run = try article.write().check(["records", "works"]), outcomes = try run.outcomes()
            return (outcomes.of(entry), outcomes.why(entry), try run.report("works").rules.first { $0.id == "works:found" }!.findings.map(\.message))
        }
        let keys = ["A", "B"].map { long + $0 }, missing = try found("", keys, judged: [])
        #expect(missing.outcome == "unverified" && missing.messages == keys.map { "\($0) has no entry in the bibliography" })
        let one = try found("", keys, judged: [missing.messages[0]])
        #expect(one.outcome == "unverified" && one.why.contains(keys[1]) && !one.why.contains(keys[0]), "\(one)")
        let both = try found("", keys, judged: missing.messages)
        #expect(both.outcome == "passed", "\(both)")

        let open = "@misc{open, title = {Open}\n", single = try found(open, [], judged: [])
        #expect(single.outcome == "unverified" && single.messages.count == 1)
        #expect(try found(open, [], judged: single.messages).outcome == "passed")
        let more = try found(open + open, [], judged: single.messages)
        #expect(more.outcome == "unverified" && more.messages != single.messages, "\(more)")
        #expect(try found(open + open, [], judged: more.messages).outcome == "passed")
        #expect(try found(open + open + open, [], judged: more.messages).outcome == "unverified")
    }

    // spec-example: article-obligations / a citation that the work does not support
    @Test func `A citation that the work does not support fails its proposition`() throws {
        var article = Case()
        article.works![1]["verdict"] = "not supported"
        article.works![1]["reason"] = "the work finds no change"
        article.works![1]["decision"] = ["words": "keep it", "on": "2026-12-30"]
        let found = try article.write().check(["works"]).outcomes()
        #expect(found.of("truth.cited-work-agrees", 4) == "failed" && found.of("truth.cited-work-agrees", 5) == "passed" && found.of("truth.references-exist") == "passed")
        #expect(found.why("truth.cited-work-agrees", 4).contains("not supported: the citation of smith for \"practice lowers the threshold\": \"the work finds no change\"; the author decided on 2026-12-30: \"keep it\""))
        #expect(found.of("truth.citations-outside-agree") == "passed")
    }

    // spec-example: article-obligations / a citation outside the ledger
    @Test func `A citation outside the ledger that the work does not support fails the article`() throws {
        var article = Case()
        article.works![1]["verdict"] = "not supported"
        article.works![1]["reason"] = "the work finds no change"
        // The proposition that held it is retired, and the text stayed.
        article.rows[3]["retired"] = ["since": "2026-12-30", "mechanism": "removed", "match": "exact", "reason": "cut"] as [String: Any]
        let found = try article.write().check(["works"]).outcomes()
        #expect(found.of("truth.citations-outside-agree") == "failed", "\(found.why("truth.citations-outside-agree"))")
    }

    /// The two readings of a contradiction, from the records alone, and then one side of it corrected.
    @Test func `A contradiction fails both sides until one is corrected and read again`() throws {
        let entry = "consistency.no-contradiction"
        var article = Case()
        try article.readEverything()
        // The first reader finds that 4 and 5 conflict; the second does not.
        for (index, record) in article.records.enumerated() where record["covers"] as? [String] == ["proofread:contradiction"] && record["method"] as? String == "proofread" {
            let n = [Case.id(4): 5, Case.id(5): 4][record["prop_id"] as! String]
            if let n { article.records[index]["status"] = "refuted"; article.records[index]["concerns"] = [Case.id(n)]
                article.records[index]["inputs"] = try article.inputs(9 - n, compared: [n], files: ["../main.tex": "manuscript"]) }
        }
        let found = try article.write().check(["records"]).outcomes()
        #expect((1...5).map { found.of(entry, $0) } == ["passed", "passed", "passed", "failed", "failed"])
        #expect(found.why(entry, 4).hasPrefix("the proofread reading of proofread:contradiction is refuted: records line "))
        #expect(found.of("truth.not-refuted", 4) == "failed", "a verdict against a proposition counts there too")

        // 5 is corrected: no verdict on it, on 4 or on 2 is about the present version.
        article.rows[4]["asserts"] = ["Practice may lower the threshold."]
        let corrected = try article.write().check(["records"]).outcomes()
        #expect((1...5).map { corrected.of(entry, $0) } == ["passed", "unverified", "passed", "unverified", "unverified"])
        #expect(corrected.of("truth.not-refuted", 4) == "unverified", "the verdict against it is of an earlier version, and nothing replaced it")
        for n in [2, 4, 5] { article.records += try article.reading("proofread:contradiction", on: n) }
        let again = try article.write().check(["records"]).outcomes()
        #expect((1...5).allSatisfy { again.of(entry, $0) == "passed" }, "\(again.why(entry, 4))")
        #expect(again.of("truth.not-refuted", 4) == "passed")
    }

    // spec-example: obligation-readings / a contradiction that was corrected
    /// The correction takes the other side out of the group, so the new reading has no place for it.
    @Test func `A corrected contradiction is answered by the record that names the earlier one`() throws {
        let entry = "consistency.no-contradiction", check = "proofread:contradiction", main = ["../main.tex": "manuscript"]
        var article = Case()
        var old = Case.record("proofread", "refuted", on: 4, model: "one", covers: [check], inputs: try article.inputs(4, compared: [5], files: main))
        old["concerns"] = [Case.id(5)]
        article.rows[4]["cites"] = [Case.id(2)]
        for isNamed in [false, true] {
            article.records = [old]
            for (method, model) in [("proofread", "one"), ("cross_model", "two")] {
                var record = Case.record(method, "supported", on: 4, model: model, covers: [check], inputs: try article.inputs(4, compared: [3], files: main), date: "2026-12-21")
                record["concerns"] = [Case.id(3)]
                if isNamed, method == "proofread" { record["supersedes"] = [CanonicalJSON.digest(try JSONValue.parse(Case.json(old)))] }
                article.records.append(record)
            }
            let found = try article.write().check(["records"]).outcomes()
            #expect(found.of(entry, 4) == (isNamed ? "passed" : "unverified") && found.of("truth.not-refuted", 4) == (isNamed ? "passed" : "unverified"), "\(found.why(entry, 4))")
        }
    }

    /// A report is of the bytes it judged.
    @Test func `A file changed after the runs takes the reports on it away`() throws {
        var article = Case()
        try article.readEverything()
        let run = try article.write().check()
        #expect(try run.outcomes().of("index.text-in-manuscript", 1) == "passed")
        try run.write("manuscript/main.tex", article.tex.replacingOccurrences(of: "Does practice", with: "% a remark\nDoes practice"))
        let found = try run.outcomes()
        for name in ["ledger", "coverage", "order", "cites", "placeholders", "symbols", "citations", "code"] {
            #expect(found.uncounted(name) == "manuscript/main.tex has changed since", "\(name)")
        }
        #expect(found.of("index.text-in-manuscript", 1) == "unverified" && found.of("completeness.no-placeholder") == "unverified")
        #expect(found.why("completeness.no-placeholder") == "no report of `propositions placeholders` counts: r/placeholders.json: manuscript/main.tex has changed since")
        // These read the ledger and its sidecars alone.
        #expect(found.uncounted("structure") == nil && found.of("index.paragraph-is-a-tree", 1) == "passed")
        // The records name the propositions and not the file; the judgement names the file.
        #expect(found.of("index.asserts-faithful", 1) == "passed")
        #expect(run.command().stdout.contains("NOT COUNTED r/order.json (ledger-order): manuscript/main.tex has changed since"))

        // Run again, the checks count again; the judgement was made on the file as it was.
        run.check(["records", "coverage"], changed: ["coverage": ["validate", "coverage", "--tex", "manuscript/main.tex", "--lines", "3-18", "--jsonl", ObligationRun.ledger]])
        let again = try run.outcomes()
        #expect(again.of("index.extraction-covers-text") == "unverified" && again.states("index.extraction-covers-text") == ["not_judged"])
    }

    @Test func `A file changed back gives the reports back`() throws {
        let article = Case(), run = try article.write().check(["placeholders"])
        try run.write("manuscript/main.tex", "other")
        #expect(try run.outcomes().of("completeness.no-placeholder") == "unverified")
        try run.write("manuscript/main.tex", article.tex)
        #expect(try run.outcomes().of("completeness.no-placeholder") == "passed")
    }

    @Test func `Without reports and records nothing passes, and nothing is failed`() throws {
        let run = try Case().write(), found = try run.outcomes()
        #expect(found.count("passed") == 0 && found.count("failed") == 0 && found.count("unverified") > 0 && found.exitCode == 1)
        #expect(found.why("index.id-is-uuid", 1) == "no report of `propositions validate ledger` was given")
    }

    @Test func `What cannot be computed exits with 2`() throws {
        let run = try Case().write().check(["placement"])
        try run.write("bad.json", "{\"report\": 1}")
        try run.write("bad.yaml", "groups: []\n")
        for (arguments, words) in [
            (["--jsonl", "none.jsonl"], "cannot read the ledger none.jsonl"),
            (["--tex", "none.tex"], "cannot read the main file none.tex"),
            (["--records", "none.jsonl"], "cannot read the records none.jsonl"),
            (["--report", "none.json"], "cannot read the report none.json"),
            (["--report", "bad.json"], "bad.json cannot be used as a report: it is no report, version 1, of `propositions`"),
            (["--report", "manuscript/main.tex"], "manuscript/main.tex cannot be used as a report: it is not a JSON object"),
            (["--table", "bad.yaml"], "bad.yaml: the keys are not exactly groups, entries and unconstrained"),
            (["--table", "none.yaml"], "cannot read the table none.yaml"),
        ] {
            let result = run.command(arguments)
            #expect(result == CommandResult(stderr: ["error: \(words)"], exitCode: 2), "\(arguments): \(result)")
        }
        #expect(run.cli(["obligations"]).exitCode == 2)
    }

    /// The command writes nothing.
    @Test func `Every file stays as it is`() throws {
        let run = try Case().write().check()
        func all() throws -> [String: Data] {
            let names = try FileManager.default.subpathsOfDirectory(atPath: run.box.root.path)
            return Dictionary(uniqueKeysWithValues: names.compactMap { name in (try? Data(contentsOf: run.box.root.appendingPathComponent(name))).map { (name, $0) } })
        }
        let before = try all()
        _ = run.command()
        #expect(try all() == before)
    }

    /// The runs that `docs/OBLIGATIONS.md` lists, as they stand there.
    @Test func `The commands of the document give every report that is needed`() throws {
        let document = try String(contentsOf: repositoryRoot.appendingPathComponent("plugins/propositions/docs/OBLIGATIONS.md"), encoding: .utf8)
        let section = try #require(document.components(separatedBy: "### The runs that are needed\n").dropFirst().first)
        let block = try #require(section.components(separatedBy: "```bash\n").dropFirst().first?.components(separatedBy: "```").first)
        var article = Case()
        try article.readEverything()
        let run = try article.write(), plugin = repositoryRoot.appendingPathComponent("plugins/propositions").path
        var commands = block.replacingOccurrences(of: "\\\n", with: " ").components(separatedBy: "\n").filter { $0.hasPrefix("propositions ") }
        let reports = commands.compactMap { $0.components(separatedBy: " --report $R/").dropFirst().first }.filter { $0 != "*.json" }
        #expect(reports.count == ObligationRun.commands.count && commands.count == reports.count + 1)
        commands = commands.map { line in
            [("\"$PLUGIN", plugin), ("yaml\"", "yaml"), ("$R/*.json", reports.map { "r/" + $0 }.joined(separator: " ")), ("$R", "r"), ("$D", Case.directory),
             ("$T", "manuscript/main.tex"), ("<first>-<last>", "3-17")].reduce(line) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        }
        var last: CommandResult?
        for command in commands { last = run.cli(command.split(separator: " ").dropFirst().map(String.init)) }
        let result = try #require(last)
        #expect(result.exitCode == 0 && result.stderr.isEmpty && !result.stdout.contains { $0.hasPrefix("NOT COUNTED") || $0.hasPrefix("FAILED") || $0.hasPrefix("UNVERIFIED") }, "\(result)")
    }
}
