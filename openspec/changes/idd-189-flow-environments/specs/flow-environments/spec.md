## ADDED Requirements

### Requirement: A command compares the environments of a manuscript with those of its flow

`propositions flow environments <directory> --tex <main file>` SHALL read `FLOW.md` and `SOURCES.md` of the directory with the reader of the other flow commands, and the manuscript from its main file on, with every file that `\input` or `\include` names, in reading order; it SHALL write nothing. It SHALL print one line for each of these, in this order, and then one line with the counts:

| Line | When |
| ---- | ---- |
| `same \| <environment> \| <file>:<first line>-<last line> \| <position id>` | the two bodies are equal byte for byte |
| `white space \| …`, the same fields | they are equal only after each run of white space is taken as one space |
| `differs \| …`, the same fields and `first difference: …` | they are not equal then either |
| `only in the manuscript \| <environment> \| <file>:<lines>` | no position holds the environment; when it has a label that stands in a position, the line ends with those positions |
| `only in the flow \| <environment> \| <position id>` | the manuscript has no environment for the position |
| `macro \| <environment> \| <file>:<lines> \| uses …` | with `--before` only, see below |
| `not read \| <file>:<line> \| <why>` | a command that names a file the command does not read, by the rule of `propositions placeholders`, or an environment that has no end in its file |

The lines of the manuscript's environments SHALL stand in its reading order, whichever of the first four kinds they are, and those that are only in the flow after them. An environment is shown by its name after `\begin`, with the name it prints in parentheses when that is another, and by its label, or else its title, or for a proof the label of the statement it is of. The command SHALL exit with 0 when every line but the last begins with `same`, with 1 when another is printed, and with 2 when the flow or a manuscript cannot be read, the flow is not in the format or an argument is wrong; the message then stands on standard error and nothing on standard output. It SHALL NOT say which body is right or what is to be done with an environment.

#### Scenario: The table of environments is made from a comparison

- **WHEN** the command runs on a flow and on the manuscript that existed before it
- **THEN** each environment of the two sides stands in exactly one line of the first five kinds, and no file has changed

##### Example: a manuscript beside its flow

- **GIVEN** a flow at version 3 whose positions hold `[definition def:fare: Fare]`, `[lemma lem:fare: Lowest fare]`, `[proof]`, `[lemma lem:day]` with "at most 9 euros" and `[proposition: Winter]`, and another position that names `\ref{tab:prices}`; and a manuscript that declares `\newtheorem{lem}{Lemma}` and has the definition, `lem:fare` with its line broken in another place, a proof after it, `lem:day` with "at most 8 euros" and the table `tab:prices`
- **WHEN** the command runs
- **THEN** it prints `same` for the definition and the proof, `white space` for `lem:fare`, `differs` for `lem:day` with both texts from shortly before the 8 and the 9, `only in the manuscript` for the table with the position that names its label, `only in the flow` for the proposition, and exits with 1

---
### Requirement: What counts as an environment, and what its body is

In the manuscript the command SHALL take as an environment: one whose name is declared with `\newtheorem`, `\spnewtheorem`, `\declaretheorem` or `\newtcbtheorem`; one whose name, without a star and in small letters, is one of the common names that the ledger validator knows (such as `theorem`, `assumption` and `proof`), declared or not, since a class can declare it; one of `figure`, `wrapfigure`, `sidewaysfigure`, `table`, `wraptable`, `sidewaystable`, `longtable`, `algorithm` and `algorithm2e`; and `restatable`, which is the environment it names. An environment that a comment, a definition, a verbatim-like environment or a line TeX passes over holds is not one.

In the flow it SHALL take a position as an environment when its content begins with a bracket whose first word is such a name or the name such an environment prints. After that word stand the label and, after a colon and a space, the title; `of <label>` after `proof` names the statement.

The body SHALL be the text as it is written, comments included, without the opening and the end, without the title, without the label of the environment, and without the white space around it. That label is the first that stands in no environment inside; for a figure, a table or an algorithm that has none so, the first there is. When the content of a position gives the body with its `\begin` and `\end`, they are not part of it either.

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

---
### Requirement: Two environments are paired by what identifies them, never by a guess

The command SHALL pair the environments in these steps, each with what the steps before it left, each environment once: the same label; two proofs of the same statement, which is the one the title names or else the statement before the proof; the same title and the same kind; an equal body, white space aside, and the same kind. Two environments with different labels are never a pair. An environment that no step pairs SHALL be reported as standing on one side only.

#### Scenario: An environment without a label was reworded

- **WHEN** a remark without a label and a title has another body in the flow than in the manuscript
- **THEN** it is listed once as only in the manuscript and once as only in the flow

##### Example: pairs without a common label

- **GIVEN** a manuscript with `lem:a`, `lem:b`, a proof whose title names `lem:a`, a proof after it without a title, a remark titled Tides and two remarks with neither, and a flow with `[lemma lem:a]`, `[proof]`, `[lemma lem:b]`, three remarks, one titled Tides and one with the body of the second remark, and `[proof of lem:b]`
- **WHEN** the command runs
- **THEN** the first proof is paired with the proof after `lem:a` in the flow, the second with that of `lem:b`, the remark titled Tides by its title, the second remark by its body, and the last remark of each side is listed as only there

---
### Requirement: A body that has not changed can still use a changed macro

With `--before <main file>` the command SHALL read the macro definitions of an earlier manuscript and of this one, and SHALL list each environment of this one whose body uses a macro whose definitions are not the same in both, white space aside, or that uses such a macro through the definition of another. Definitions made by `\newcommand`, `\renewcommand`, `\providecommand`, `\DeclareRobustCommand`, `\DeclareMathOperator`, `\def` and its variants, `\let` and the document commands of `xparse` count; one that a package or a class makes is not seen.

#### Scenario: A unit is written in another way than before

- **WHEN** `\fare` uses `\euro` and the definition of `\euro` changed
- **THEN** a lemma that uses `\fare` is listed, also when its body is the same in the flow

##### Example: a macro that is defined in another way than before

- **GIVEN** `\euro` defined as `EUR` now and as `E` before, `\fare` as `4 \euro` in both, and `\day` with one space more before
- **WHEN** the command runs with `--before`
- **THEN** the lemma that uses `\fare` has a line `macro`, the lemma that uses `\day` has none, and the command exits with 1
