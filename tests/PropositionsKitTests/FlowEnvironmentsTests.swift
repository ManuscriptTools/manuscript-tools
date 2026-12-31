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
            "other brackets, not compared | K5.7 [see …]",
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
        #expect(result.stdout.dropLast().allSatisfy { $0.hasPrefix("only in the manuscript | ") })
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
        #expect(result.stdout.dropLast() == ["only in the manuscript | lemma lem:a | main.tex:3-3", "only in the flow | lemma lem:b | K5.1"])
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
            "main.tex": Self.document(["\\begin{lemma} A. \\end{lemma}", "\\input{two}", "\\begin{lemma} C. \\end{lemma}", "\\import{./}{none}", "\\begin{lemma}"]),
            "two.tex": ["\\begin{lemma} B. \\end{lemma}"],
        ], flow: Self.holding(["[lemma] A.", "[lemma] B.", "[lemma] C."]))
        #expect(result.stdout == [
            "same | lemma | main.tex:3-3 | K5.1", "same | lemma | two.tex:1-1 | K5.2", "same | lemma | main.tex:5-5 | K5.3",
            "not read | main.tex:6 | \\import{./}{none} names a file that this command does not read",
            "not read | main.tex:7 | lemma begins here and has no end in its file",
            "flow environments: version 3, 3 in the manuscript, 3 in the flow; 3 same, 0 but for white space, 0 differ(s), 0 only in the manuscript, 0 only in the flow, 2 place(s) not read",
        ])
        #expect(result.exitCode == 1)
    }

    /// One lemma in the manuscript with this body, beside one position.
    private static func compare(_ body: String, _ position: String, preamble: [String] = []) throws -> [String] {
        try Array(run(["main.tex": document([body], preamble: preamble)], flow: holding([position])).stdout.dropLast())
    }

    // spec-example: flow-environments / which label is that of the environment
    @Test func `Only the label of the environment is no part of the body`() throws {
        #expect(try Self.compare("\\begin{lemma}\\label{lem:a}A $$x$$ b.\\end{lemma}", "[lemma lem:a] A $$x\\label{eq:1}$$ b.")
                == ["differs | lemma lem:a | main.tex:3-3 | K5.1 | first difference: the manuscript has \"A $$x$$ b.\", the flow \"A $$x\\label{eq:1}$$ b.\""])
        for body in ["A $$x\\label{eq:1}$$ b.", "A \\[x\\label{eq:1}\\] b.", "A\\footnote{\\label{fn:a} N.} b."] {
            #expect(try Self.compare("\\begin{lemma}\\label{lem:a}\(body)\\end{lemma}", "[lemma lem:a] \(body)") == ["same | lemma lem:a | main.tex:3-3 | K5.1"])
        }
        // A step of a proof has a label of its own.
        #expect(try Self.compare("\\begin{proof}\\textbf{Step 1.}\\label{st:1} A.\\end{proof}", "[proof] \\textbf{Step 1.}\\label{st:1} A.") == ["same | proof | main.tex:3-3 | K5.1"])
        let isOuter = FlowEnvironments.cleaned("\\begin{subfigure}\\label{fig:in}\\end{subfigure}\\caption{C}\\label{fig:out}", .float)
        #expect(isOuter.label == "fig:out")
    }

    @Test(arguments: ["[lemma lem:a: On $[0,1)$] One [x] and ].", "[lemma lem:a: On $(0,1]$] One [x] and ].", "[lemma lem:a: On {[}] One [x] and ]."])
    func `A bracket in a formula does not end the bracket of the position`(content: String) throws {
        #expect(try #require(FlowEnvironments.item(position: "K1.1", content: content, declared: [:])).body == "One [x] and ].")
    }

    @Test func `A definition holds no environment, with a star or without`() throws {
        let result = try Self.compare("Text.", "Nothing.", preamble: [
            "\\newcommand*{\\bl}{\\begin{lemma}}", "\\newcommand*{\\el}{\\end{lemma}}", "\\newenvironment*{own}{\\begin{lemma}}{\\end{lemma}}",
            "\\NewDocumentEnvironment{two}{m}{\\begin{lemma}}{\\end{lemma}}",
        ])
        #expect(result.isEmpty)
    }

    @Test func `What TeX passes over is no environment and no end`() throws {
        #expect(try Self.compare("x \\iffalse \\begin{lemma} A. \\end{lemma} \\fi y", "Nothing.").isEmpty)
        #expect(try Self.compare("\\begin{lemma} A \\iffalse\n\\end{lemma}\n\\fi b. \\end{lemma}", "[lemma] A \\iffalse\n  \\end{lemma}\n  \\fi b.")
                == ["same | lemma | main.tex:3-5 | K5.1"])
        let after = try Self.run(["main.tex": Self.document(["Text."]) + ["\\begin{lemma} A. \\end{lemma}"]], flow: Self.holding(["Nothing."]))
        #expect(after.exitCode == 0)
    }

    // spec-example: flow-environments / a name that nothing declares
    @Test func `A name that a package declares is compared or named`() throws {
        // The bracket of a position says that `claimbox` is one.
        #expect(try Self.compare("\\begin{claimbox}\\label{c:a} Other.\\end{claimbox}", "[claimbox c:a] A.").map { $0.prefix(8) } == ["differs "])
        #expect(try Self.compare("\\begin{lem}\\label{lem:a} A.\\end{lem}\\begin{keybox} B.\\end{keybox}\\begin{itemize}\\end{itemize}", "[lem lem:a] A.")
                == ["same | lem (lemma) lem:a | main.tex:3-3 | K5.1", "other environments, not compared | keybox (1)"])
    }

    @Test(arguments: [
        ("Proof of Lemma~\\ref{lem:a}", "lem:a"), ("Proof of \\cref{lem:a}", "lem:a"), ("Proof of the Main Theorem (\\ref{main})", "main"),
        ("Proof of the second part of Theorem~\\ref{thm:a}", "thm:a"), ("Proof of necessity", nil), ("Proof of Lemma 3.2", nil),
        ("Proof of Lemma~\\protect\\ref{lem:a}", "lem:a"), ("Proof of \\textup{Lemma~\\ref{lem:a}}", "lem:a"), ("Proof of \\hyperref[lem:a]{Lemma 1}", "lem:a"),
        ("Proof, using Lemma~\\ref{lem:b}", nil), ("Proof of the claim by Lemma~\\ref{lem:b}", nil), ("Proof that \\eqref{eq:1} holds", nil), ("Proof of the main result", nil),
    ] as [(String, String?)])
    func `A title names the statement only as what is proved`(title: String, label: String?) {
        #expect(FlowEnvironments.target(title) == label)
    }

    // spec-example: flow-environments / two of one title
    @Test func `Of two with one title those with one body are a pair and the rest is not guessed`() throws {
        let text = Self.document(["\\begin{example}[Ferry] One.\\end{example}", "\\begin{example}[Ferry] Two.\\end{example}"])
        #expect(try Self.run(["main.tex": text], flow: Self.holding(["[example: Ferry] Two.", "[example: Ferry] One."])).stdout.dropLast()
                == ["same | example \"Ferry\" | main.tex:3-3 | K5.2", "same | example \"Ferry\" | main.tex:4-4 | K5.1"])
        let unlike = try Self.run(["main.tex": text], flow: Self.holding(["[example: Ferry] Three.", "[example: Ferry] Four."]))
        #expect(unlike.stdout.dropLast().map { String($0.prefix { $0 != "|" }) } == ["only in the manuscript ", "only in the manuscript ", "only in the flow ", "only in the flow "])
        // The title of a proof pairs it as any other.
        #expect(try Self.compare("\\begin{proof}[Proof of the main result] A.\\end{proof}", "[proof: Proof of the main result] B.").map { $0.prefix(8) } == ["differs "])
    }

    @Test func `Another kind or another title is a difference`() throws {
        #expect(try Self.compare("\\begin{lemma}[Fares]\\label{lem:a} A.\\end{lemma}", "[theorem lem:a: Days] A.")
                == ["differs | lemma lem:a | main.tex:3-3 | K5.1 | the flow calls it theorem; the title is \"Fares\", in the flow \"Days\""])
    }

    @Test(arguments: [
        ("\\begin{figure}[ht] A. \\label{x:a} \\end{figure}", "[figure x:a] A."),
        ("\\begin{wrapfigure}{r}{3cm} A. \\label{x:a} \\end{wrapfigure}", "[figure x:a] A."),
        ("\\begin{theo}{Fares}{a} A. \\end{theo}", "[theo x:a: Fares] A."),
        ("\\begin{law}[name={Fares}, label=x:a] A. \\end{law}", "[law x:a: Fares] A."),
        ("\\begin{law}\\label{x:a} A. \\end{law}", "[Main Law x:a: Fares] A."),
        ("\\begin{alg}\\label{x:a} A. \\end{alg}", "[algorithm x:a] A."),
        ("\\begin{remark}\\label{x:a}\\end{remark}", "[remark x:a] \\label{x:a}"),
    ])
    func `The opening is no part of the body, whatever it holds`(text: String, position: String) throws {
        let found = try Self.compare(text, position, preamble: [
            "\\newtcbtheorem{theo}{Theorem}{}{x}", "\\newtheorem{law}{Main Law}", "\\spnewtheorem{alg}{Algorithm}{\\bfseries}{\\itshape}",
        ])
        #expect(found.count == 1 && found[0].hasPrefix("same | "), "\(found)")
    }

    @Test(arguments: [
        ("\\DeclareMathOperator*{\\fare}{a}", "\\DeclareMathOperator*{\\fare}{b}", true), ("\\newcommand*{\\fare}{3}", "\\newcommand*{\\fare}{4}", true),
        ("\\def\\fare{3}", "\\def\\fare{4}", true), ("\\let\\fare\\a", "\\let\\fare\\b", true), ("\\NewDocumentCommand{\\fare}{m}{3}", "\\NewDocumentCommand{\\fare}{m}{4}", true),
        ("\\newcommand{\\fare}{3}", "\\newcommand {\\fare} { 3}", false), ("\\newcommand{\\fare@x}{3}", "\\newcommand{\\fare@x}{4}", false),
        ("\\renewcommand{\\|}{\\fare a}", "\\renewcommand{\\|}{\\fare b}", false), ("\\newcommand{\\fare}{3}", "\\newcommand{\\fare}{3} \\iffalse \\newcommand{\\fare}{5} \\fi", false),
    ])
    func `Only a changed definition of a macro that is used counts`(now: String, old: String, isListed: Bool) throws {
        let text = ["\\begin{lemma}\\label{lem:a} \\fare. \\end{lemma}"]
        let result = try Self.run(["main.tex": Self.document(text, preamble: [now]), "old.tex": Self.document(text, preamble: [old])],
                                  ["--before", "old.tex"], flow: Self.holding(["[lemma lem:a] \\fare."]))
        #expect(result.stdout.contains { $0.hasPrefix("macro | ") } == isListed)
        #expect(result.exitCode == (isListed ? 1 : 0))
    }

    @Test func `A file of the earlier manuscript that is not read is said`() throws {
        let text = Self.document(["\\begin{lemma} A. \\end{lemma}"])
        let result = try Self.run(["main.tex": text, "old.tex": Self.document(["\\import{./}{m}"])], ["--before", "old.tex"], flow: Self.holding(["[lemma] A."]))
        #expect(result.stdout.contains("not read | the earlier manuscript, old.tex:3 | \\import{./}{m} names a file that this command does not read"))
        #expect(result.exitCode == 1)
    }

    @Test func `A difference between two forms of one letter is a difference`() throws {
        #expect(try Self.compare("\\begin{lemma} caf\u{E9}. \\end{lemma}\\begin{lemma} x \\end{lemma}", "[lemma] cafe\u{301}.").count == 3)
        #expect(try Self.compare("\\begin{lemma}\\label{lem:a} caf\u{E9}. \\end{lemma}", "[lemma lem:a] cafe\u{301}.").first?.hasSuffix("\"caf\u{E9}.\", the flow \"cafe\u{301}.\"") == true)
    }

    /// The lines without the last one, each cut to its kind and the fields that say where.
    private static func kinds(_ text: [String], _ positions: [String], preamble: [String] = []) throws -> [String] {
        try run(["main.tex": document(text, preamble: preamble)], flow: holding(positions)).stdout.dropLast().map { line in
            let fields = line.components(separatedBy: " | ")
            return ([fields[0]] + fields.dropFirst(2)).joined(separator: " | ")
        }
    }

    // spec-example: flow-environments / the statement a proof is of
    @Test func `A title without a reference leaves a proof to the statement before it`() throws {
        let text = ["\\begin{lemma}\\label{lem:a} A.\\end{lemma}", "\\begin{proof}[Proof of necessity] N.\\end{proof}",
                    "\\begin{lemma}\\label{lem:b} B.\\end{lemma}", "\\begin{proof}[Proof of necessity] M.\\end{proof}"]
        for title in ["", " of necessity", ": Proof of necessity"] {
            #expect(try Self.kinds(text, ["[lemma lem:a] A.", "[proof\(title)] N new.", "[lemma lem:b] B.", "[proof\(title)] M new."]).map { String($0.prefix(30)) } == [
                "same | main.tex:3-3 | K5.1", "differs | main.tex:4-4 | K5.2 ", "same | main.tex:5-5 | K5.3", "differs | main.tex:6-6 | K5.4 ",
            ])
        }
    }

    @Test func `A proof that follows another statement is not the same`() throws {
        let text = ["\\begin{lemma}\\label{lem:a} A.\\end{lemma}", "\\begin{lemma}\\label{lem:b} B.\\end{lemma}", "\\begin{proof}Immediate.\\end{proof}"]
        #expect(try Self.kinds(text, ["[lemma lem:a] A.", "[proof] Immediate.", "[lemma lem:b] B."])
                == ["same | main.tex:3-3 | K5.1", "same | main.tex:4-4 | K5.3", "differs | main.tex:5-5 | K5.2 | it is the proof of lem:b, in the flow that of lem:a"])
    }

    @Test(arguments: [
        ("\\begin{lem}[label=lem:a] A (i)\\label{it:1} b.\\end{lem}", "[lem lem:a] A (i)\\label{it:1} b."),
        ("\\begin{theo}{Fares}{a} A.\\end{theo}", "[theo x:a: Fares] \\begin{theo}{Fares}{a} A.\\end{theo}"),
        ("\\begin{restatable}[T]{thm}{again}\\label{thm:a} A.\\end{restatable}", "[thm thm:a: T] \\begin{restatable}[T]{thm}{again}\\label{thm:a} A.\\end{restatable}"),
        ("\\begin{lemma} A. % \\end{lemma}\nb.\n\\end{lemma}", "[lemma] \\begin{lemma} A. % \\end{lemma}\n  b.\n  \\end{lemma}"),
        ("\\begin{lemma}[name={Fares on $\\R$, days}, label=lem:a] A.\\end{lemma}", "[lemma lem:a: Fares on $\\R$, days] A."),
        ("\\begin{lemma}[The new name = old name]\\label{lem:a} A.\\end{lemma}", "[lemma lem:a: The new name = old name] A."),
        ("\\begin{lemma}[{On $(0,1]$}]\\label{lem:a} A.\\end{lemma}", "[lemma lem:a: On $(0,1]$] A."),
        ("\\begin{lemma}[On \\([0,1)\\)]\\label{lem:a} A.\\end{lemma}", "[lemma lem:a: On \\([0,1)\\)] A."),
        ("\\begin{lemma}[Fares in \\$]\\label{lem:a} A $x$.\\end{lemma}", "[lemma lem:a: Fares in \\$] A $x$."),
        ("\\begin{thm}\\label{thm:a} A.\\end{thm}", "[theorem thm:a] A."), ("\\begin{lem}[U] A.\\end{lem}", "[lemma: U] A."),
        ("\\begin{lemma}\\iffalse\\label{old}\\fi\\label{lem:a} A.\\end{lemma}", "[lemma lem:a] \\iffalse\\label{old}\\fi A."),
        ("\\begin{lemma} A \\def\\e{\\end{lemma}} b.\\end{lemma}", "[lemma] A \\def\\e{\\end{lemma}} b."),
        ("\\begin{lemma} A $x$$y$ b.\\label{lem:a}\\end{lemma}", "[lemma lem:a] A $x$$y$ b."),
        ("\\begin{figure}[ht]\nM.\\label{fig:a}\\end{figure}", "[figure fig:a] [ht]\n  M."),
    ])
    func `One environment in two ways of writing is the same`(text: String, position: String) throws {
        let found = try Self.compare(text, position, preamble: ["\\newtcbtheorem{theo}{Theorem}{}{x}"])
        #expect(found.count == 1 && found[0].hasPrefix("same | "), "\(found)")
    }

    @Test func `A dollar sign alone in a title does not hide a position`() throws {
        #expect(try #require(FlowEnvironments.item(position: "K1.1", content: "[lemma lem:b: Fares in $] B.", declared: [:])).body == "B.")
    }

    @Test func `A file brought in where TeX passes over the command is not read`() throws {
        let result = try Self.run([
            "main.tex": Self.document(["x \\iffalse \\input{b} \\import{./}{c} \\fi y"]), "b.tex": ["\\begin{lemma} B. \\end{lemma}"],
        ], flow: Self.holding(["Nothing."]))
        #expect(result == CommandResult(stdout: ["flow environments: version 3, neither the manuscript nor the flow holds an environment"], exitCode: 0))
    }

    @Test func `A word that begins an ordinary environment begins no position of this kind`() throws {
        #expect(try Self.compare("\\begin{list}{}{} x \\end{list}", "[document 12 of the harbour] It is public.") == ["other brackets, not compared | K5.1 [document …]"])
        #expect(try Self.compare("\\begin{restatable}{lemx}{again} A.\\end{restatable}", "Nothing.") == ["other environments, not compared | lemx (1)"])
    }

    @Test func `A definition inside a definition counts`() throws {
        #expect(FlowEnvironments.macros([Array("\\newcommand{\\setup}{\\newcommand{\\fare}{3}}")])["fare"] == ["\\newcommand{\\fare}{3}"])
    }

    @Test(arguments: [("of lem:a", "lem:a"), ("of `lem:a`", "lem:a"), ("of lemma lem:a", "lem:a"), ("of the lemma lem:a", "lem:a"),
                      ("of lem:a, first part", "lem:a"), ("of main", "main"), ("of theorem main", "main"), ("of the main result", nil), ("pr:a", nil)] as [(String, String?)])
    func `The bracket of a proof names its statement after the word of`(words: String, label: String?) {
        #expect(FlowEnvironments.looseTarget(words) == label)
    }

    @Test(arguments: ["Proof of Lemma 1", "Proof of the main theorem", "Proof of Lemma~\\protect\\ref{lem:a}"])
    func `A proof whose title names another statement in words is not said to be of the one before it`(title: String) throws {
        let text = ["\\begin{lemma}\\label{lem:a} A.\\end{lemma}", "\\begin{lemma}\\label{lem:b} B.\\end{lemma}", "\\begin{proof}[\(title)] N.\\end{proof}"]
        #expect(try Self.kinds(text, ["[lemma lem:a] A.", "[lemma lem:b] B.", "[proof of lem:a] N."]).last == "same | main.tex:5-5 | K5.3")
    }

    @Test func `A label in the bracket of a proof is taken as written`() throws {
        let lemma = "\\begin{lemma}\\label{lem:a} A.\\end{lemma}"
        #expect(try Self.kinds([lemma, "\\begin{proof}[Proof of \\eqref{eq:1}] N.\\end{proof}"], ["[lemma lem:a] A.", "[proof of eq:1] N."]).last == "same | main.tex:4-4 | K5.2")
        #expect(try Self.kinds([lemma, "\\begin{proof} N.\\end{proof}"], ["[lemma lem:a] A.", "[proof of lem:aa] N."]).last
                == "differs | main.tex:4-4 | K5.2 | it is the proof of lem:a, in the flow that of lem:aa")
        #expect(try Self.kinds([lemma, "\\begin{proof} N.\\end{proof}"], ["[lemma lem:a] A.", "[proof of thm:main] Another."]).suffix(2)
                == ["only in the manuscript | main.tex:4-4", "only in the flow | K5.2"])
    }

    @Test(arguments: ["remark", "example", "definition"]) func `A proof is not that of what is not proved`(kind: String) throws {
        let text = ["\\begin{lemma}\\label{lem:a} A.\\end{lemma}", "\\begin{\(kind)}\\label{x:a} R.\\end{\(kind)}", "\\begin{proof} N.\\end{proof}"]
        #expect(try Self.kinds(text, ["[lemma lem:a] A.", "[proof] N new.", "[\(kind) x:a] R."]).last?.hasPrefix("differs | main.tex:5-5 | K5.2 | first difference") == true)
    }

    @Test func `A file that is brought in once where TeX reads it counts`() throws {
        let two = ["\\begin{lemma}\\label{lem:z} Z.\\end{lemma}"]
        for body in [["\\iffalse \\input{b} \\fi", "\\input{./b.tex}"], ["\\input{b}", "\\iffalse \\input{b} \\fi"], ["\\iffalse \\input{c} \\fi \\input{b}"]] {
            let result = try Self.run(["main.tex": Self.document(body), "b.tex": two, "c.tex": ["\\begin{lemma} Y.\\end{lemma}"]], flow: Self.holding(["Nothing."]))
            #expect(result.stdout.dropLast() == ["only in the manuscript | lemma lem:z | b.tex:1-1"])
        }
    }

    @Test func `A new conditional inside text that is switched off does not keep it open`() throws {
        #expect(try Self.compare("\\iffalse \\newif\\ifdraft \\begin{lemma} A.\\end{lemma} \\fi", "Nothing.").isEmpty)
    }

    @Test func `A flow outside the format is refused`() throws {
        let box = try FlowBox()
        try box.lay("no flow\n", version: 3)
        try box.write(FlowCase.text(Self.manuscript), to: "main.tex")
        let result = box.run(["environments", ".", "--tex", "main.tex"])
        #expect(result.exitCode == 2 && result.stdout.isEmpty && !result.stderr.isEmpty)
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
