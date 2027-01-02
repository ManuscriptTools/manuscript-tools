# ledger-validation Specification

## Purpose

`propositions validate ledger`, the ledger validator in the Swift package: where it differs from the deleted Python validator `validate-propositions.py`, whose port it is, what its report says of each rule, which propositions R9 names as not examined, and what a ledger of schema version 1.10 has to have (issues 68, 63, 70 and 95).

## Requirements

### Requirement: The Swift ledger validator and the Python one answer alike

The ledger validator is one command, `propositions validate ledger`, which `propositions:prop-validate` runs and the other skills run as a gate. It is the port of `validate-propositions.py`. The command SHALL take the options `--jsonl`, `--json`, `--meta`, `--tex` and `--strict` and the subcommand `view-ordinal <path> [--uuid <id>]`. For the same files and arguments it SHALL print the same bytes on standard output and on standard error and exit with the same code as the script did: 0 when there is no error, 1 when there is one or, with `--strict`, a warning, and 2 when the check could not be done. It SHALL NOT write the ledger, its metadata or the manuscript. The cases of the test are the fixtures, a table that reaches every rule and generated ledgers. `validate-propositions.py` was deleted on 2027-01-01 (issue 328); what is said of the Python validator here is said of its last version. Its answers to the cases of the test are kept under `tests/fixtures/retired-python/`, and the test, which needs no Python, SHALL compare the command with them.

These are the differences, and the list is closed:

1. R9 lists the propositions it did not examine, as the requirement below says.
2. For a ledger of schema version 1.10 or later the Swift command reports the propositions without a `claim_type` or an `evidence_class`, as the requirement below says.
3. Where a field has a type that a rule cannot use, the Python validator stops with a traceback and exits with 1, the code of a finding. The Swift command prints nothing on standard output, names the entry and the field in one line on standard error, and exits with 2. The fields are `text` (missing, or not a string), `location` and `containing_block` (not a string, and not empty; for `containing_block` also `null` beside strings from schema version 1.2 on), `cites`, `asserts` and `introduces` (not a list, a string or an object), the items of `cites` (a list or an object) and of `asserts` (not a string), `claim_type` and `id` (a list or an object), and `schema_version` (not a string). The same holds for a ledger of the older layout that is not an object, for `propositions` that is `null`, a number, `true` or `false`, for `view-ordinal` with a line that is not an object or has no `id`, and for a file that cannot be read or, the manuscript's, is not UTF-8. The Python validator goes on in two cases that the Swift command refuses: a `containing_block` that is a number or a list in every proposition of a manuscript without theorem-like environments, and, for `view-ordinal`, an `id` that is a list or an object.
4. For a file that is not JSON or not UTF-8 the words after `parse error:` differ. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift command. It keeps a number as it is written, so that one past the range of a double is not `inf`; it reads a whole number of more than 4300 digits, at which the Python validator exits with 2.
5. The Python validator stops with a traceback at a chain of about a thousand citations, and at a circle of citations through an `id` that is not a string. The Swift command follows both.
6. Without `--jsonl` and `--json` the Swift command looks for `manuscript/propositions/main.jsonl` with its `_meta.json`, then for `manuscript/propositions/main.json`, and without `--tex` for `manuscript/main.tex`, in the working directory; the Python validator looks for them beside its own directory.
7. The input tree and the `\section` commands of R1.5 are read as the specification `multifile-manuscript-support` says, with the differences it lists; where one of them changes the tree, or the number of a line in a warning about an import macro, what is printed differs. A `%` or a backslash with a combining mark after it begins a comment or a command for the Python validator only. A `\section` whose short title holds an `\href` with options is read by the Swift command only. For an `\input` nested too deep the Python validator names the file by its resolved path and the Swift command as it is written. When the tree cannot be read, the Swift command does not print the warnings about import macros that came before, and on a disk that ignores the case of letters a message names a file in the case the disk has, and two spellings of one file are one file.
8. A line number in a `location` that does not fit into 64 bits makes the location unreadable for the Swift command.
9. The words of the help and of a message about a wrong argument differ, an option of the Swift command cannot be shortened, and an argument that begins with `-` is a value only when it is written with `=`.
10. Each follows the version of Unicode it was built with.
11. Where R13 looks for the start of a text, it reads the file in runs of 30 lines. The Python validator took a comment in the last line of a run for text, so a comment further on that repeats the words of a proposition could make it report drift where there is none, or call the text un-anchorable. For the Swift command it is a comment.
12. In a `location` and in `source.parts`, the names of two files are the same for the Swift command when they differ only in whether an accented letter is written as one character or as two, as macOS and a keyboard may write them. The Python validator compares them byte by byte.
13. A comment in the last line of a file that no line end follows is a comment for R1 and R13 (issue 342). The Python validator took it for text, so that R1 passed for a proposition whose words stand in that comment only. A proposition whose own `text` holds a comment without a line end is looked for in the file with that comment in it, as by the Python validator: it is found when it is the last line of the last file in reading order together with its comment, or is that comment alone. What counts as a comment is what the normalization takes for one everywhere else, so that a `%` in an `\url` of such a last line hides what follows it, as it does on a line that has a line end.

