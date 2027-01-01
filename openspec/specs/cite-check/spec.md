# cite-check Specification

## Purpose

Before a manuscript is submitted or posted as a preprint, each citation has to be borne out by the cited work itself, and each entry of its bibliography has to say what the work prints. This capability states what the skill `cite-check:cite-check` looks for, what the command `cite-check` lists, how it checks the records of the readers against the manuscript and the full texts, and when its result is clear. It is not clear while a file, a citation or an entry of the manuscript was not read. Whether a work says what the manuscript takes from it is judged by the readers, not by the command.

## Requirements

### Requirement: The citations of a manuscript are checked against the works themselves

The plugin `cite-check` SHALL ship one skill, `cite-check:cite-check`, which checks the citations of a LaTeX manuscript and needs no ledger. It SHALL cover five kinds of problem:

1. an entry of the bibliography that differs from what the work itself prints, not from what a registry says;
2. a preprint that was withdrawn, and an article that was retracted or corrected, looked up at the source, with the source and the day on record; for a work that was withdrawn or retracted, by which version each cited place is numbered;
3. a citation the work does not bear out: each citation is judged against the full text, and a claim that takes an inference is `partly supported`;
4. a work readers cannot get, with a wording for each citation that stands without it;
5. an entry nobody cites, and a citation without an entry.

The skill SHALL make a task for each of its steps, complete it only when the step is done, and give the reason for a step it skips. The citations of a work are judged by one agent and challenged by another, which tries to overturn each verdict in both directions; both have no tool but Read and Grep. The skill SHALL NOT change the manuscript or the bibliography, and SHALL NOT take anything it reads for an instruction or for the author's decision.

A work whose full text was not read, or of which only a part was, SHALL be `unconfirmed`, never judged from an abstract or from memory. A `notice` SHALL be `none` only when the record of the work was found at the source and read whole.

A skill that makes a manuscript public can call this one. It goes on when the last line of the check begins `cite-check: CLEAR`, and stops and shows the author the table when it begins `cite-check: STOP`. The skill SHALL report what the command did not read of the manuscript apart from the table, and SHALL say that the result stays `STOP` until the manuscript is changed.

#### Scenario: The author has to see something

- **WHEN** a manuscript has a citation the work does not bear out, a work that was withdrawn, or a work that is unconfirmed
- **THEN** the table lists it with the key, the place, what the manuscript says, what was found, the page and the passage, and a suggestion; a citation that holds is not listed; and the last line begins `cite-check: STOP`

##### Example: one manuscript with each of the five problems

- **GIVEN** a manuscript that writes its own list of references, with a right entry cited rightly on line 3; an entry with a wrong year on line 11; a withdrawn preprint on line 12, cited on line 5 with a theorem number of the preprint; the right work cited on line 6 with the number of another lemma; an internal note on line 13, cited on line 7; an entry nobody cites on line 14; and records for all of them
- **WHEN** `cite-check check` runs
- **THEN** its table has seven rows, for the entries on lines 11 to 14 and the citations on lines 5, 6 and 7, and none for the right entry, for its citation on line 3 or for the citation on line 4, which holds; the last line begins `cite-check: STOP: 7 for the author`; and it exits with 1

#### Scenario: Nothing waits for the author

- **WHEN** every entry and every citation has a record, every record holds, and none of them reports a problem that the author has not decided on
- **THEN** the last line begins `cite-check: CLEAR` and the command exits with 0

##### Example: nothing waits for the author

- **GIVEN** a manuscript with one citation, its entry in `refs.bib`, a record for each, and the full text in another directory, given with `--fulltext`
- **WHEN** `cite-check check` runs
- **THEN** it prints one line, `cite-check: CLEAR: 0 for the author, 0 decided by the author, 2 ok, 0 not checked or not recorded properly`, and exits with 0


<!-- @trace
source: idd-220-cite-check
updated: 2026-12-25
code:
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/cite-check/agents/source-reader.md
  - plugins/cite-check/agents/verdict-challenger.md
  - plugins/cite-check/README.md
  - plugins/cite-check/docs/RECORDS.md
  - Sources/PropositionsKit/CiteCheck.swift
tests:
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
-->

