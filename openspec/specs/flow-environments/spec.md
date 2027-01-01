# flow-environments Specification

## Purpose

When a manuscript is rewritten to follow a flow, the body of each lemma, proof, figure and table has to be what the flow holds, byte for byte, unless the author decided otherwise. This capability states what the subcommand `propositions flow environments` compares of the two and how it pairs them. What is done with an environment that differs, or that stands on one side only, is for the author to decide.

## Requirements

### Requirement: A command compares the environments of a manuscript with those of its flow

`propositions flow environments <directory> --tex <main file>` SHALL read `FLOW.md` and `SOURCES.md` of the directory with the reader of the other flow commands, and the manuscript from its main file on, with every file that `\input` or `\include` names, in reading order; it SHALL write nothing. It SHALL print one line for each of these, in this order, and then one line with the counts:

| Line | When |
| ---- | ---- |
| `same \| <environment> \| <file>:<first line>-<last line> \| <position id>` | the two bodies are equal byte for byte, and neither the kind nor the title differs |
| `white space \| …`, the same fields | they are equal only after each run of white space is taken as one space |
| `differs \| …`, the same fields and what differs | they are not equal then either, with both bodies from shortly before the first difference; or the flow calls the environment another kind, or both sides give a title of something other than a proof and the titles are not equal; or a proof is of another statement |
| `only in the manuscript \| <environment> \| <file>:<lines>` | no position holds the environment; when it has a label that stands in a position, the line ends with those positions |
| `only in the flow \| <environment> \| <position id>` | the manuscript has no environment for the position |
| `macro \| <environment> \| <file>:<lines> \| uses …` | with `--before` only, see below |
| `other environments, not compared \| <name> (<number>), …` | the manuscript has environments that nothing says are of this kind, those of LaTeX and of the packages in common use left out |
| `other brackets, not compared \| <position id> [<first word> …], …` | the content of a position begins with a bracket that names no environment |
| `not read \| <file>:<line> \| <why>` | a command that names a file the command does not read, by the rule of `propositions placeholders`, or an environment that has no end in its file; with `--before` also such a command of the earlier manuscript |

The lines of the manuscript's environments SHALL stand in its reading order, whichever of the first four kinds they are, and those that are only in the flow after them. An environment is shown by its name after `\begin`, with the name it prints in parentheses when that is another, and by its label, or else its title, or for a proof the label of the statement it is of. The command SHALL exit with 0 when every line but the last begins with `same` or `other`, with 1 when another is printed, and with 2 when the flow or a manuscript cannot be read, the flow is not in the format or an argument is wrong; the message then stands on standard error and nothing on standard output. It SHALL NOT say which body is right or what is to be done with an environment.

#### Scenario: The table of environments is made from a comparison

- **WHEN** the command runs on a flow and on the manuscript that existed before it
- **THEN** each environment of the two sides stands in exactly one line of the first five kinds, and no file has changed

##### Example: a manuscript beside its flow

- **GIVEN** a flow at version 3 whose positions hold `[definition def:fare: Fare]`, `[lemma lem:fare: Lowest fare]`, `[proof]`, `[lemma lem:day]` with "at most 9 euros" and `[proposition: Winter]`, and another position that names `\ref{tab:prices}`; and a manuscript that declares `\newtheorem{lem}{Lemma}` and has the definition, `lem:fare` with its line broken in another place, a proof after it, `lem:day` with "at most 8 euros" and the table `tab:prices`
- **WHEN** the command runs
- **THEN** it prints `same` for the definition and the proof, `white space` for `lem:fare`, `differs` for `lem:day` with both texts from shortly before the 8 and the 9, `only in the manuscript` for the table with the position that names its label, `only in the flow` for the proposition, and exits with 1


<!-- @trace
source: idd-189-flow-environments
updated: 2027-01-01
code:
  - CHANGELOG.md
  - CLAUDE.md
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/FlowEnvironments.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/FlowEnvironmentsTests.swift
-->

---
### Requirement: What counts as an environment, and what its body is

