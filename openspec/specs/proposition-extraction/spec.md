# proposition-extraction Specification

## Purpose

Proposition extraction turns a paragraph or section of a manuscript into ledger propositions through a skill with mechanical gates at each step. It exists because the validator alone proves that extracted text was not fabricated but cannot show that nothing in the target range was left out.

## Requirements

### Requirement: Extraction ships as its own skill

The propositions plugin SHALL ship a skill whose `SKILL.md` declares `name: prop-extract`, located under the plugin's `skills/prop-extract/` directory. No other skill of the plugin SHALL describe the extraction procedure; a skill that needs text extracted SHALL name `propositions:prop-extract`.

#### Scenario: Skill is present in the published payload

- **WHEN** the plugin payload is inspected
- **THEN** `plugins/propositions/skills/prop-extract/SKILL.md` exists with frontmatter `name: prop-extract`, and no other `SKILL.md` in the repository declares `name: prop-extract`

#### Scenario: Other skills point to the extraction skill

- **WHEN** a reader opens a skill of the plugin that mentions extracting text into propositions, other than `propositions:prop-extract`
- **THEN** that skill names `propositions:prop-extract` as the procedure for extraction and does not restate its steps


<!-- @trace
source: idd-165-prop-skills-by-action
updated: 2026-12-02
code:
  - plugins/propositions/skills/prop-extract/SKILL.md
tests:
  - tests/PropositionsKitTests/LedgerSkillsTests.swift
-->

---
### Requirement: Profile selects the extraction reference

The extraction skill SHALL read the target ledger's declared profile before extracting and SHALL load exactly one domain reference: `references/empirical.md` for `empirical`, and `references/math.md` for `default` or an absent profile.

#### Scenario: Empirical ledger

- **WHEN** the target ledger's `_meta.json` declares `"profile": "empirical"`
- **THEN** the skill loads `references/empirical.md` and does not load `references/math.md`

#### Scenario: Ledger without a profile

- **WHEN** the target ledger's `_meta.json` declares no profile
- **THEN** the skill loads `references/math.md`

---
### Requirement: Temporary identifiers are replaced by UUID v7

The command `propositions assign-ids` reads a JSONL file in which proposition identifiers matching `tmp:[A-Za-z0-9_-]+` are temporary. For each temporary identifier used as an `id`, the command SHALL generate one UUID v7 (RFC 9562) and SHALL substitute it for that identifier in every `id` and `cites` entry. Identifiers that are already UUIDs SHALL be left unchanged, as SHALL every other field and the line order. Within one run, generated UUIDs SHALL strictly increase in the order their temporary identifiers first appear as an `id`. The command SHALL write to standard output, or to the path given by `--out`, and SHALL NOT modify its input file.

#### Scenario: Temporary ids and cites are replaced consistently

- **WHEN** the input holds three propositions with ids `tmp:a`, `tmp:b`, `tmp:c`, where `tmp:c` cites `tmp:a` and an existing UUID `0190a000-0000-7000-8000-000000000001`
- **THEN** the output holds three distinct UUID v7 ids in increasing order, the cites of the third proposition are the UUID assigned to `tmp:a` followed by `0190a000-0000-7000-8000-000000000001`, and the output passes validator rules R2, R7 and R8

#### Scenario: Dangling temporary cite

- **WHEN** a proposition cites `tmp:z` and no proposition has `id` `tmp:z`
- **THEN** the script reports `tmp:z` as unresolved, writes no output, and exits with status 1

#### Scenario: Duplicate temporary id

- **WHEN** two propositions both have `id` `tmp:a`
- **THEN** the script reports the duplicate, writes no output, and exits with status 1

#### Scenario: Refusal to overwrite

- **WHEN** `--out` names a file that already exists or names the input file itself
- **THEN** the script writes nothing and exits with status 2

---
### Requirement: Coverage check reports uncovered text in a line range