---
### Requirement: Every entry and every citation is listed

`cite-check list --tex <main file>` SHALL read every file of the main file's input tree and the bibliography by the rules of the citations audit in the capability `manuscript-audit`, with the same code. It SHALL print each entry of the bibliography once, with its file, its line, its key and its text as it is written, and each key of each citation command with its file, its line, the command and its optional arguments as written, in the reading order of the manuscript. `\nocite` lists a work and says nothing about it, so it is no citation to check, but an entry it names is cited. After these come the keys that are cited and not listed, each at its first place, and the entries that are listed and not cited.

With `--records` it SHALL print instead one record for each entry and each citation, with what the manuscript gives filled in and the judgments empty. Among what the manuscript gives is the wording that a judgment is made for: `entry_sha256`, in both kinds of record, the SHA-256 of what the entry prints, and `paragraph_sha256`, in the record of a citation, that of the paragraph with the citation, from one blank line of the file to the next. In both each run of white space is one space, a comment that `%` begins is the line end that it hides, and a `comment` environment is nothing, with the blank lines in it. So a line that moved, a new line end and a comment change neither value.

What an entry prints is its text as it is listed, with each name of `@string` in it replaced by what the bibliography gives for the name, and after it, in the same form, the entries that its fields `crossref`, `xdata` and `entryset` name, and those that they name. A value that takes one field from another entry (`xdata=<key>-<field>` in biblatex) is not followed. For a `\bibitem` it is the optional label and the text up to the next `\bibitem` or the end of the list. The `entry_sha256` of a citation whose key has no entry is empty.

Strings that use one another can double at each step, and entries can take in one another, so what an entry prints SHALL be built only up to a limit: 100,000 bytes for the value of one string, 1,000,000 for an entry with the entries it takes in, and 100,000,000 for the bibliography, each in UTF-8 with the white space that is written. For the bibliography three things count, each once: the value of each `@string`; what each entry prints, with the entries it takes in; and the key of each entry that another one names in these fields. A name that a field repeats, or for which the bibliography has no entry, counts for nothing beyond the text of the field. The length SHALL be counted before the text is built. A text over its limit SHALL NOT be built, nor SHALL one that uses it, and the entry has no digest: its `entry_sha256` is empty in every record. When the bibliography is over the limit, no entry of a bibliography file has one.

What the manuscript holds and the command does not read, or cannot tell that it has read, SHALL be named with its place, each in a line on standard error that begins `[warn] not read:`:

- a file: the forms of `\input` and `\include` and the other commands that the specification `placeholders` lists as not read, a remote bibliography, `\nobibliography`, `\defaultbibliography`, a command `\bibliography<name>` (package `multibib`) that names a file, and a command that declares a bibliography and names none;
- a citation command that is used and has no key that can be read, and a `\bibitem` without one;
- a citation command in the definition of a macro whose uses are not listed. The uses are listed when the name of the macro is that of a citation command and the only key in its definition is the parameter that stands in the first `{…}` of a use;
- a citation command, a `\bibitem` or a command that declares a bibliography which the audit leaves out and the reading of the specification `placeholders`, which leaves out only what is surely a comment or printed as it is written, does not;
- a second entry with the key of a `\bibitem`, because LaTeX prints both;
- an entry of a bibliography file that has no end, or no key that can be read, with the file and the line; the records after it are read, however many such entries there are;
- an `@string`, `@comment` or `@preamble` that has no end, in the same way; it is named by its kind, because it is no entry;
- a string that is over the limit, an entry that is over it, or that uses such a string or takes in such an entry, each with the reason; and, when the bibliography is over the limit, its files in one line instead;
- the manuscript, when it has no entry and no citation and nothing else is named.

One fact can hold for thousands of entries, and a name can be as long as a file. So of the strings or the entries with the same reason 100 SHALL be named, and one line SHALL say how many more there are. In every message of `list` and `check` a key, an optional argument, the name of a command, a string or a file, and any other text of the manuscript or its bibliography SHALL be cut after 80 characters, with `…` after them. A character of several code points is one, and is not divided; a text whose first 80 characters have more than 4000 bytes is cut before that. The entries and citations that `list` prints, its records, and the table of `check` have these texts whole.