#### Scenario: A change to one validator

- **WHEN** a change alters what one of the two prints for a case of the test and leaves the other as it was
- **THEN** the test fails

##### Example: the two validators print the same

- **GIVEN** the ledgers of `tests/fixtures`, the table of cases and the generated ledgers of the tests
- **WHEN** both validators run on each
- **THEN** standard output, without the list of R9, standard error and the exit code are the same

##### Example: a text is normalized alike in both languages

- **GIVEN** texts put together from the pieces that a step of the normalization reads
- **WHEN** both languages normalize them
- **THEN** the results are the same bytes

##### Example: the vocabularies are those of the Python validators

- **GIVEN** the claim types and evidence classes of each profile, and the methods of a verification record
- **WHEN** the Swift lists are compared with those of the Python validators
- **THEN** they are the same, in the same order

##### Example: a field that a rule cannot use

- **GIVEN** a ledger whose second line has no `text`
- **WHEN** the Swift command runs
- **THEN** it prints nothing on standard output, says ``✗ entry 2 (<id>): it has no `text` `` on standard error, and exits with 2

##### Example: a comment that ends the lines read is still a comment

- **GIVEN** a manuscript with `The claim holds.` on line 61 and a comment that repeats it 30 or more lines before or after, and a ledger whose proposition with that text is located at `L61`
- **WHEN** `propositions validate ledger` runs on them
- **THEN** R13 reports no drift and the text is not called un-anchorable

##### Example: a comment that ends the file without a line end

- **GIVEN** a manuscript whose last line is `% see The claim holds.`, without a line end, and a ledger whose proposition has the text `The claim holds.`
- **WHEN** `propositions validate ledger` runs on them
- **THEN** R1 fails for the proposition when the sentence stands nowhere else; when it also stands on a line before the comment, R1 passes and R13 judges the location by that line; and when the proposition is retired as `line_comment`, it is not called live again

##### Example: a proposition that holds the comment that ends the file

- **GIVEN** a manuscript whose last line is `x=1. % a`, without a line end, and propositions with the texts `x=1.`, `x=1. % a` and `% a`
- **WHEN** `propositions validate ledger` runs on them
- **THEN** R1 and R13 pass for all three

##### Example: a file name in either form

- **GIVEN** a `main.tex` that includes a file whose name has an `é`, and a ledger whose `location` and `source.parts` name that file with the `é` in the same form or in the other (one character, or an `e` and a combining accent)
- **WHEN** `propositions validate ledger` runs on them, on macOS or on Linux
- **THEN** R13 finds the file and the list of parts does not differ