The command `propositions validate coverage` takes a `.tex` file, an inclusive line range, and a JSONL ledger. Candidate propositions SHALL be those that carry no `retired` field, whose `location` refers to the same file under the file-qualified location rules, and whose line span intersects the range. The command SHALL normalize the range with the same normalization R1 uses, locate each candidate's normalized text within it, and report every maximal run of normalized text that no candidate covers and that contains at least one letter or digit once layout commands are removed, with the source line numbers where the run starts and ends. When a candidate's text occurs more than once in the range, the occurrence nearest its `location` start line SHALL be used; a tie SHALL be reported as a warning rather than resolved by guessing. A candidate whose text cannot be located in the range SHALL be reported as a warning and SHALL NOT count toward coverage. The layout commands SHALL be exactly these 22, each with an optional star: `\appendix`, `\bigskip`, `\centering`, `\clearpage`, `\footnote`, `\footnotesize`, `\Huge`, `\huge`, `\item`, `\LARGE`, `\Large`, `\large`, `\maketitle`, `\medskip`, `\newpage`, `\noindent`, `\normalsize`, `\par`, `\scriptsize`, `\small`, `\smallskip`, `\tiny`. No other command SHALL be removed. The command SHALL exit with status 0 when no uncovered run exists, 1 when at least one exists, and 2 when its inputs cannot be read or the range is invalid.

#### Scenario: Fully covered paragraph

- **WHEN** a range holds two sentences and the ledger holds one proposition per sentence with verbatim text
- **THEN** the script reports zero uncovered runs and exits with status 0

#### Scenario: Dropped clause

- **WHEN** a range holds the sentence "The sample was large, but the effect was small." on line 12, and the ledger covers only "The sample was large,"
- **THEN** the script reports one uncovered run starting and ending on line 12 whose excerpt contains "but the effect was small", and exits with status 1

#### Scenario: Proposition spanning a line break

- **WHEN** a sentence is wrapped across lines 20 and 21 and one proposition holds the whole sentence on a single line
- **THEN** the sentence counts as covered

#### Scenario: Retired proposition is not a candidate

- **WHEN** the only proposition located in the range carries a `retired` field
- **THEN** the script counts zero candidates and reports the passage as uncovered

#### Scenario: Proposition that cannot be located

- **WHEN** a candidate proposition's text does not occur in the normalized range
- **THEN** the script lists that proposition's id as a warning and the surrounding text is still reported as uncovered

##### Example: paraphrased proposition

- **GIVEN** line 8 reads `Most participants preferred the second option.` and the only candidate proposition, with location line 8, holds `Most participants favoured the second option.`
- **WHEN** the coverage check runs on lines 8 through 8
- **THEN** the output lists that proposition's id under warnings as not locatable, reports one uncovered run on line 8 containing `Most participants preferred the second option`, and exits with status 1

#### Scenario: A run of layout commands only

- **WHEN** `\maketitle` stands alone on a line in the range and every other piece of text is covered
- **THEN** the script reports zero uncovered runs and exits with status 0

#### Scenario: Footnote text already covered

- **WHEN** a line holds `\footnote{The effect was small.}` and a proposition covers `The effect was small.`
- **THEN** the script reports zero uncovered runs for that line

#### Scenario: Uncovered footnote text

- **WHEN** a line holds `\footnote{The effect was small.}` and no proposition covers it
- **THEN** the script reports one uncovered run for that line whose excerpt contains "The effect was small"

#### Scenario: A command argument is text

- **WHEN** `\cite{smith2020}` stands alone on a line in the range and no proposition covers it
- **THEN** the script reports one uncovered run for that line

#### Scenario: A formula written in control words is text

- **WHEN** `\alpha \le \beta` stands alone in an `equation` environment and no proposition covers it
- **THEN** the script reports one uncovered run for that line

#### Scenario: An unlisted command is text

- **WHEN** `\mycommand` stands alone on a line in the range and no proposition covers it
- **THEN** the script reports one uncovered run for that line


<!-- @trace
source: fix-coverage-bare-commands
updated: 2026-12-24
code:
  - Sources/PropositionsKit/CoverageCheck.swift
-->

---
### Requirement: Coverage exclusions are a closed set and are reported