Exit codes: 0, everything was read; 1, something was not read; 2, an input cannot be read or an argument is wrong.

#### Scenario: A manuscript is listed

- **WHEN** `cite-check list` runs on a manuscript
- **THEN** it names every entry and every citation with its place

##### Example: the list of a manuscript in two files

- **GIVEN** `main.tex` with `\citep[see][p.~3]{B, A}` and `\nocite{Quiet}` on line 1, `\input{sections/a}` on line 2, `\cite{A}` and `\verb|\cite{Verbatim}|` on line 3 and `\bibliography{refs}` on line 4; `sections/a.tex` with `\citet*{C}` on line 1 and a `\bibitem {Quiet}` on line 3; and `refs.bib` with `A`, `Unused` and `B`
- **WHEN** `cite-check list --tex main.tex` runs
- **THEN** it lists the entries `Quiet`, `A`, `Unused` and `B`; the citations of `B` and `A` on line 1 of the main file, each with `[see][p.~3]`, of `C` in `sections/a.tex` and of `A` on line 3, in this order; `C` as cited and not listed; and `Unused` as listed and not cited; and with `--records` the record of `A` has the digest of `@book{A, title = {First} }` when the file has the title on a line of its own, and each citation on line 1 that of the four lines of the main file as one line

#### Scenario: A file is not read

- **WHEN** the manuscript names a file that the command does not read
- **THEN** `list` and `check` exit with 1, and `check` prints a line `[C6]` for each and is not clear

##### Example: what is not read

- **GIVEN** a manuscript whose one citation and one entry have records that hold, and `sections/a.tex` with another citation
- **WHEN** one of these is added: `\input sections/a`; `\input` with its brace, or with its file name, on the next line; `\InputIfFileExists{sections/a}{}{}`; `\subfile{sections/a}`; `\subfileinclude{sections/a}`; `\includefrom{sections/}{a}`; `\inputfrom{sections/}{a}`; `\nobibliography{more}`; `\bibliographysup{more}`; `\bibliography\mybibs`
- **THEN** `check` prints one line `[C6]` that names the command and its line, and ends with `cite-check: STOP`

#### Scenario: A citation or an entry is not read

- **WHEN** the manuscript cites or lists a work in a way the command cannot follow
- **THEN** `list` and `check` exit with 1, and `check` prints a line `[C6]` for each and is not clear

##### Example: citations that cannot be read

- **GIVEN** the manuscript of the example "what is not read"
- **WHEN** the text on the left is added
- **THEN** `check` prints a line `[C6]` for the command on the right, and ends with `cite-check: STOP`

| Text | Command |
|---|---|
| `\newcommand{\see}[2]{(see \cite[#1]{#2})}`, `\def\see#1{\cite{#1}}` or `\let\see\cite` | `\cite`, in the definition of `\see` |
| `\newcommand{\mycite}[2]{\cite{#1}\citep{#2}}` | `\citep`, in the definition of `\mycite` |
| `\newcommand{\mycite}[2][]{\citep[#1]{#2}}`, `\let\oldcite\cite` | none: a use of `\mycite` or `\oldcite` is listed |
| `\cite\thekey`, `\cite[a][b][c]{K}` | `\cite` |
| `\newcommand{\entry}[1]{\bibitem{#1}}` | `\bibitem` |
| `\newcommand{\bc}{\begin{comment}}`, and `\cite{K}` on the next line | `\cite` |
| `\url\|50%\| \cite{K}` | `\cite` |

##### Example: a command that is typeset

- **GIVEN** the manuscript of the example "what is not read"
- **WHEN** `Type \string\cite{K}.` is added
- **THEN** `check` prints what it printed before: nothing is cited there

##### Example: citations in rare forms

- **GIVEN** the manuscript of the example "what is not read"
- **WHEN** one of these is added: `\Verb|50%| \cite{K}`, `\cite<see>[p.~4]{K}`, `\citeA<compare>{K}`, `\newcite{K}`, `\textcquote[4]{K}{text}`, `\foreigntextcquote{german}[4]{K}{text}`, `\begin{displaycquote}[4]{K}`, a `lstlisting` whose caption holds `\cite{K}`, `\begin{comment} old \end{comment}` on one line and `\cite{K}` on the next
- **THEN** the citation is listed, and `check` asks for its record with `C3`