##### Example: a line that is not JSON

- **GIVEN** a ledger whose second line is `{oops`
- **WHEN** the Swift command runs
- **THEN** the line on standard error begins with `✗ parse error: JSONL line 2 parse error: `, and it exits with 2

##### Example: a chain of citations

- **GIVEN** 3,000 propositions, each of which cites the next one
- **WHEN** the Swift command runs
- **THEN** it prints `[PASS] R3 DAG — no cycle found` and exits with 0

##### Example: the default files

- **GIVEN** a directory with `manuscript/main.tex`, `manuscript/propositions/main.jsonl` and `manuscript/propositions/_meta.json`
- **WHEN** the Swift command runs there without options
- **THEN** it checks these three files


<!-- @trace
source: idd-302-cli-0-9-0
updated: 2026-12-31
code:
  - docs/SCHEMA.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/READINGS.md
  - plugins/propositions/docs/SCHEMA.md
  - plugins/propositions/docs/STRUCTURE.md
  - plugins/propositions/docs/VERIFICATION.md
  - plugins/propositions/docs/skill-setup/article-state.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/hooks.json
  - plugins/propositions/hooks/run-cli.sh
  - plugins/propositions/skills/prop-all/SKILL.md
  - plugins/propositions/skills/prop-annotate/SKILL.md
  - plugins/propositions/skills/prop-extract/SKILL.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - plugins/propositions/skills/prop-onboard/SKILL.md
  - plugins/propositions/skills/prop-proofread/SKILL.md
  - plugins/propositions/skills/prop-reorganize/SKILL.md
  - plugins/propositions/skills/prop-status/SKILL.md
  - plugins/propositions/skills/prop-sync/SKILL.md
  - plugins/propositions/skills/prop-validate/SKILL.md
  - plugins/propositions/templates/ledger/_meta.template.json
  - tests/PropositionsKitTests/CheckingSkillsTests.swift
  - tests/PropositionsKitTests/ComparisonGroupsTests.swift
  - tests/PropositionsKitTests/CompositionSkillsTests.swift
  - tests/PropositionsKitTests/ConstructionSkillsTests.swift
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/LedgerSkillsTests.swift
  - tests/PropositionsKitTests/PropositionWalkTests.swift
  - tests/PropositionsKitTests/SchemaRangeTests.swift
  - tests/PropositionsKitTests/SkillShellTests.swift
-->

---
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


<!-- @trace
source: idd-306-r9-unknown-blocks
updated: 2026-12-31
code:
  - Sources/PropositionsKit/LedgerEnvironmentRule.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/LedgerValidatorCases.swift
  - tests/PropositionsKitTests/LedgerValidatorTests.swift
-->

---
### Requirement: R9 names the propositions it did not examine

When a theorem-like environment has a label, the Swift command SHALL print, below the line with its counts, the number of propositions it did not examine and one line for each, with its `id`, or as `line <n>` or `entry <n>` where another proposition has the same `id`, and the reason, in the manner of the list of R13; when there is none, it prints no such line. These are the reasons: no `containing_block`; no `location`; a `location` that cannot be read; a `location` that names a file outside the input tree, or names a file under a schema version below 1.6; a `containing_block` whose label is that of an environment that has no `\end`; one whose label stands more than two lines after the `\begin` of an environment with no label on its first three lines; and one that names a theorem-like environment whose label no environment has, or whose label stands in an environment after the label that names it; and any other that is not known to name a section, as the requirement on the report defines it. A label in a proof names no environment. A `containing_block` names a theorem-like environment when it has a type in front (`theorem:thm:x`), or when its label begins with `thm:`, `lem:`, `prop:`, `cor:`, `def:`, `rem:`, `conj:` or the name of an environment that the manuscript declares with `\newtheorem`. A proposition whose `containing_block` is known to name a section is not in the list: R9 asks nothing of it. R9 reads no declaration but `\newtheorem`, as the Python version did: a proposition in an environment that `\declaretheorem`, `\spnewtheorem` or `\newtcbtheorem` declares is in the list, unless R9 reads that name all the same: `proof` always, and `theorem`, `lemma`, `proposition`, `corollary`, `definition`, `remark` and `conjecture` in a manuscript without a `\newtheorem`.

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