The coverage check SHALL exclude exactly these seven kinds of structure and no others: (1) text from an unescaped `%` to the end of its line; (2) `\label{...}`; (3) the sectioning commands `\section`, `\subsection`, `\subsubsection` and `\paragraph`, including starred forms, together with their braced titles; (4) `\begin{...}` and `\end{...}` markers, including an immediately following bracketed optional argument; (5) the full content of `table`, `table*`, `figure` and `figure*` environments; (6) `\addcontentsline` together with its three braced arguments; (7) a step heading of a proof: a line inside a `proof` environment that holds, apart from a comment, only `\emph{...}` or `\textit{...}`, whose text ends in a period or a colon, and which begins a paragraph: the line before it, lines that hold only a comment left out, is empty or holds only the `\begin{proof}` with its optional argument and a `\label{...}`. An `\addcontentsline` with fewer than three braced arguments, or with one that never closes, SHALL NOT be excluded. Text that follows a sectioning title or an `\addcontentsline` on the same line SHALL be checked. Every excluded float SHALL be listed in the output with its environment name and line range, and every excluded step heading as `step heading` with its line and its text.

#### Scenario: Heading followed by prose on the same line

- **WHEN** line 30 reads `\subsubsection{Participants}There were 40 students in this study.` and no proposition covers it
- **THEN** the uncovered run reported for line 30 contains "There were 40 students in this study" and does not contain "Participants"

#### Scenario: Float is excluded and listed

- **WHEN** the range contains a `table` environment on lines 50 through 70
- **THEN** no uncovered run is reported inside lines 50 through 70, and the output lists `table` with lines 50 through 70 as excluded

#### Scenario: Table of contents entry is excluded

- **WHEN** line 40 reads `\addcontentsline{toc}{section}{Proofs}The effect was small.` and no proposition covers it
- **THEN** the uncovered run reported for line 40 contains "The effect was small" and does not contain "Proofs"

#### Scenario: Step heading of a proof

- **WHEN** line 60, after an empty line inside a `proof` environment, reads `\emph{Linearization before normalization.}` and no proposition covers it
- **THEN** no uncovered run is reported for line 60, and the output lists `step heading` with line 60 as excluded

#### Scenario: Emphasis that is not a step heading

- **WHEN** a line holds only `\emph{admissible.}` and the line before it is text, the end of a display or the beginning of another environment, also with a comment line in between, or stands outside a `proof` environment
- **THEN** it is reported as uncovered

---
### Requirement: Coverage normalization is the R1 normalization

The normalization that the coverage check uses SHALL be defined by the same ordered list of rewrite steps as the normalization R1 uses, so that the text produced by the coverage check equals the text produced by R1 for every input.

#### Scenario: Equivalence on every fixture

- **WHEN** both normalizations are applied to each `.tex` file under `tests/fixtures`
- **THEN** the coverage check's normalized text equals R1's normalized text, character for character, for every file

---
### Requirement: Escaped percent signs are literal text in the shared normalization

The shared normalization used by R1 and by the coverage check SHALL treat `%` as the start of a comment only when it is preceded by an even number of backslashes, including zero. A `%` preceded by an odd number of backslashes SHALL be kept as literal text together with the rest of its line.

#### Scenario: Verbatim proposition containing an escaped percent sign

- **WHEN** the source line reads `We computed the 95\% confidence intervals for the mean.` and a proposition holds exactly that text
- **THEN** R1 passes for that proposition

#### Scenario: Comment after a forced line break

- **WHEN** a source line reads `first part \\% a comment` followed by a newline
- **THEN** the normalized text contains `first part` and does not contain `a comment`

#### Scenario: Coverage sees text after an escaped percent sign

- **WHEN** the coverage check runs on a range whose line reads `About 30\% of participants finished early.` and no proposition covers it
- **THEN** the reported uncovered run contains `of participants finished early`

---
### Requirement: Extraction stages outside the ledger and merges only after confirmation

The extraction skill SHALL write model output, identifier assignment and the coverage check to a staging location outside the ledger directory. The skill SHALL insert the staged propositions into a staging copy of the ledger's `main.jsonl` and run the validator on that copy. Only when the validator exits with status 0 on the copy SHALL the skill present the insertion position and the diff, and it SHALL write to the ledger's `main.jsonl` only after explicit user confirmation. When the target range already contains propositions that carry no `retired` field, the skill SHALL stop before extracting and list those propositions.