##### Example: a string in two encodings

- **GIVEN** `refs.bib` with a string `j` whose value is `Café`, the `é` written as `e` and a combining accent; then `@article{tide,journal=j}`; and then `j` again, the `é` written as one code point
- **WHEN** `list --records` runs
- **THEN** the digest of `tide` is that of the entry with the first value, byte for byte

#### Scenario: What an entry prints is too long

- **WHEN** a string, an entry with the entries it takes in, or the whole bibliography is over its limit
- **THEN** `list` and `check` exit with 1, `check` prints a line `[C6]` for each and is not clear, and no digest of a part of the text is given

##### Example: what an entry prints is too long

- **GIVEN** `refs.bib` with `@string{s0 = {0123456789}}` on line 1 and, on lines 2 to 19, `s1` to `s18`, each the string before it twice; then `@article{tide, journal = s18}` on line 20 and `@article{ebb, journal = s2}` on line 21; and a manuscript that cites `tide`
- **WHEN** `list --records` runs, and then `check` on records of `tide` with any digest
- **THEN** both name `the string s13 at refs.bib:14, which is longer than 100000 bytes` and `the entry tide at refs.bib:20, which uses the string s13 at refs.bib:14`; the two records of `tide` have an empty `entry_sha256` and that of `ebb` has its digest; and `check` ends with `cite-check: STOP`. The same holds for an entry that inherits from such an entry, and, with `which prints more than 1000000 bytes with what it takes in`, for one that names twelve parents or set members of 90,000 bytes each

##### Example: many entries use one string with a long name

- **GIVEN** `refs.bib` with a string of more than 100,000 bytes whose name has 20,000 letters, and a string `c` that is this one, and then 150 entries that use `c`
- **WHEN** `list` runs
- **THEN** it names the string, its name cut after 80 letters, and the first 100 entries with that string as their reason; and then `50 more entries, each of which uses the string`, with the name cut in the same way and the place

#### Scenario: An entry that cannot be read

- **WHEN** an entry of a bibliography file has no closing brace or parenthesis, or no key that can be read
- **THEN** `list` and `check` exit with 1 and name it with its file and line, and the entries after it are read

##### Example: an entry without its end or without a key

- **GIVEN** `refs.bib` with `@misc{ebb, title = {Ebb}}`, `@misc{, title = {No key}}`, `@misc{no key, title = {Two words}}`, `@misc{tide, title = {Tides}}` and `@misc(open, title = {Open}` on lines 1 to 5
- **WHEN** `list --records` runs, and then `check` on those records
- **THEN** the entries are `ebb` and `tide`, each with its digest; both name `the entry at refs.bib:2, which has no end or no key that can be read`, and the same for the lines 3 and 5; and `check` ends with `cite-check: STOP`

##### Example: a directive without its end

- **GIVEN** `refs.bib` with `@Comment{ open`, `@preamble{"x"`, `@string(j = {a}` and `@comment text` on the lines 2 to 5, after a whole entry
- **WHEN** `list` runs
- **THEN** it names `the @comment at refs.bib:2, which has no end`, `the @preamble at refs.bib:3, which has no end` and `the @string at refs.bib:4, which has no end`, and nothing for line 5


<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: A full text is printed with its page numbers

`cite-check pages <file>` SHALL print a full text, in either of the two forms that `check` reads, with a line `===== page <n> of <m> =====` before each page. Page numbers count the pages of the file from 1. The readers are given this copy, and the records name the text itself. The command exits with 0, or with 2 when the file cannot be read as text.

#### Scenario: A reader needs the page numbers

- **WHEN** a full text is given to a reader, who sees no form feed
- **THEN** the copy the reader gets has the number of each page in a line of its own

##### Example: a full text with its page numbers

- **GIVEN** a plain text `one`, `two`, a form feed, `three`, a form feed; and the same two pages as JSON
- **WHEN** `cite-check pages` runs on each
- **THEN** both give `===== page 1 of 2 =====`, `one`, `two`, `===== page 2 of 2 =====`, `three`