In the manuscript the command SHALL take as an environment: one whose name is declared with `\newtheorem`, `\spnewtheorem`, `\declaretheorem` or `\newtcbtheorem`; one whose name, without a star and in small letters, is one of the common names that the ledger validator knows (such as `theorem`, `assumption` and `proof`), or a usual short form of one, such as `thm` for `theorem` or `lem` for `lemma`, declared or not, since a class or a package can declare it; one whose name is also the first word of the bracket of a position and is not that of an environment LaTeX or a package in common use has for something else, such as `document`; one of `figure`, `wrapfigure`, `sidewaysfigure`, `table`, `wraptable`, `sidewaystable`, `longtable`, `algorithm` and `algorithm2e`; and `restatable`, which is the environment it names. An environment is not one when it stands in a comment, a definition or a verbatim-like environment, between `\iffalse` or `\if0` and its `\fi` or `\else`, or after `\endinput` or `\end{document}`; an `\end` there ends nothing. What a file holds that is brought in only from such a place is none either.

In the flow it SHALL take a position as an environment when its content begins with a bracket and what stands first in it is such a name or the name such an environment prints. A bracket inside a formula or braces does not count; where that finds no end, every bracket does. After the name stand the label and, after a colon and a space, the title; `of <label>` after `proof`, also with the kind before the label, names the statement when it holds a colon, as `lem:a` does, or is the label of an environment of either side.

The body SHALL be the text as it is written, comments included, without the opening and the end, without the title, without the label of the environment, and without the white space around it. The opening includes the place of a float, such as `[ht]`, also when the body in the flow begins with it, and for `wrapfigure` and `wraptable` its two arguments. When a position gives a label in its bracket, that is the label of the environment there. Otherwise it is the first `\label` that stands in no environment inside, no displayed formula and no braces; of a proof only one with which the body begins; of a figure, a table or an algorithm that has none so, the first there is. A title and a label given as arguments of a `\newtcbtheorem` environment, or as the keys `name`, `title` and `label` of the option, are read there; braces around the whole of a title are no part of it. When the content of a position gives the body with its `\begin` and `\end`, they are not part of it either.

#### Scenario: A lemma holds an equation with a label

- **WHEN** a lemma without a label of its own holds an equation with the label `eq:h`
- **THEN** the lemma is an environment without a label, and `\label{eq:h}` is a part of its body

##### Example: the content of a position and the environment it holds

| Content begins | Environment | Label | Title | Proof of |
| -------------- | ----------- | ----- | ----- | -------- |
| `[lemma lem:a: Fares]` | lemma | `lem:a` | Fares | |
| `[lemma lem:a]` | lemma | `lem:a` | | |
| `[lemma: Fares]` | lemma | | Fares | |
| `[lemma]` | lemma | | | |
| `[proof of lem:a]` | proof | | | `lem:a` |
| `[proof: Proof of Lemma~\ref{lem:a}]` | proof | | Proof of Lemma~\ref{lem:a} | `lem:a` |
| `[see the record]` | none | | | |

##### Example: what the command takes for an environment of the manuscript

- **GIVEN** a manuscript that declares `\declaretheorem[style=plain, name=Theorem]{thm}` and `\newtheorem*{law}{Law of the Sea}` and defines an environment `own` with `\begin{lemma}` in it
- **WHEN** it has a `law`, an `assumption`, a `restatable` of `thm`, a `figure*` with its label inside a `center`, an `equation`, a lemma in a comment, one between `\iffalse` and `\fi`, one in a `verbatim`, and a lemma with a labelled equation
- **THEN** the environments are `law (law of the sea)`, `assumption`, `thm (theorem)`, `figure` with the label inside the `center`, and the last lemma without a label

##### Example: which label is that of the environment

- **GIVEN** a lemma with the label `lem:a` whose body is `A $$x$$ b.` in the manuscript, while the position `[lemma lem:a]` has `A $$x\label{eq:1}$$ b.`
- **WHEN** the command runs
- **THEN** the lemma `differs`, since `eq:1` is not its label; and it is the `same` when both sides have `\label{eq:1}`

##### Example: a name that nothing declares

| In the manuscript, not declared there | In the flow | Line |
| ------------------------------------- | ----------- | ---- |
| `\begin{claimbox}\label{c:a}` | `[claimbox c:a]` | the two are compared |
| `\begin{keybox}` | nothing | `other environments, not compared \| keybox (1)` |
| `\begin{itemize}` | nothing | none |