#### Scenario: User declines the merge

- **WHEN** the staged propositions pass validation and coverage and the user declines at the merge confirmation
- **THEN** the ledger's `main.jsonl` is byte-identical to its state before the skill started

#### Scenario: Target range already extracted

- **WHEN** the requested line range intersects the location of an existing proposition in `main.jsonl`
- **THEN** the skill lists the intersecting propositions with their ids and locations and performs no extraction

---
### Requirement: Extraction is complete only after both gates pass

The extraction skill SHALL report an extraction as complete only when the validator exits with status 0 on the ledger after the merge and the coverage check on the target range either exits with status 0 or reports only runs that the user explicitly accepted during curation. The completion report SHALL list every accepted uncovered run with its line numbers.

#### Scenario: Accepted uncovered run

- **WHEN** the coverage check reports one uncovered run on line 44, the user accepts it during curation, and the validator exits with status 0 on the merged ledger
- **THEN** the skill reports the extraction as complete and the completion report lists the accepted run on line 44

#### Scenario: Validator failure on the staged copy blocks the merge

- **WHEN** the validator exits with status 1 on the staging copy of `main.jsonl` that includes the new propositions
- **THEN** the skill shows the failing rules, does not offer the merge, does not report the extraction as complete, and the ledger's `main.jsonl` is unchanged

---
### Requirement: A revised manuscript is brought up through the revise commands

The `propositions:prop-sync` skill SHALL bring a ledger up to a manuscript revised after the ledger was extracted. It runs, in this order: `propositions revise relocate`; a look at the missing propositions with the ledger validator, so that one the validator still matches after its normalisation is not retired; extraction of the text the coverage check reports as uncovered, by the steps of `propositions:prop-extract`; `propositions revise retire` with the replacements of each missing proposition, or none for a deletion; `propositions revise redirect`; `propositions ledger-order --tex`; the gates (the validator, the coverage check over the revised ranges, `propositions revise check`); and a second reading of the claim types of the new propositions by a reader who does not see them, whose differences the user decides. The commands run through the plugin's launcher, which runs only the pinned binary; when the launcher runs nothing, the skill stops and says that it needs the tool. Every step that writes the ledger is shown as a dry run first and written only after the user confirms it. An ambiguous proposition is placed by the user before any retirement.

The skill is done when the validator passes, the coverage check reports no uncovered text in the revised ranges, `revise check` reports no problem, and every retirement made in the run has a `replaced_by`. The skill reports the counts of each step.

No executable check: the mode is instructions that a model follows; the commands it runs are tested under the capability `revise`.

#### Scenario: A revised manuscript is brought up

- **WHEN** the user asks to re-extract a revised manuscript
- **THEN** the skill runs the revision procedure and ends with the four conditions of done, or says which one is not met

<!-- @trace
source: idd-56-skill-mode
updated: 2026-11-21
code:
  - plugins/propositions/skills/prop-extract/SKILL.md
  - .claude-plugin/marketplace.json
  - plugins/propositions/hooks/cli.lock
  - CLAUDE.md
  - plugins/propositions/.claude-plugin/plugin.json
-->

---
### Requirement: A comment line inside a sentence is left out of its text

The `text` of a proposition SHALL leave out a line of the manuscript that is all comment (the first character after its white space is an unescaped `%`) and stands between two lines of the text, as LaTeX reads it. The rule SHALL be stated in `docs/SCHEMA.md`, field `text`, and the extraction prompt and the extraction skill point to it. R1 of the ledger validator, the coverage check and `propositions revise relocate` SHALL find a text in this form, and a text from before the rule that holds the line.

The rule covers no other comment. A comment at the end of a line of text, and a comment line before the first line of the text or after its last, are not inside this rule.

#### Scenario: A sentence with a comment line in it is extracted

- **WHEN** a sentence stands on two lines of the manuscript with a line that is all comment between them
- **THEN** the `text` of its proposition holds the two lines and not the comment, and the coverage check and R1 find it

#### Scenario: A ledger from before the rule

