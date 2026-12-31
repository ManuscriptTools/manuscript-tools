import Foundation
import Testing
@testable import PropositionsKit

/// `propositions records verdicts` (issue 301): the verdicts of Lean, a certificate, a CAS, another model
/// or a reviewer as verification records.
struct VerdictRecordsTests {
    typealias Case = VerificationCase

    static func verdict(_ status: String = "supported", on id: String = Case.a, _ more: String = #""evidence_ref": "proofs/A.lean:A.main""#) -> String {
        #"{"prop_id": "\#(id)", "status": "\#(status)"\#(more.isEmpty ? "" : ", " + more)}"#
    }

    func box(_ verdicts: [String], records: [String] = [], files: [String: String] = [:]) throws -> Case {
        try Case(records: records, files: ["v.jsonl": verdicts.map { $0 + "\n" }.joined()].merging(files) { $1 })
    }

    func convert(_ box: Case, _ method: String = "lean", _ more: [String] = []) -> CommandResult {
        PropositionsCLI.run(["records", "verdicts", "--verdicts", "v.jsonl", "--ledger", "paper/ledger/main.jsonl", "--method", method]
            + (more.contains("--checked-at") ? [] : ["--checked-at", "2026-10-01"]) + more, workingDirectory: box.box.root)
    }

    /// Appends what was printed to the sidecar, as a user does.
    func append(_ result: CommandResult, to box: Case) throws {
        let path = box.box.root.appendingPathComponent("paper/ledger/verification.jsonl")
        try (try String(contentsOf: path, encoding: .utf8) + result.stdout.map { $0 + "\n" }.joined()).write(to: path, atomically: true, encoding: .utf8)
    }

    func inputs(_ line: String) throws -> [String] {
        try JSONValue.parse(line)["inputs"]?.array?.map { "\($0["kind"]!.string!) \($0["ref"]!.string!)" } ?? []
    }

    static let ledgerNote = "⚠ nothing shows that paper/ledger/main.jsonl is the ledger whose statements were checked; the digests are those of the ledger as it is now"

