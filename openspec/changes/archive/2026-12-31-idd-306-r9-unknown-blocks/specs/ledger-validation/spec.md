## MODIFIED Requirements

### Requirement: The ledger validator reports what each rule looked at

With `--report <file>` the Swift command SHALL write the report of the specification `check-report`. The report SHALL have one entry for each rule, in the order in which the validator runs them: `PROFILE`, `R1`, `R1.5`, `R2`, `R3`, `R4`, `R7`, `R8`, `R9`, `R10`, `R11`, `R12`, `R13`, `source.parts`. `mode` SHALL have the option `--strict` when it was given, and `scope`, for a rule that reads the manuscript or depends on the schema version, what it read.

The unit is the proposition, except for R1.5, whose units are the `\section` commands, R4, which judges the ledger as one unit, `article`, and `PROFILE` and `source.parts`, whose unit is `_meta.json`. A proposition is named as in every report. A ledger of the older layout has no lines, so a proposition of it that its `id` does not single out is named `entry <n>` by its place in the list.

A unit is sorted as follows.

| Rule | Nothing to compare | Skipped |
|---|---|---|
| R1 | — | retired as `line_comment` or `removed`, with a text that has no words |
| R1.5 | — | a `\section` that does not begin its line, or whose title opens on a later line |
| R2, R3 | R2: no `cites` | an entry whose `id` a later entry has too |
| R4 | none of the words that its two patterns look for | — |
| R9 | the `containing_block` is known to name a section, and no environment has it as its label | the cases of the requirement about R9 |
| R10 | a `claim_type` other than `connective` and `reference` | no `claim_type` |
| R11 | no `evidence_class`, and a `claim_type` that needs none | no `evidence_class`, under a schema below 1.10 |
| R12 | — | no `claim_type`, under a schema below 1.10 |
| R13 | retired as `line_comment` or `removed`, and the text is gone | no words in the text; the text is in no file; the location cannot be read; the text cannot be anchored; another entry with the `id` is retired |

R7, R11 and R12 do not run under a schema version below 1.2, and R11 and R12 do not run when the profile is not valid. When no theorem-like environment has a label, R9 has nothing in `examined`. With and without such an environment, a proposition has nothing to compare only when its `containing_block`, without the part after a slash, is known to name a section. A label of the manuscript is one when it stands after `\part`, `\chapter`, `\section`, `\subsection`, `\subsubsection`, `\paragraph` or `\subparagraph`, on that line or one of the next three, outside a comment and before a `\begin`. A block that is no label of the manuscript is one when it begins with `sec:`, `ssec:`, `subsec:`, `subsubsec:`, `app:` or `section:`, or is `title`, `abstract`, `introduction`, `background`, `method`, `methods`, `results`, `discussion`, `conclusion`, `conclusions`, `appendix`, `acknowledgments`, `acknowledgements` or `footnote-` with a number, or when it is the title of a section in small letters with its words joined by hyphens (`Open directions` is `open-directions`; an apostrophe ends a word or is left out), if the title stands on the line of its command and has only ASCII characters, no command, no brace and no formula; this list is closed. A title that begins with the name of an environment names no section for certain (`Hypothesis 1`): one that a `\begin` has, one that `\newtheorem`, `\spnewtheorem`, `\declaretheorem` or `\newtcbtheorem` declares or prints on the line of the command, or one of `theorem`, `lemma`, `proposition`, `corollary`, `definition`, `remark`, `conjecture`, `proof`, `assumption`, `axiom`, `case`, `claim`, `condition`, `criterion`, `example`, `exercise`, `fact`, `hypothesis`, `notation`, `observation`, `postulate`, `principle`, `problem`, `property`, `question`, `result` and `step`. The lines are read as they stand, those of a `verbatim` and of a macro too. Every other proposition is skipped, since the manuscript can have an environment without a label or one declared in a way that R9 does not read. A retired proposition whose absence R1 confirmed has a finding of the severity `info`. On a circle of citations every proposition SHALL have a finding of R3, also those that the printed line does not name; one that nobody cites and whose `claim_type` need not be cited has a finding of the severity `info`. A proposition with the `id` of one whose absence R1 confirmed covers no section, in both validators. The scope of R1.5 SHALL name those propositions, and the ones whose location covers no line; that of R4 what each of its two patterns found, that both are written in the words of one manuscript, and the propositions that introduce `H` after the first, which pattern C does not read.

In the report of a check that exits with 2 because it could not be done, every rule SHALL have `not_run` with the reason.

#### Scenario: A rule that passes over a proposition

- **WHEN** a rule does not look at a proposition of the ledger
- **THEN** the report names the proposition under that rule, with the reason or as one of which the rule asks nothing

##### Example: every unit is in one list

- **GIVEN** the table of cases and the generated ledgers of the tests
- **WHEN** the command reports on each
- **THEN** every rule that ran has each proposition in exactly one list, no finding is on a unit that was not examined, and the errors and warnings of the report are as many as the ones printed, apart from the further propositions on a circle

##### Example: what a rule passes over

- **GIVEN** a ledger in which the lines 1, 3 and 4 have the same `id`
- **WHEN** the command reports on it
- **THEN** R2 has `line 1` and `line 3` in `skipped` and `line 4` in one of the two other lists

##### Example: the report changes no line