- **WHEN** the `text` of a proposition holds the comment line
- **THEN** the coverage check counts the sentence as covered, and R1 passes

---
### Requirement: The Swift command and the coverage script answer alike

The coverage check is one command, `propositions validate coverage`, which the skills run as a gate and `propositions:prop-status` runs for its report. It is the port of `check-extraction-coverage.py`. For the same files and the same `--tex`, `--lines`, `--jsonl`, `--main` and `--format` it SHALL print the same bytes on standard output and on standard error, and exit with the same code. `check-extraction-coverage.py` was deleted on 2027-01-01 (issue 328); what is said of the script here is said of its last version. Its answers to the cases of the test are kept under `tests/fixtures/retired-python/`, and the test, which needs no Python, SHALL compare the command with them. The records hold the normalization too, character by character, with the place in the source of each.

These are the differences, and the list is closed:

1. For a line of the ledger that is not JSON, the Swift command says `invalid JSON` and does not add the parser's own words.
2. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift command.
3. A file that is not UTF-8, or that the system refuses, stops the Swift command with one line on standard error, `error: cannot read <file>: <reason>`, and exit code 2. The script stops there with a traceback and exit code 1, which reads as uncovered text.
4. The words of the help and of a message about a wrong argument differ, an option of the Swift command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.
5. A line number in a `location` that does not fit in 64 bits is not read by the Swift command, so that the proposition is no candidate.
6. Each follows the version of Unicode it was built with, for which characters are letters, digits and white space.
7. A file name in a `location` and the name given to `--tex` that differ only in how an accented letter is composed (one character, or a letter and a combining mark) are one file to the Swift command, as they are on a Mac, and two to the script, which does not take the proposition for a candidate.

#### Scenario: A change to the command

- **WHEN** a change alters what the command prints for a recorded case
- **THEN** the test fails

##### Example: the two coverage checks print the same

- **GIVEN** manuscripts with covered text, a dropped clause, a paraphrase, equal distances, floats, step headings, layout commands, comments, line ends of three kinds, a second file, and ranges that are wrong; 150 manuscripts put together at random from pieces of LaTeX; and the manuscripts of `tests/fixtures/_smoke_tests`
- **WHEN** both versions run on each
- **THEN** standard output, standard error (without the words of the JSON parser) and the exit code are the same

##### Example: the normalization of the coverage check in both languages

- **GIVEN** the pieces of LaTeX, 400 texts put together from them, and the fixtures
- **WHEN** both languages normalize each
- **THEN** the text and the place of each of its characters in the source are the same

##### Example: where the two coverage checks differ

- **GIVEN** a ledger whose line 1 is `{oops`, one whose line 1 holds `NaN`, and a manuscript file with the byte `0xe9` alone
- **WHEN** the Swift command runs on each
- **THEN** it says `error: main.jsonl line 1: invalid JSON`, `error: nan.jsonl line 1: invalid JSON` and `error: cannot read latin.tex: 'utf-8' codec can't decode byte 0xe9 in position 1: invalid continuation byte`, prints nothing on standard output, and exits with 2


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
### Requirement: The coverage check reports what it checked

With `--report <file>`, `propositions validate coverage` SHALL write the report of the specification `check-report`, with the lines checked under `mode` and with two rules.

| Rule | Unit | Examined | Nothing to compare | Skipped |
| ---- | ---- | -------- | ------------------ | ------- |
| `coverage:text` | each paragraph of the file: a run of lines that are not blank, cut where the lines checked begin and end, named by its lines | it holds text that is not excluded | all it holds is excluded or is layout | it is outside the lines checked |
| `coverage:propositions` | each row of the ledger, named as in every report | it is a candidate | (none) | it has a `retired` key; its `location` cannot be read, names another file, or is outside the lines checked |

A finding of `coverage:text` is a run of uncovered text, given to each paragraph in which it has text, with severity `error`; one of `coverage:propositions` is a candidate that could not be placed, with severity `warning`. The `scope` of `coverage:text` SHALL name the lines, the kinds of structure left out, and each float and step heading left out, a step heading with its text.

A run that stops with exit code 2 for its input SHALL write a report in which each rule has `not_run` with the reason.