<!-- @trace
source: idd-189-flow-environments
updated: 2027-01-01
code:
  - CHANGELOG.md
  - CLAUDE.md
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/FlowEnvironments.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/FlowEnvironmentsTests.swift
-->

---
### Requirement: Two environments are paired by what identifies them, never by a guess

The command SHALL pair the environments in these steps, each with what the steps before it left, each environment once: the same label; two proofs of the same statement, which is the one that the title names by a reference after the word `of` (`Proof of Lemma~\ref{lem:a}`, but not `Proof of the claim by \cref{lem:b}`), or else the statement before the proof, one that is not proved (a definition, a remark, an example, an assumption and the like) left out; the same title and the same kind; an equal body, white space aside, and the same kind, the first of several. In each of the first three steps those with an equal body SHALL come first, and of the others a pair is made only where one is left on each side. Two environments with different labels are never a pair. Two proofs that are paired and are of different statements `differ`, unless one of them says in words without a reference what it proves (`Proof of Lemma 1`), since that can be either statement. An environment that no step pairs SHALL be reported as standing on one side only.

#### Scenario: An environment without a label was reworded

- **WHEN** a remark without a label and a title has another body in the flow than in the manuscript
- **THEN** it is listed once as only in the manuscript and once as only in the flow

##### Example: pairs without a common label

- **GIVEN** a manuscript with `lem:a`, `lem:b`, a proof whose title names `lem:a`, a proof after it without a title, a remark titled Tides and two remarks with neither, and a flow with `[lemma lem:a]`, `[proof]`, `[lemma lem:b]`, three remarks, one titled Tides and one with the body of the second remark, and `[proof of lem:b]`
- **WHEN** the command runs
- **THEN** the first proof is paired with the proof after `lem:a` in the flow, the second with that of `lem:b`, the remark titled Tides by its title, the second remark by its body, and the last remark of each side is listed as only there

##### Example: the statement a proof is of

- **GIVEN** a manuscript with `lem:a`, a proof titled `Proof of necessity`, `lem:b` and a second proof with that title, and a flow with the four in this order, the proofs as `[proof]`, `[proof of necessity]` or `[proof: Proof of necessity]` and with other bodies
- **WHEN** the command runs
- **THEN** each proof is paired with the one after the same lemma, since `necessity` is the label of nothing, and both `differs`

##### Example: two of one title

- **GIVEN** two examples titled Ferry with the bodies One and Two, and a flow with two such positions
- **WHEN** the flow has the bodies in the other order, or has the bodies Three and Four
- **THEN** in the first case each is paired with the position of its body, and in the second all four are listed as standing on one side only


<!-- @trace
source: idd-189-flow-environments
updated: 2027-01-01
code:
  - CHANGELOG.md
  - CLAUDE.md
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/FlowEnvironments.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/FlowEnvironmentsTests.swift
-->

---
### Requirement: A body that has not changed can still use a changed macro

With `--before <main file>` the command SHALL read the macro definitions of an earlier manuscript and of this one, and SHALL list each environment of this one whose body uses a macro whose definitions are not the same in both, white space aside, or that uses such a macro through the definition of another. Definitions made by `\newcommand`, `\renewcommand`, `\providecommand`, `\DeclareRobustCommand`, `\DeclareMathOperator`, each with or without a star, `\def` and its variants, `\let` and the document commands of `xparse` count; one that a package or a class makes is not seen.

#### Scenario: A unit is written in another way than before

- **WHEN** `\fare` uses `\euro` and the definition of `\euro` changed
- **THEN** a lemma that uses `\fare` is listed, also when its body is the same in the flow

##### Example: a macro that is defined in another way than before

- **GIVEN** `\euro` defined as `EUR` now and as `E` before, `\fare` as `4 \euro` in both, and `\day` with one space more before
- **WHEN** the command runs with `--before`
- **THEN** the lemma that uses `\fare` has a line `macro`, the lemma that uses `\day` has none, and the command exits with 1

<!-- @trace
source: idd-189-flow-environments
updated: 2027-01-01
code:
  - CHANGELOG.md
  - CLAUDE.md
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/FlowEnvironments.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/FlowEnvironmentsTests.swift
-->