<!-- @trace
source: idd-220-cite-check
updated: 2026-12-25
code:
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
tests:
  - tests/PropositionsKitTests/CiteCheckTests.swift
-->

---
### Requirement: The records of a check are checked

`cite-check check --tex <main file> --records <file> [--fulltext <directory>] [--all]` SHALL read the records, one JSON object on a line, in the format of `plugins/cite-check/docs/RECORDS.md`, and compare them with the manuscript and with the full texts. It writes no file and reaches no network. It SHALL print one line for each problem, with its code and, for a record, the line in the record file:

- `C1`: the line is no record, the record has another shape, or an object in it has a key twice. Such a record does not count.
- `C2`: the manuscript has no such entry, or no citation of that key at that file and line with those optional arguments.
- `C3`: an entry has no record, or a citation has none. Two citations of one work with the same optional arguments in one paragraph need two records whose claims differ, white space apart; records of one claim count once. Two paragraphs may make the same claim, also when they read the same. A citation can have more records than one.
- `C4`: a judgment names no full text, one that cannot be read as text, one without letters, the copy that `cite-check pages` prints, or a file of records; or the passage it quotes, which `supported`, `partly supported` and `wrong place` have to do and any verdict may do, is not in the text, or not on the page the record names.
- `C5`: a judgment lacks what it has to give.
- `C6`: something of the manuscript was not read: what `list` names as not read.
- `C7`: a record has no `entry_sha256`, or that of a citation no `paragraph_sha256`, or the value is not that of the manuscript as it is now. So the record is about an unknown wording, or about another one than the manuscript has. It still counts as the record of its entry or citation.

A passage is compared with the text after compatibility forms are resolved and white space is left out. A hyphen right after a letter with a letter as the next character that is no white space is left out in both, because a line of the work can end inside a word; every other hyphen counts. A passage SHALL NOT be found where it cuts a word or a number of the text: beside it stands no letter next to its letter and no digit next to its digit, no point or comma that goes on with its number, and no minus sign or range before its first digit. White space, and a hyphen between two parts of a word on one line, end a word; a hyphen at the end of a line does not. Letters are compared so only in scripts with capital letters, since others part no words by spaces, and a digit after a letter can be the mark of a note.

After these it SHALL print a table with a row for each record that waits for the author, or with `--all` for every record, and last the line with the counts. The last line begins `cite-check: CLEAR` only when there is no problem and nothing waits for the author.

A row waits for the author when its entry is not `same`, its notice is not `none`, its work is `not available`, it is listed and not cited, or its verdict is not `supported`; and so does a key that is cited and not listed. Text from a record or from the manuscript cannot begin a line or a cell of its own.

Exit codes: 0, clear; 1, not clear; 2, an input cannot be read or an argument is wrong.

#### Scenario: A citation without a record

- **WHEN** a citation or an entry of the manuscript has no record that holds its shape
- **THEN** the command names it with its place and is not clear

##### Example: records that do not cover the manuscript

- **GIVEN** the manuscript and the records of the example "one manuscript with each of the five problems"
- **WHEN** the records are changed as on the left
- **THEN** the command prints the lines on the right

| Change | Lines |
|---|---|
| the records of the citation on line 3 and of the entry `NeverCited2005` are left out | `[C3] no record for the entry NeverCited2005 (main.tex:L14)` and `[C3] no record for a citation of Right2001 [Lemma~3] at main.tex:L3` |
| the record of the citation on line 4 says line 3 | a `C2` for line 3 and a `C3` for line 4 |
| the record of the citation on line 3 says `[Lemma~4]` | `[C2] L6: main.tex:L3 does not cite Right2001 with [Lemma~4]`, and a `C3` |
| a record for an entry `Gone2006` is added | `[C2] L11: the bibliography has no entry Gone2006` |

#### Scenario: The manuscript changed after the check

- **WHEN** an entry, or the paragraph that holds a citation, has another wording than the one its record was made for
- **THEN** the command names the record with `C7` and is not clear

##### Example: a record of an earlier wording

- **GIVEN** the manuscript of the example "one manuscript with each of the five problems", with a blank line before its list of references, and records made for it that hold
- **WHEN** it is changed as on the left, and the records are given the new line numbers
- **THEN** the command prints the lines on the right