- **GIVEN** a ledger, its metadata and a manuscript of two files
- **WHEN** the command runs with and without `--report report.json`
- **THEN** both runs print the same and exit with the same code, the run without the option writes no file, and the report has the SHA-256 of the four files

##### Example: a report in place of an input

- **GIVEN** a ledger `main.jsonl` and a symbolic link `link` to it
- **WHEN** the command runs with `--report link`
- **THEN** it exits with 2 and the ledger is unchanged

### Requirement: R9 names the propositions it did not examine

When a theorem-like environment has a label, the Swift command SHALL print, below the line with its counts, the number of propositions it did not examine and one line for each, with its `id`, or as `line <n>` or `entry <n>` where another proposition has the same `id`, and the reason, in the manner of the list of R13; when there is none, it prints no such line. These are the reasons: no `containing_block`; no `location`; a `location` that cannot be read; a `location` that names a file outside the input tree, or names a file under a schema version below 1.6; a `containing_block` whose label is that of an environment that has no `\end`; one whose label stands more than two lines after the `\begin` of an environment with no label on its first three lines; and one that names a theorem-like environment whose label no environment has, or whose label stands in an environment after the label that names it; and any other that is not known to name a section, as the requirement on the report defines it. A label in a proof names no environment. A `containing_block` names a theorem-like environment when it has a type in front (`theorem:thm:x`), or when its label begins with `thm:`, `lem:`, `prop:`, `cor:`, `def:`, `rem:`, `conj:` or the name of an environment that the manuscript declares with `\newtheorem`. A proposition whose `containing_block` is known to name a section is not in the list: R9 asks nothing of it. R9 reads no declaration but `\newtheorem`, as the Python version does: a proposition in an environment that `\declaretheorem`, `\spnewtheorem` or `\newtcbtheorem` declares is in the list, unless R9 reads that name all the same: `proof` always, and `theorem`, `lemma`, `proposition`, `corollary`, `definition`, `remark` and `conjecture` in a manuscript without a `\newtheorem`.

#### Scenario: A block that no environment has

- **WHEN** a proposition has the `containing_block` `thm:none` and no environment has that label
- **THEN** R9 lists it with that reason

##### Example: R9 names what it did not examine

- **GIVEN** a manuscript with a theorem labelled `thm:main`, and propositions with the `containing_block` `thm:none`, `discussion/2`, and `thm:main` with the location `page 3`
- **WHEN** the command runs
- **THEN** the list has the first and the third, with the reasons that no environment has the label and that the location cannot be read

##### Example: a label that does not name its environment

- **GIVEN** a theorem with `\label{thm:a}` on its first line, `\label{eq:b}` in an equation on its second line and `\label{thm:c}` on its fourth, a proof with `\label{pf:a}`, and a proposition with each of the last three labels as its `containing_block`
- **WHEN** the command runs
- **THEN** the list has all three: the one with `thm:c` with the reason that its environment has another label before it, and the two others with the reason that it names no environment that R9 reads and is not known to name a section

#### Scenario: A manuscript without theorems

- **WHEN** no theorem-like environment of the manuscript has a label
- **THEN** both validators print `[SKIP] R9 env-consistency — no theorem-like envs in tex (or empty)` and no list, and the report of R9 has no `not_run`

##### Example: the propositions of an article without theorems

- **GIVEN** a manuscript with `\section{One}\label{intro}`, a second section with `\label{s:two}` two lines below, a `\declaretheorem{hypothesis}`, a `hypothesis` with the labels `main` and `app:h`, and a theorem labelled `thm:open` without `\end`; and a proposition with each of these: no `containing_block`, `sec:one/2`, `thm:none`, `thm:open`, `hyp:x`, `main`, `discussion/2`, `app:a`, `hypothesis-1`, `intro`, `app:h`, `footnote-3`, `footnote-x`, `s:two/1`, `thm`
- **WHEN** the command writes its report
- **THEN** those with `sec:one/2`, `discussion/2`, `app:a`, `intro`, `footnote-3` and `s:two/1` are in `nothing_to_compare`, and the nine others are in `skipped`, each with its reason

##### Example: a block that is not known to name a section

- **GIVEN** a manuscript with the sections `Open Directions` (`\subsection*`), `Results, and: uses` (with a short title and a label), `Theorem 2`, `A--b`, one with a formula in its title, one inside a comment and one whose title goes on on the next line; a `hypothesis` with the label `main`, which is not declared; a figure with the label `fig:a`; and propositions with the blocks `open-directions/item-1`, `results-and-uses`, `sec:none`, `a-b`, `hyp:x`, `main`, `theorem-2`, `old-ideas`, `fig:a` and `late`
- **WHEN** the command runs, and runs again on the same manuscript with a labelled theorem
- **THEN** in both runs the first four have nothing to compare, and the others are skipped

##### Example: a title that can name an environment

- **GIVEN** a paragraph with the title `Hypothesis 1` and `\declaretheorem{hypothesis}`; a section `Demand 1` where `\newtheorem` declares `Demand`, prints `Demand`, or a `\begin{demand}` stands; a section `Main result 1` with `\newtheorem{main-result}`; and the sections `Study 1`, `Fechner's law` and, with a space after the command, `Space one`; with a proposition for each
- **WHEN** the command runs
- **THEN** the propositions of `study-1`, `fechners-law`, `fechner-s-law` and `space-one` have nothing to compare, and the others are skipped