#### Scenario: A range is checked and nothing is uncovered

- **WHEN** the check passes on a range of the manuscript and a report is asked for
- **THEN** the report says which paragraphs were checked and names those outside the range, so that a pass on a part is not read as a pass on the whole

##### Example: the report of a coverage check

- **GIVEN** a file with a section title on line 1, a comment on line 3, a paragraph on lines 5 to 10 with a table on lines 6 to 8, and a paragraph on line 12; and a ledger with one row that covers the first sentence of line 5, one whose text is not there, one at line 12, one with a `retired` key, one of another file and one whose location cannot be read, the last two with the same id
- **WHEN** the check runs on lines 1 to 9 with `--report`
- **THEN** `coverage:text` examined `main.tex:L5-L9`, found nothing to compare in `main.tex:L1` and `main.tex:L3`, and skipped `main.tex:L10` and `main.tex:L12`; `coverage:propositions` examined the first two rows and skipped the other four with their reasons, the last two as `line 5` and `line 6`

##### Example: a report that is not written

- **GIVEN** `--report main.tex`, which is the manuscript
- **WHEN** the check runs
- **THEN** it prints its result, says `error: the report main.tex would be written over a file that the command reads`, exits with 2, and the manuscript is unchanged

---
### Requirement: The Swift command and the identifier script answer alike

`propositions assign-ids <input> [--out <file>]`, which the skills call, is the port of `assign-prop-ids.py`. For the same file and the same arguments it SHALL print the same bytes on standard output and on standard error, write the same file and exit with the same code, except for the new identifiers; with the same clock and the same random numbers these SHALL be the same too. `assign-prop-ids.py` was deleted on 2027-01-01 (issue 328); what is said of the script here is said of its last version. Its answers to the cases of the test are kept under `tests/fixtures/retired-python/`, and the test, which needs no Python, SHALL compare the command with them.

These are the differences, and the list is closed:

1. For a line that is not JSON, the command says `line <n>: invalid JSON` and does not add the parser's own words.
2. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
3. An input that is not UTF-8 or that the system refuses, and an `--out` that cannot be made, stop the command with one line on standard error and exit code 2. The script stops there with a traceback and exit code 1.
4. An `--out` that is a link to nothing is taken for a file that is there. The script writes the file that the link names. When the disk does not take the whole result, the command leaves no `--out`, and the script one that is cut off. The command writes the file beside its place and then gives it its name; on a volume that cannot do that without replacing a file (exFAT, FAT32), it makes the file under its name, and removes it when it is not whole.
5. The words of the help and of a message about a wrong argument differ, an option of the command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.

#### Scenario: A change to the command

- **WHEN** a change alters what the command writes for a recorded case
- **THEN** the test fails

##### Example: the two versions give ids alike

- **GIVEN** staged files with citations of earlier and later lines, comments, line ends of two kinds, letters outside ASCII, numbers in rare forms and keys in any order; empty ones; ones with an id used twice, a citation of nothing, a malformed id and a line that is no object; an output that is there, or is the input; and 100 files put together at random
- **WHEN** both versions run on each
- **THEN** standard output, standard error, the written file and the exit code are the same once the new identifiers are numbered in the order in which they occur

##### Example: the same numbers give the same ids

- **GIVEN** a clock that stands still for 5000 identifiers, goes on and is set back, and a counter that starts near its end
- **WHEN** both versions make identifiers from them
- **THEN** the identifiers are the same, and each is greater than the one before

##### Example: a volume that cannot rename without replacing

- **GIVEN** a system that answers `ENOTSUP` when a file is to get a name that must be free
- **WHEN** the command writes `out.jsonl`, and `there.jsonl`, which is there
- **THEN** the first is made whole, the second is refused and stays as it was, and no other file is left

##### Example: where the two versions of the ids differ

- **GIVEN** an input with the bytes `7b ff`, and an `--out` in a directory that is not there
- **WHEN** the command runs on each
- **THEN** it says `error: cannot read in.jsonl: 'utf-8' codec can't decode byte 0xff in position 1: invalid start byte` and `error: cannot write no/out.jsonl: No such file or directory`, prints nothing on standard output, and exits with 2

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AssignIDs.swift
  - Sources/PropositionsKit/ToolFiles.swift
  - Sources/PropositionsKit/UUIDv7.swift
  - tests/PropositionsKitTests/AssignIDsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->

