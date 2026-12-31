import Foundation
import Testing
@testable import PropositionsKit

/// `propositions flow environments` (#189). Spec: openspec/specs/flow-environments/spec.md. Every flow
/// and manuscript here is invented.
struct FlowEnvironmentsTests {
    static let flow = [
        "# A ferry study: the flow",
        "# Section 1. Fares",
        "## K5 What a crossing costs",
        "> point: A crossing has a lowest fare.",
        "- K5.1 | definition | [definition def:fare: Fare] The \\emph{fare} is what one crossing costs.",
        "- K5.2 | claim | [lemma lem:fare: Lowest fare] A crossing costs",
        "  at least 3 euros.",
        "- K5.3 | support | [proof] By the list of prices.",
        "- K5.4 | claim | [lemma lem:day] A day costs at most 9 euros.",
        "- K5.5 | claim | [proposition: Winter] In winter one boat sails.",
        "- K5.6 | context | The prices are in Table~\\ref{tab:prices}.",
        "- K5.7 | context | [see the harbour record] It is public.",
    ]

    static let manuscript = [
        "\\documentclass{article}",
        "\\newtheorem{lem}{Lemma}",
        "\\newtheorem{definition}[lem]{Definition}",
        "\\begin{document}",
        "\\begin{definition}[Fare]\\label{def:fare}",
        "The \\emph{fare} is what one crossing costs.",
        "\\end{definition}",
        "\\begin{lem}[Lowest fare]",
        "\\label{lem:fare}",
        "A crossing costs at",
        "least 3 euros.",
        "\\end{lem}",
        "\\begin{proof}",
        "By the list of prices.",
        "\\end{proof}",
        "\\begin{lem}\\label{lem:day}",
        "A day costs at most 8 euros.",
        "\\end{lem}",
        "\\begin{table}",
        "\\caption{Prices}\\label{tab:prices}",
        "\\end{table}",
        "\\end{document}",
    ]

    static func run(_ files: [String: [String]], _ more: [String] = [], flow: [String] = flow) throws -> CommandResult {
        let box = try FlowBox()
        try box.lay(FlowCase.text(flow), version: 3)
        for (name, lines) in files { try box.write(FlowCase.text(lines), to: name) }
        let before = try box.snapshot()
        let result = box.run(["environments", ".", "--tex", "main.tex"] + more)
        #expect(try box.snapshot() == before, "the command changed a file")
        return result
    }

    /// A flow whose one idea holds the positions `contents`, K5.1 the first.
    static func holding(_ contents: [String]) -> [String] {
        Array(flow.prefix(4)) + contents.enumerated().map { "- K5.\($0.offset + 1) | claim | \($0.element)" }
    }

    static func document(_ body: [String], preamble: [String] = []) -> [String] {
        ["\\documentclass{article}"] + preamble + ["\\begin{document}"] + body + ["\\end{document}"]
    }