    // spec-example: verification-records / the records of a run of Lean
    @Test func `A run of Lean becomes records that the validator takes`() throws {
        let box = try box([Self.verdict(), "", Self.verdict("partial", on: Case.b, #""evidence_ref": "proofs/B.lean:B.weak", "notes": "assumes n > 0", "evidence_snapshot": "axioms: propext""#),
                           Self.verdict("not_attempted", on: Case.c, #""notes": "a remark on notation""#)], files: ["proofs/A.lean": "x"])
        let result = convert(box, "lean", ["--tool", "lean", "--tool-version", "4.23.0", "--checker", "che", "--input", "artifact=proofs/A.lean"])
        #expect(result.exitCode == 0)
        #expect(result.stderr == [Self.ledgerNote, "⚠ nothing shows that these files are as they were read; the digests are those of the files as they are now: artifact ../../proofs/A.lean"])
        let records = try result.stdout.map(JSONValue.parse)
        #expect(records.map { $0.members!.map(\.key) } == [
            ["prop_id", "method", "status", "checked_at", "evidence_ref", "tool", "checker", "inputs"],
            ["prop_id", "method", "status", "checked_at", "evidence_ref", "evidence_snapshot", "tool", "checker", "notes", "inputs"],
            ["prop_id", "method", "status", "checked_at", "tool", "checker", "notes"]])
        #expect(records[0]["tool"]?["version"]?.string == "4.23.0")
        // Lean checks a statement: the propositions it cites are not among the inputs.
        #expect(try inputs(result.stdout[0]) == ["proposition \(Case.a)", "artifact ../../proofs/A.lean"])
        try append(result, to: box)
        #expect(box.findings("V1", "V2", "V3", "V4", "V5", "V6", "stale", "not-refuted") == ["[not-refuted] \(Case.b): lean=partial; against it: L2"])
        // The record goes out of date with the proposition.
        let changed = Case.ledger.map { $0.replacingOccurrences(of: "First claim", with: "Another claim") }.joined(separator: "\n")
        try changed.write(to: box.box.root.appendingPathComponent("paper/ledger/main.jsonl"), atomically: true, encoding: .utf8)
        #expect(box.findings("stale") == ["[stale] L1: proposition '\(Case.a)' has changed since it was read"])
        // With the ledger that was checked the record is about that one.
        try Case.ledger.joined(separator: "\n").write(to: box.box.root.appendingPathComponent("old.jsonl"), atomically: true, encoding: .utf8)
        try "".write(to: box.box.root.appendingPathComponent("paper/ledger/verification.jsonl"), atomically: true, encoding: .utf8)
        let old = convert(box, "lean", ["--read-ledger", "old.jsonl"])
        let then = try JSONValue.parse(try #require(old.stdout.first))["inputs"]?.array?[0]["sha256"]?.string
        #expect(old.stderr == ["⚠ v.jsonl L1: proposition '\(Case.a)' has changed since it was read"] && then == records[0]["inputs"]?.array?[0]["sha256"]?.string)
    }

    // spec-example: verification-records / the records of another model
    @Test func `Another model is named, and what it was given is recorded`() throws {
        let first = Case.record("proofread", "supported", ref: "w:L1", with: #""reader": {"model": "m1"}, "covers": ["proofread:L1"], "# + (try Case.reads()))
        let box = try box([Self.verdict("supported", on: Case.a, #""evidence_ref": "replies/a.md", "inputs": ["artifact=replies/a.md"]"#)], records: [first], files: ["replies/a.md": "yes"])
        #expect(convert(box, "cross_model") == CommandResult(stderr: ["✗ cross_model needs --model: without it nothing shows that another model read"], exitCode: 2))
        let result = convert(box, "cross_model", ["--model", "m2", "--run", "r1", "--read-at", "2026-09-30", "--covers", "proofread:L1"])
        let record = try JSONValue.parse(try #require(result.stdout.first))
        #expect(record["reader"]?["model"]?.string == "m2" && record["reader"]?["run"]?.string == "r1" && record["read_at"]?.string == "2026-09-30")
        #expect(record["covers"]?.array?.compactMap(\.string) == ["proofread:L1"] && !record.has("tool"))
        #expect(try inputs(result.stdout[0]) == ["proposition \(Case.a)", "cited_proposition \(Case.b)", "artifact ../../replies/a.md"])
        #expect(!result.stderr.contains { $0.contains("second reading") })
        let same = convert(box, "cross_model", ["--model", "m1", "--covers", "proofread:L1"])
        #expect(same.exitCode == 0 && same.stderr.first == "⚠ v.jsonl L1: names the model of the proofread record on line 1, 'm1': this is no second reading")
    }

    // spec-example: verification-records / an earlier verdict that is against the proposition
    @Test func `An earlier verdict against the proposition is named, and replaced only when the verdict says so`() throws {
        let plain = Case.record("lean", "refuted"), digest = try Case.digest(plain)
        let naming = "to replace it, give the verdict \"supersedes\": [\"\(digest)\"]"
        var box = try self.box([Self.verdict()], records: [plain])
        let result = convert(box)
        #expect(result.exitCode == 0 && result.stderr == ["⚠ v.jsonl L1: the refuted of 2026-09-25 on line 1 of the records still stands beside this supported; \(naming)", Self.ledgerNote])
        #expect(!(try JSONValue.parse(result.stdout[0])).has("supersedes"))
        try append(result, to: box)
        #expect(box.findings("not-refuted").first?.contains("lean=refuted") == true)

        box = try self.box([Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "supersedes": ["\#(digest)"]"#)], records: [plain])
        let replacing = convert(box)
        #expect(replacing.stderr == [Self.ledgerNote])
        try append(replacing, to: box)
        #expect(box.findings("V1", "not-refuted") == [])

        // Of an earlier version, with something that the new check did not read.
        let zeros = String(repeating: "0", count: 64)
        func earlier(_ inputs: String) -> String { Case.record("lean", "partial", with: #""inputs": [\#(inputs)]"#) }
        let own = #"{"kind": "proposition", "ref": "\#(Case.a)", "sha256": "\#(zeros)"}"#
        #expect(convert(try self.box([Self.verdict()], records: [earlier(own)])).stderr == [Self.ledgerNote])
        let wider = convert(try self.box([Self.verdict()], records: [earlier(own + #", {"kind": "artifact", "ref": "m.rds", "sha256": "\#(zeros)"}"#)])).stderr
        #expect(wider.first?.contains("the partial of 2026-09-25 on line 1 of the records is about an earlier version, and nothing shows that what was found wrong was checked again; to replace it") == true)
        // One that covers more cannot be replaced, and a verdict that is refuted again needs no word.
        let broad = Case.record("cross_model", "partial", with: #""reader": {"model": "m3"}, "covers": ["proofread:L1", "proofread:L2"]"#)
        #expect(convert(try self.box([Self.verdict()], records: [broad]), "cross_model", ["--model", "m2", "--covers", "proofread:L1"]).stderr.first?
            .hasSuffix("still stands beside this supported; it covers a check that this one does not, so this one cannot replace it") == true)
        #expect(convert(try self.box([Self.verdict("refuted")], records: [plain])).stderr == [Self.ledgerNote])
        // An out-of-date one that covers more is not settled either, and neither is one when the new record is out of date itself.
        let old = Case.record("cross_model", "refuted", with: #""reader": {"model": "m3"}, "covers": ["proofread:L1", "proofread:L2"], "inputs": [\#(own)]"#)
        #expect(convert(try self.box([Self.verdict()], records: [old]), "cross_model", ["--model", "m2", "--covers", "proofread:L1"]).stderr.first?
            .hasSuffix("checked again; it covers a check that this one does not, so this one cannot replace it") == true)
        let before = Case.ledger.map { $0.replacingOccurrences(of: "First claim", with: "An older claim") }.joined(separator: "\n")
        let late = convert(try self.box([Self.verdict()], records: [earlier(own)], files: ["old.jsonl": before]), "lean", ["--read-ledger", "old.jsonl"]).stderr
        #expect(late.count == 2 && late[0].contains("is about an earlier version") && late[1] == "⚠ v.jsonl L1: proposition '\(Case.a)' has changed since it was read")
        // Of the records of the earlier format only the latest counts, so one before it does not stand.
        let later = Case.record("lean", "supported", on: Case.a, "2026-09-28", ref: "q")
        #expect(convert(try self.box([Self.verdict()], records: [plain, later])).stderr == [Self.ledgerNote])
        #expect(convert(try self.box([Self.verdict()], records: [later, Case.record("lean", "partial", on: Case.a, "2026-09-28")])).stderr.count == 2)
        // Of another method, or on another proposition.
        #expect(convert(try self.box([Self.verdict()], records: [Case.record("cas", "refuted"), Case.record("lean", "refuted", on: Case.b)])).stderr == [Self.ledgerNote])
    }

    // spec-example: verification-records / what is printed can be appended
    @Test func `What is printed is one line for each record, and what cannot be appended is said`() throws {
        // JSON allows these three characters in a string; Python ends a line at them.
        for character in ["\\u2028", "\\u2029", "\\u0085"] {
            let box = try box([Self.verdict("supported", on: Case.a, #""evidence_ref": "a\#(character)b", "notes": "a\#(character)b""#), Self.verdict(on: Case.b)])
            let result = convert(box, "lean", ["--checker", "x\u{2028}y"])
            #expect(result.exitCode == 0 && result.stdout.count == 2 && result.stderr == [Self.ledgerNote])
            try append(result, to: box)
            #expect(box.validate().exitCode == 0 && box.findings("V1") == [])
        }
        let box = try box([Self.verdict()], records: [Case.record("cas")]), sidecar = box.box.root.appendingPathComponent("paper/ledger/verification.jsonl")
        try Case.record("cas").write(to: sidecar, atomically: true, encoding: .utf8)
        #expect(convert(box).stderr == ["⚠ the last line of the records there are has no line end: add one before you append", Self.ledgerNote])
        #expect(convert(box, "lean", ["--input", "sidecar=paper/ledger/verification.jsonl"])
            == CommandResult(stderr: ["✗ paper/ledger/verification.jsonl is the file of the records: it changes when this record is appended"], exitCode: 2))
        try FileManager.default.removeItem(at: sidecar)
        #expect(convert(box).stderr == [Self.ledgerNote])
        try FileManager.default.createSymbolicLink(at: sidecar, withDestinationURL: box.box.root.appendingPathComponent("nowhere"))
        #expect(convert(box).exitCode == 2 && convert(box).stderr.first?.hasPrefix("✗ cannot read ") == true)
        // An id on two lines of the ledger names no proposition for certain.
        let twice = try Case(records: [], ledger: Case.ledger + [Case.ledger[0]], files: ["v.jsonl": Self.verdict() + "\n"])
        #expect(convert(twice).stderr.first == "✗ v.jsonl L1: prop_id '\(Case.a)' is the id of 2 lines of the ledger")
        let other = try Case(records: [], ledger: Case.ledger + [Case.ledger[0]], files: ["v.jsonl": Self.verdict("supported", on: Case.b, #""evidence_ref": "p", "concerns": ["\#(Case.a)"]"#) + "\n"])
        #expect(convert(other).stderr.first == "✗ v.jsonl L1: '\(Case.a)' is the id of 2 lines of the ledger that was checked")
        let earlier = try self.box([Self.verdict()], files: ["old.jsonl": (Case.ledger + [Case.ledger[0]]).joined(separator: "\n")])
        #expect(convert(earlier, "lean", ["--read-ledger", "old.jsonl"]).stderr.first == "✗ v.jsonl L1: '\(Case.a)' is the id of 2 lines of the ledger that was checked")
        // A reading that is no walk of the derivation was not given the cited propositions.
        let reading = convert(try self.box([Self.verdict()]), "cross_model", ["--model", "m2", "--covers", "proofread:interpretation"])
        #expect(try inputs(try #require(reading.stdout.first)) == ["proposition \(Case.a)"])
    }

    // spec-example: verification-records / verdicts that cannot be used
    @Test func `One verdict that cannot be used stops the run`() throws {
        let good = Self.verdict(on: Case.b), zeros = String(repeating: "0", count: 64)
        let cases: [(String, String)] = [
            (Self.verdict(on: String(Case.a.prefix(8))), "prop_id '\(Case.a.prefix(8))' is not the full id of a proposition of the ledger"),
            (Self.verdict(on: Case.b), "a second verdict on the proposition of line 1; one run gives one, which is partial or refuted when its parts came out differently"),
            (Self.verdict("proved"), "status 'proved' not in supported/refuted/partial/unresolved/not_attempted"),
            (Self.verdict("supported", on: Case.a, ""), "status supported needs an evidence_ref"),
            (Self.verdict("unresolved", on: Case.a, #""evidence_ref": " ""#), "evidence_ref is not a string with text"),
            (Self.verdict("not_attempted", on: Case.a, ""), "not_attempted needs notes that say why the proposition was left out"),
            (Self.verdict("not_attempted", on: Case.a, #""notes": "later", "inputs": ["artifact=v.jsonl"]"#), "not_attempted has inputs: nothing was checked"),
            (Self.verdict("partial"), "partial needs notes that say what is missing"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "text": "First claim""#), "has the key 'text', which is not one of prop_id, status, evidence_ref, evidence_snapshot, notes, inputs, supersedes, concerns"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "status": "refuted""#), "has a key twice"),
            (#"{"prop_id": 7, "status": "supported"}"#, "needs a prop_id and a status that are strings"),
            ("[1]", "is not a JSON object"),
            ("{", "is not a JSON object"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "inputs": "m""#), "inputs is not a list of <kind>=<path>"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "inputs": ["tex=paper/main.tex"]"#), "inputs: 'tex=paper/main.tex' is not <kind>=<path> with a kind of manuscript/artifact/sidecar"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "supersedes": ["\#(zeros)"]"#), "supersedes names \(zeros), which is the digest of no record in this file"),
            (Self.verdict("supported", on: Case.a, #""evidence_ref": "p", "concerns": ["none"]"#), "concerns names 'none', which is not in the ledger that was checked"),
        ]
        for (line, why) in cases {
            let result = convert(try box([good, line]))
            #expect(result == CommandResult(stderr: ["✗ v.jsonl L2: \(why)", "✗ no records written"], exitCode: 1), "\(line): \(result)")
        }
        #expect(convert(try box([""])).stderr == ["✗ v.jsonl holds no verdict", "✗ no records written"])
        // Every line that cannot be used is named.
        #expect(convert(try box([Self.verdict("proved"), "["])).stderr.count == 3)
    }

    // spec-example: verification-records / options of the verdicts that are refused
    @Test func `An option that cannot be used stops the run`() throws {
        let box = try box([Self.verdict()])
        let cases: [(String, [String], String)] = [
            ("proofread", [], "the records of proofread come from its checklist: propositions records proofread"),
            ("Lean", [], "--method 'Lean' not in lean/exact_certificate/cas/cross_model/human and not an `x-` custom value"),
            ("lean", ["--checked-at", "2026-13-01"], "--checked-at '2026-13-01' is not a YYYY-MM-DD date"),
            ("lean", ["--read-at", "2026-10-02"], "--read-at 2026-10-02 is after the day of the check, 2026-10-01"),
            ("lean", ["--tool-version", "4"], "--tool-version needs --tool"),
            ("lean", ["--run", "r"], "--run needs --model"),
            ("lean", ["--covers", "proofread:L1"], "--covers is for cross_model: lean does no reading of the proofread walk"),
            ("cross_model", ["--model", "m", "--covers", "foo"], "--covers: 'foo' is not a check id such as 'proofread:L1'"),
            ("cross_model", ["--model", "m", "--covers", "proofread:L1", "--covers", "proofread:L1"], "--covers must be a list of check ids, at least one and each once"),
            ("human", [], "human needs --checker, the reviewer"),
            ("human", ["--checker", " "], "--checker is empty"),
            ("lean", ["--input", "x"], "--input 'x' is not <kind>=<path> with a kind of manuscript/artifact/sidecar"),
            ("lean", ["--input", "artifact=none"], "cannot read the artifact \(box.box.root.path)/none"),
            ("lean", ["--records", "none.jsonl"], "cannot read none.jsonl"),
            ("lean", ["--read-ledger", "none.jsonl"], "cannot read none.jsonl"),
        ]
        for (method, more, why) in cases {
            #expect(convert(box, method, more) == CommandResult(stderr: ["✗ \(why)"], exitCode: 2), "\(method) \(more)")
        }
        #expect(convert(box, "x-simulation").exitCode == 0 && convert(box, "human", ["--checker", "Reviewer 2"]).exitCode == 0)
    }
}