---
### Requirement: Two commands do the ledger steps of the extraction skill

Two steps of `/propositions:prop-extract` compare staged propositions with the ledger: step 2 looks whether the passage is extracted already, and step 9 writes a copy of the ledger with the new propositions at their place in reading order. The command-line tool SHALL have a command for each, which the skill runs. Until 2027-01-01 the skill ran a Python block for each (issue 328); what the blocks printed and wrote for the cases of the test is kept under `tests/fixtures/retired-python/`:

- `propositions extract range --jsonl <ledger> --tex <file> --lines <start>-<end> [--main <main file>]` prints the id, the location and the first 60 characters of the text of every proposition that is not retired and whose location has a line of the range, or `range is free`. It exits with 0 in both cases, as the block does.
- `propositions extract merge --jsonl <ledger> --new <staged> --out <copy> --tex <file> --line <n> [--main <main file>]` writes the copy and prints `insert before ledger line <n> of <m>`. It never changes the ledger.

`--main` defaults to the file of `--tex`. For the same files the block and the command SHALL print the same bytes and write the same copy. A test SHALL take the blocks out of the skill, run both on the same cases and compare them.

These are the differences, and the list is closed:

1. What ends in a traceback of a block is named by the command in one line on standard error, with exit code 2: a file that is not there or cannot be read, a line of the ledger that is not a JSON object, a `location` or a `text` that is not a string, a proposition in the range without an id, and a line number that is no number.
2. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
3. `range` refuses a range that is not within the file or that runs backwards, and `merge` a line that is not within it.
4. `merge` reads the input tree as the other commands of the package do (`multifile-manuscript-support`): an included file that is not there, or that includes itself, stops it; an `\input` inside `\verb` or a verbatim environment includes nothing; a file that is included twice stands where it is first included; a file that is included four levels down stops it; and the file of `--tex` has to be one of the tree. The block passes over an included file that is missing, and puts the new propositions at the end of the ledger when the file of `--tex` is in no place.
5. `merge` refuses an `--out` that leads to the ledger, the staged file or a file of the manuscript, under whatever name: in other letter case on a volume that ignores it, as a hard link or as a symbolic link. It also refuses an `--out` that is a symbolic link to another file or is no regular file. The block writes over the file in each case. The copy is put in place whole: when the disk does not take it, an `--out` that was there stays as it was.
6. When the last line of the ledger has no line end, the copy has one after it. The block writes none, and puts two propositions on one line when the new ones go to the end.
7. In `merge`, a location that names an included file by a link that leads out of the directory of the main file names no file of the manuscript, as in the other commands of the package, so that the new propositions never go before it. The block follows the link.
8. In `merge`, a U+2028 or another separator of Unicode inside a text of the ledger is text, as JSON Lines has it. The block ends the line there and stops with a traceback.
9. In `merge`, two spellings of an accented letter in the name of a file (one character, or a letter and a combining mark) name one file, as they do on a Mac. To the block they are two, so that it passes over the location.

#### Scenario: A passage was extracted already

- **WHEN** the ledger has a proposition that is not retired with the location `parts/a.tex:L1-L2`, and `extract range` runs with that file and the lines `2-4`
- **THEN** it prints the id, the location and the beginning of the text of that proposition

#### Scenario: New propositions stand between those of two files

- **WHEN** the main file includes `b.tex` in its line 2, and `extract merge` runs with that file and its line 1
- **THEN** the new propositions stand in the copy before the first proposition that begins later in `b.tex` or after line 2 of the main file

##### Example: the block and the command list the same propositions

- **GIVEN** a manuscript of five files, one included by another, and a ledger with locations of each form, a retired proposition, a comment line and a location that is beyond its file
- **WHEN** both run on every range of every file
- **THEN** what they print is the same

##### Example: the block and the command write the same copy