    // spec-example: flow-environments / a manuscript beside its flow
    @Test func `Every environment of the two sides stands in one line`() throws {
        #expect(try Self.run(["main.tex": Self.manuscript]) == CommandResult(stdout: [
            "same | definition def:fare | main.tex:5-7 | K5.1",
            "white space | lem (lemma) lem:fare | main.tex:8-12 | K5.2",
            "same | proof of lem:fare | main.tex:13-15 | K5.3",
            "differs | lem (lemma) lem:day | main.tex:16-18 | K5.4 | first difference: the manuscript has \"…sts at most 8 euros.\", the flow \"…sts at most 9 euros.\"",
            "only in the manuscript | table tab:prices | main.tex:19-21 | the flow names its label at K5.6",
            "only in the flow | proposition \"Winter\" | K5.5",
            "flow environments: version 3, 5 in the manuscript, 5 in the flow; 2 same, 1 but for white space, 1 differ(s), 1 only in the manuscript, 1 only in the flow",
        ], exitCode: 1))
    }

    @Test func `Environments that are the same are no problem`() throws {
        let result = try Self.run(["main.tex": Self.document(["\\begin{lemma}\\label{lem:a}", "One.", "", "Two.", "\\end{lemma}"])],
                                  flow: Self.holding(["[lemma lem:a] One.\n\n  Two."]))
        #expect(result.exitCode == 0)
        #expect(result.stdout.first == "same | lemma lem:a | main.tex:3-7 | K5.1")
    }

    // spec-example: flow-environments / the content of a position and the environment it holds
    @Test(arguments: [
        ("[lemma lem:a: Fares] One.", "lemma", "lem:a", "Fares", nil),
        ("[lemma lem:a] One.", "lemma", "lem:a", nil, nil),
        ("[lemma: Fares] One.", "lemma", nil, "Fares", nil),
        ("[lemma] One.", "lemma", nil, nil, nil),
        ("[lemma lem:a: Fares on $[0,1]$] One.", "lemma", "lem:a", "Fares on $[0,1]$", nil),
        ("[proof of lem:a] One.", "proof", nil, nil, "lem:a"),
        ("[proof: Proof of Lemma~\\ref{lem:a}] One.", "proof", nil, "Proof of Lemma~\\ref{lem:a}", "lem:a"),
        ("[lemma: Fares] \\begin{lemma}[Fares]\\label{lem:a}\n  One.\n\\end{lemma}", "lemma", "lem:a", "Fares", nil),
    ] as [(String, String, String?, String?, String?)])
    func `The bracket at the start of a position names its environment`(content: String, kind: String, label: String?, name: String?, proves: String?) throws {
        let item = try #require(FlowEnvironments.item(position: "K1.1", content: content, declared: [:]))
        #expect(item.kind == kind)
        #expect(item.label == label)
        #expect(item.name == name)
        #expect(item.proves == proves)
        #expect(item.body == "One.")
    }

    @Test(arguments: ["[see the record] It is public.", "A lemma [lemma lem:a] stands there.", "[lemma lem:a", "The lemma."])
    func `Any other content holds no environment`(content: String) {
        #expect(FlowEnvironments.item(position: "K1.1", content: content, declared: [:]) == nil)
    }

    // spec-example: flow-environments / what the command takes for an environment of the manuscript
    @Test func `An environment is found by its declaration or by a common name`() throws {
        let text = Self.document([
            "\\begin{law}[Tides] A. \\end{law}",                         // declared
            "\\begin{assumption}\\label{as:b} B. \\end{assumption}",     // a common name, not declared
            "\\begin{restatable}[Again]{thm}{again}\\label{thm:c} C. \\end{restatable}",
            "\\begin{figure*}\\begin{center} D. \\label{fig:d} \\end{center}\\end{figure*}",
            "\\begin{equation}\\label{eq:e} E \\end{equation}",          // no environment of this kind
            "% \\begin{lemma} F. \\end{lemma}",
            "\\iffalse",
            "\\begin{lemma} G. \\end{lemma}",
            "\\fi",
            "\\begin{lemma} H. \\begin{equation}\\label{eq:h} h \\end{equation} \\end{lemma}",
            "\\begin{verbatim}",
            "\\begin{lemma} I. \\end{lemma}",
            "\\end{verbatim}",
        ], preamble: ["\\declaretheorem[style=plain, name=Theorem]{thm}", "\\newtheorem*{law}{Law of the Sea}",
                      "\\newenvironment{own}{\\begin{lemma}}{\\end{lemma}}"])
        let result = try Self.run(["main.tex": text], flow: Self.holding(["Nothing."]))
        #expect(result.stdout.dropLast().map { String($0.split(separator: " | ")[1]) } == [
            "law (law of the sea) \"Tides\"", "assumption as:b", "thm (theorem) thm:c", "figure fig:d", "lemma",
        ])
    }

    // spec-example: flow-environments / pairs without a common label
    @Test func `What has no label is paired by its statement, its title or its body`() throws {
        let text = Self.document([
            "\\begin{lemma}\\label{lem:a} A. \\end{lemma}",
            "\\begin{lemma}\\label{lem:b} B. \\end{lemma}",
            "\\begin{proof}[Proof of Lemma~\\ref{lem:a}] First. \\end{proof}",
            "\\begin{proof} Second. \\end{proof}",
            "\\begin{remark}[Tides] Old. \\end{remark}",
            "\\begin{remark} Equal. \\end{remark}",
            "\\begin{remark} Unlike. \\end{remark}",
        ])
        let result = try Self.run(["main.tex": text], flow: Self.holding([
            "[lemma lem:a] A.", "[proof] First, changed.", "[lemma lem:b] B.", "[remark] Equal.", "[remark: Tides] New.",
            "[remark] Another.", "[proof of lem:b] Second.",
        ]))
        #expect(result.stdout.dropLast().map { $0.split(separator: " | ").enumerated().filter { $0.offset != 1 && $0.offset < 4 }.map { String($0.element) } } == [
            ["same", "main.tex:3-3", "K5.1"], ["same", "main.tex:4-4", "K5.3"], ["differs", "main.tex:5-5", "K5.2"],
            // An unnamed proof is of the statement before it, which is lem:b.
            ["same", "main.tex:6-6", "K5.7"], ["differs", "main.tex:7-7", "K5.5"], ["same", "main.tex:8-8", "K5.4"],
            ["only in the manuscript", "main.tex:9-9"], ["only in the flow", "K5.6"],
        ])
    }

    @Test func `Two labels are two environments even with one title`() throws {
        let result = try Self.run(["main.tex": Self.document(["\\begin{lemma}[Tides]\\label{lem:a} A. \\end{lemma}"])],
                                  flow: Self.holding(["[lemma lem:b: Tides] A."]))
        #expect(result.stdout.map { String($0.prefix { $0 != "|" }) } == ["only in the manuscript ", "only in the flow ", result.stdout[2]])
    }

    // spec-example: flow-environments / a macro that is defined in another way than before
    @Test func `An environment that uses a changed macro is listed although its body is the same`() throws {
        let body = ["\\begin{lemma}\\label{lem:a} It costs \\fare. \\end{lemma}", "\\begin{lemma}\\label{lem:b} It costs \\day. \\end{lemma}"]
        let now = Self.document(body, preamble: ["\\newcommand{\\euro}{EUR}", "\\newcommand{\\fare}{4 \\euro}", "\\newcommand{\\day}{one day}"])
        let old = Self.document(body, preamble: ["\\newcommand{\\euro}{E}", "\\newcommand{\\fare}{4 \\euro}", "\\newcommand{\\day}{one  day}"])
        let result = try Self.run(["main.tex": now, "old.tex": old], ["--before", "old.tex"],
                                  flow: Self.holding(["[lemma lem:a] It costs \\fare.", "[lemma lem:b] It costs \\day."]))
        #expect(result == CommandResult(stdout: [
            "same | lemma lem:a | main.tex:6-6 | K5.1",
            "same | lemma lem:b | main.tex:7-7 | K5.2",
            "macro | lemma lem:a | main.tex:6-6 | uses \\fare, whose definition is another than in the earlier manuscript",
            "flow environments: version 3, 2 in the manuscript, 2 in the flow; 2 same, 0 but for white space, 0 differ(s), 0 only in the manuscript, 0 only in the flow, 1 with a changed macro",
        ], exitCode: 1))
    }

    @Test func `Files are read in reading order and what is not read is said`() throws {
        let result = try Self.run([
            "main.tex": Self.document(["\\begin{lemma} A. \\end{lemma}", "\\input{two}", "\\begin{lemma} C. \\end{lemma}", "\\input{none}", "\\begin{lemma}"]),
            "two.tex": ["\\begin{lemma} B. \\end{lemma}"],
        ], flow: Self.holding(["[lemma] A.", "[lemma] B.", "[lemma] C."]))
        #expect(result.stdout == [
            "same | lemma | main.tex:3-3 | K5.1", "same | lemma | two.tex:1-1 | K5.2", "same | lemma | main.tex:5-5 | K5.3",
            "not read | main.tex:6 | \\input{none} names a file that this command does not read",
            "not read | main.tex:7 | lemma begins here and has no end in its file",
            "flow environments: version 3, 3 in the manuscript, 3 in the flow; 3 same, 0 but for white space, 0 differ(s), 0 only in the manuscript, 0 only in the flow, 2 place(s) not read",
        ])
        #expect(result.exitCode == 1)
    }

    @Test func `Neither side holds an environment`() throws {
        let result = try Self.run(["main.tex": Self.document(["Text."])], flow: Self.holding(["Text."]))
        #expect(result == CommandResult(stdout: ["flow environments: version 3, neither the manuscript nor the flow holds an environment"], exitCode: 0))
    }

    @Test(arguments: [
        (["--tex", "paper.md"], "paper.md is not a LaTeX file"), (["--tex", "none.tex"], "none.tex not found, or not a UTF-8 file"),
        (["--tex", "main.tex", "--before", ""], "the --before argument is empty"),
    ])
    func `Wrong arguments are refused`(arguments: [String], message: String) throws {
        let box = try FlowBox()
        try box.lay(FlowCase.text(Self.flow), version: 3)
        try box.write(FlowCase.text(Self.manuscript), to: "main.tex")
        #expect(box.run(["environments", "."] + arguments) == CommandResult(stderr: ["flow environments: \(message)"], exitCode: 2))
    }

    @Test(arguments: [("see tab:a.", true), ("\\ref{tab:a}", true), ("tab:a: the prices", true), ("tab:a-2", false), ("mytab:a", false), ("tab:a.b", false)])
    func `A label is named only as a whole`(text: String, isNamed: Bool) {
        #expect(FlowEnvironments.names("tab:a", in: text) == isNamed)
    }
}