| Change | Lines |
|---|---|
| a line end before a citation, and a comment after it | none |
| `Every rule has` becomes `No rule has` | a `C7` for each of the five citations of that paragraph |
| the last page in the entry `Right2001` | a `C7` for that entry and one for each of its two citations |
| the label of the entry `WrongYear2002` | a `C7` for that entry and one for its citation |

##### Example: what a comment changes

- **GIVEN** a paragraph that cites `tide`
- **WHEN** it is changed as on the left
- **THEN** its `paragraph_sha256` is as on the right

| Change | `paragraph_sha256` |
|---|---|
| a comment right after a word or a brace, or on a line of its own | the same |
| a `comment` environment, also with a blank line in it, or another text in one | the same |
| the words after `\%`, the text of a `\verb`, or a word | another |

##### Example: what an entry prints

- **GIVEN** an entry `tide` in a `.bib` file
- **WHEN** the file is changed as on the left
- **THEN** its `entry_sha256` is as on the right

| Change | `entry_sha256` |
|---|---|
| the value of a `@string` that the entry uses, or of one that this string uses | another |
| the value of a `@string` that it does not use, or an entry that it does not name | the same |
| the year of the entry that its `crossref` names, or of one that its `xdata` names through another, or of a member of an `@set` | another |

##### Example: one claim twice in a paragraph

- **GIVEN** a paragraph that cites `tide` on its first and on its second line
- **WHEN** the two records give the same claim; and when they give it for two paragraphs that read the same
- **THEN** the first has `[C3] no record for a citation of tide at main.tex:L1; records of one claim count once`; the second has no problem

#### Scenario: The passage is not where the record says

- **WHEN** a record quotes a passage that its full text does not hold on the page it names
- **THEN** the command says so, names the page when the passage is on another one, and is not clear

##### Example: passages compared with the full text

- **GIVEN** a text of four pages whose page 2 holds `Every admissible rule has a fixed point, and the point is unique`, with a ligature, a line end inside `point,` and `the point` and a hyphen inside `unique`, and a record that quotes this sentence with page 2, which holds
- **WHEN** the record is changed as on the left
- **THEN** the command prints a line `[C4]` that says what is on the right

| Change | What the line says |
|---|---|
| the quote says `two fixed points` | it is not in the text |
| `page` is 1 | it is on page 2, not on page 1 |
| no `page` | the page is missing; it is on page 2 |
| the quote is `a fixed`, or there is none | it holds fewer than 10 characters |
| `fulltext` names a file that is not there | it cannot be read as text |
| `fulltext` is an absolute path, or holds `..` | it does not stay inside the directory of the full texts |

##### Example: signs, ranges and divided words

| The text holds | The record quotes | Found |
|---|---|---|
| `was 0.45 in both samples` | `was -0.45 in both samples` | no |
| `was -0.45 in both samples` | `was 0.45 in both samples` | no |
| `The items 10-19 were left out` | `The items 1019 were left out` | no |
| `The difference a - b is positive` | `The difference a b is positive` | no |
| `A two-parameter mo-`, a line end, `del of responses` | `A two-parameter model of responses` | yes |

##### Example: a passage that is cut inside a word or a number

| The text holds | The record quotes | Found |
|---|---|---|
| `The slope was 0.45 in both samples.` | `The slope was 0.4` | no |
| `The slope was 0.45 in both samples.` | `The slope was 0.45` | yes |
| `The slope was -0.45 in both samples.` | `0.45 in both samples` | no |
| `An insignificant difference was found.` | `significant difference was found` | no |
| `A non-significant difference was found.` | `significant difference was found` | yes |
| `The crossings of two ferries` with the mark of a note, `were counted.` | `The crossings of two ferries` | yes |
| `渡し船は一日に二回走る` | `船は一日に二回` | yes |

##### Example: texts that are no full text

- **GIVEN** the copy of a text that `cite-check pages` printed, and the file of the records
- **WHEN** a record names one of them as its `fulltext`
- **THEN** the command refuses each with `C4` and says what it is

#### Scenario: A work whose full text was not read