- **GIVEN** the same manuscript and ledger, the ledger in reverse, with other line ends and without a proposition, and two staged propositions
- **WHEN** both run for every line of every file
- **THEN** what they print and the copies are the same

##### Example: where the blocks and the commands differ

- **GIVEN** the lines `5-4`; an `--out` that is the ledger in capital letters, as a hard link or as a symbolic link; a ledger of one proposition without a line end, and new propositions that come after it; a main file that includes `b.tex` in lines 1 and 3, one that names it only inside `\verb`, and one that also includes a file that is not there
- **WHEN** both run
- **THEN** the command says that the range runs backwards, refuses each `--out` and changes no file, writes the new propositions on lines of their own, puts those of `b.tex` after line 1 of the main file, says that `b.tex` is not a file of the manuscript, and names the missing file with the line that includes it

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/ExtractionSteps.swift
  - Sources/PropositionsKit/ToolFiles.swift
  - plugins/propositions/skills/prop-extract/SKILL.md
  - tests/PropositionsKitTests/ExtractionStepsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->

---
### Requirement: The extraction prompt decides the recurring sentence patterns

`plugins/propositions/docs/EXTRACTION-PROMPT.md` SHALL hold, under "Claim types for sentence patterns that recur", a closed table that gives for each of nine patterns of sentences the `claim_type`, the `evidence_class` or that it is left out, what goes into `cites`, and the reason. The patterns are: an unsolved problem or a question; software, code or a formalization; a fact of another work or of common knowledge; a reduction without loss of generality; an object chosen with its reason; an object chosen without one; an earlier result, repeated or used as a reason, or one of another work used as a reason; a fact or an announcement in the abstract or the introduction; and a plain-words account of how something works. The rows SHALL be read from the top, and the first that describes the sentence decides. A sentence that no row describes SHALL be judged by the definitions of `docs/SCHEMA.md`, and one that stays undecided SHALL be listed in the report with both types.

Every `claim_type` and `evidence_class` in the table SHALL be one that a ledger accepts. The skill `propositions:prop-extract` SHALL point to the section and not repeat it, and SHALL use the plugin's copy, for new propositions only, when the ledger's pinned copy lacks the section. In a ledger of the profile `empirical` the conventions of `references/empirical.md` come first. A ledger that exists SHALL NOT be changed because of the table.

#### Scenario: Two extractors take different parts

- **WHEN** two extractors each meet a sentence of a pattern in the table, in different parts of one manuscript
- **THEN** both give it the `claim_type` of its row

##### Example: the table of the recurring patterns

- **GIVEN** the table in `EXTRACTION-PROMPT.md`
- **WHEN** its rows are read
- **THEN** they are 1, 1a, 2, 2a, 3, 3a, 4, 5, 6, 7, 7a, 8, 8a and 9 in this order; the claim types are `claim` (1, 2, 3, 4, 5, 7a, 8, 9), `commentary` (1a, 2a, 3a, 8a), `definition` (6) and `restatement` (7); and a class that only the profile `empirical` accepts is given for that profile only

---
### Requirement: A result of another part is cited after the merge

A proposition that repeats or uses a result whose proposition is not in the ledger yet SHALL be written with its `cites` empty of that result and `cites pending: <label>` in its `notes`. After each merge into the staged copy, `propositions:prop-extract` SHALL have the model look for every live proposition with that note, add the id of the proposition that states the result when it is there, take the note out, and run the validator on the copy again before the diff is shown. A result that comes later SHALL NOT be cited by a sentence that only announces it, and SHALL be cited by one that uses it as a reason, so that the check of the citation order shows it. Every proposition that was in the ledger before and is changed so SHALL be shown to the user before the ledger is written, with every key that changed, whatever the length of the diff. The report SHALL name the citations that are still pending, and after the last part none may be left.

No executable check: these are instructions that a model follows; the validator judges the citations by R2 and R3.

#### Scenario: The part with the result is merged

- **WHEN** the ledger holds a proposition with the note `cites pending: lem:two`, and the part that states `lem:two`, which comes earlier, is merged
- **THEN** the staged copy cites the proposition of `lem:two`, the note is gone, and the user is shown both changes before confirming