<!-- @trace
source: idd-306-r9-unknown-blocks
updated: 2026-12-31
code:
  - Sources/PropositionsKit/LedgerEnvironmentRule.swift
  - Sources/PropositionsKit/TheoremEnvironments.swift
  - tests/PropositionsKitTests/LedgerValidatorCases.swift
  - tests/PropositionsKitTests/LedgerValidatorTests.swift
-->

---
### Requirement: A ledger of schema 1.10 classifies every proposition

For a ledger whose `schema_version` is 1.10 or later, the Swift command SHALL report a proposition without the field `claim_type` as an error of R12, and one without the field `evidence_class` as a warning of R11, unless its `claim_type` is `connective`, `reference`, `scope_qualifier` or `commentary`, which assert nothing. For a ledger of an older version it SHALL report neither, so that a ledger in use keeps its result until its author raises the version. A field that is there and holds `null` is not missing: R11 and R12 report its value.

#### Scenario: A ledger moves to schema 1.10

- **WHEN** the `schema_version` of a ledger is raised from 1.9 to 1.10 and every proposition has both fields
- **THEN** the output is the same as before

##### Example: a proposition without its class

| `schema_version` | `claim_type` | `evidence_class` | Finding |
|---|---|---|---|
| 1.10 | `claim` | missing | warning of R11 |
| 1.10 | `commentary` | missing | none |
| 1.10 | missing | `derived` | error of R12 |
| 1.10 | missing | missing | error of R12, warning of R11 |
| 1.9 | missing | missing | none |

---
### Requirement: A pass line says no more than the rule looked at

These rules can pass over a part of what they are about: R1.5 a `\section` that does not begin its line, R2 and R3 an entry whose `id` a later entry has too, R9 a proposition whose environment it does not find, R11 and R12 one without the field. Their pass lines SHALL say what was not found and SHALL NOT say that every section, citation or proposition has the property, in both ledger validators.

#### Scenario: A proposition without a claim type or an evidence class

- **WHEN** a ledger of a schema version from 1.2 to 1.9 has a proposition without `claim_type` and without `evidence_class`, and every other proposition has values of the profile
- **THEN** the lines of R11 and R12 begin with `[PASS]`, and neither says "all props"

#### Scenario: A section that is not looked at, and an entry behind another

- **WHEN** a manuscript has a `\section` after spaces that no proposition covers, or an `id` stands twice and only the first entry cites an id that does not exist
- **THEN** the line of R1.5 or R2 says what was not found, and does not say that every section has a proposition or that all citations resolve

##### Example: the pass lines

| Rule | Profile | Words after the name of the rule |
|---|---|---|
| R1.5 | any | `no section found without a prop` |
| R2 | any | `no dangling cite found` |
| R3 | any | `no cycle found` |
| R9 | any | `no prop found outside its declared theorem-like env boundaries (<n> envs checked)` |
| R11 | default | `no evidence_class outside the canonical set (verified/derived/hypothesized/conventional/open)` |
| R11 | another | `no evidence_class outside profile '<name>'` |
| R12 | default | `no claim_type outside the canonical set (12-element enum per SCHEMA.md)` |
| R12 | another | `no claim_type outside profile '<name>'` |

<!-- @trace
source: idd-68-pass-lines
updated: 2026-12-31
code:
  - Sources/PropositionsKit/LedgerEnvironmentRule.swift
  - Sources/PropositionsKit/LedgerFieldRules.swift
  - tests/PropositionsKitTests/LedgerValidatorCases.swift
-->