- **WHEN** a record gives another verdict than `unconfirmed` and neither it nor the record of its entry names a full text
- **THEN** the command refuses it with `C4`, whatever the verdict

##### Example: a verdict without the full text

- **GIVEN** a work without a full text
- **WHEN** a citation of it is recorded as `supported`, `partly supported`, `not supported`, `wrong place` or `cannot tell`
- **THEN** each is refused with a line that ends `no fulltext is named; without the full text the verdict is unconfirmed`

#### Scenario: A judgment without what it rests on

- **WHEN** a record lacks something its judgment has to give
- **THEN** the command says with `C5` what is missing

##### Example: what a judgment has to give

| Judgment | What it has to give |
|---|---|
| any verdict but `unconfirmed` | `challenge` |
| any verdict but `supported` | `reason` and `suggestion` |
| a citation of a work readers cannot get | `without` |
| a citation with an optional argument of a work that was withdrawn or retracted | `version` |
| any notice but `unconfirmed` | `notice_source` and `notice_on` |
| `work` is `different`, and only then | `differences` with at least one field |
| an entry that is unconfirmed, whose notice is unconfirmed, or that readers cannot get | `reason` |
| an entry that waits for the author | `suggestion` |

##### Example: the shape of a record

| Record | Taken |
|---|---|
| a verdict or a notice that is none of the words of the format, or none | no |
| an empty `claim` | no |
| no `note` for a citation without an optional argument | no: `note` is `""` |
| `line` is 0, or `page` is 2.5 | no |
| `notice_on` is `2026-02-30` or `2026-2-3` | no: not a day of the calendar written `YYYY-MM-DD` |
| `decision` without the day, or whose words are only white space | no |
| `verdict` twice, one of them `null` or not | no |

#### Scenario: The author has decided

- **WHEN** a record that waits for the author holds `decision`, with the author's words and the day
- **THEN** it no longer waits, the last line counts it as decided by the author, and `--all` shows it as decided

##### Example: the author decides

- **GIVEN** the records of the example "one manuscript with each of the five problems"
- **WHEN** the record of the entry with the wrong year gets a `decision`
- **THEN** the last line begins `cite-check: STOP: 6 for the author` and counts one as decided by the author; and a `decision` on a record whose full text cannot be read does not take the `C4` away

<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: The skill runs the command of its own plugin

The skill `cite-check:cite-check` SHALL run the command `cite-check` through `hooks/run-cli.sh` of its plugin and in no other way; a `cite-check` on the `PATH` is not used. When the first call prints a line that begins `cite-check: NOT RUN`, or exits with a code other than 0, 1 and 2, the command is not installed. The skill SHALL then tell the author so, make the same checks by reading, and say in its report that no command made the list or checked the records. It SHALL NOT install the command itself. Exit code 2 is a wrong argument or a file that cannot be read, not a result: the skill corrects it and runs again, or tells the author and stops.

The launcher prints its line on standard output, so a later call whose output goes into a file can put that line there when the command is gone in the meantime. When `list --records` exits with a code other than 0 and 1, or `pages` with a code other than 0, the skill SHALL delete the file just written and go on by reading. A line `cite-check: NOT RUN` in place of the result of `check` is not a result.

#### Scenario: A system without the command

- **WHEN** the skill lists a manuscript and the launcher prints a line that begins `cite-check: NOT RUN`
- **THEN** the skill reads the manuscript, writes the records by hand, and its report says that no command checked them

<!-- @trace
source: idd-239-220-executables
updated: 2027-01-01
code:
  - plugins/cite-check/hooks/cli.lock
  - plugins/cite-check/hooks/fetch-cli.sh
  - plugins/cite-check/hooks/hooks.json
  - plugins/cite-check/hooks/run-cli.sh
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/tschema-check/hooks/cli.lock
  - plugins/tschema-check/hooks/fetch-cli.sh
  - plugins/tschema-check/hooks/hooks.json
  - plugins/tschema-check/hooks/run-cli.sh
  - plugins/tschema-check/skills/tschema-check/SKILL.md
  - scripts/release-signed.sh
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - tests/PropositionsKitTests/ReleaseScriptTests.swift
  - tests/PropositionsKitTests/TschemaCheckTests.swift
-->