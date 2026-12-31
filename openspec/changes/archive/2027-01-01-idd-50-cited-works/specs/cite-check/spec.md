## MODIFIED Requirements

### Requirement: Every entry and every citation is listed

`cite-check list --tex <main file>` SHALL read every file of the main file's input tree and the bibliography by the rules of the citations audit in the capability `manuscript-audit`, with the same code. It SHALL print each entry of the bibliography once, with its file, its line, its key and its text as it is written, and each key of each citation command with its file, its line, the command and its optional arguments as written, in the reading order of the manuscript. `\nocite` lists a work and says nothing about it, so it is no citation to check, but an entry it names is cited. After these come the keys that are cited and not listed, each at its first place, and the entries that are listed and not cited.

With `--records` it SHALL print instead one record for each entry and each citation, with what the manuscript gives filled in and the judgments empty. Among what the manuscript gives is the wording that a judgment is made for: `entry_sha256`, the SHA-256 of the entry as it is listed, and `paragraph_sha256`, that of the paragraph with the citation, from one blank line of the file to the next, with comments left out. In both each run of white space is one space, so a line that moved, a new line end and a comment change neither value.

What the manuscript holds and the command does not read, or cannot tell that it has read, SHALL be named with its place, each in a line on standard error that begins `[warn] not read:`:

- a file: the forms of `\input` and `\include` and the other commands that the specification `placeholders` lists as not read, a remote bibliography, `\nobibliography`, `\defaultbibliography`, a command `\bibliography<name>` (package `multibib`) that names a file, and a command that declares a bibliography and names none;
- a citation command that is used and has no key that can be read, and a `\bibitem` without one;
- a citation command in the definition of a macro whose uses are not listed. The uses are listed when the name of the macro is that of a citation command and the only key in its definition is the parameter that stands in the first `{…}` of a use;
- a citation command, a `\bibitem` or a command that declares a bibliography which the audit leaves out and the reading of the specification `placeholders`, which leaves out only what is surely a comment or printed as it is written, does not;
- a second entry with the key of a `\bibitem`, because LaTeX prints both;
- the manuscript, when it has no entry and no citation and nothing else is named.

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

### Requirement: The records of a check are checked

`cite-check check --tex <main file> --records <file> [--fulltext <directory>] [--all]` SHALL read the records, one JSON object on a line, in the format of `plugins/cite-check/docs/RECORDS.md`, and compare them with the manuscript and with the full texts. It writes no file and reaches no network. It SHALL print one line for each problem, with its code and, for a record, the line in the record file:

- `C1`: the line is no record, the record has another shape, or an object in it has a key twice. Such a record does not count.
- `C2`: the manuscript has no such entry, or no citation of that key at that file and line with those optional arguments.
- `C3`: an entry has no record, or a citation has none. Two citations of one work on one line with the same optional arguments need two records whose claims differ, white space apart; records of one claim count once. A citation can have more records than one.
- `C4`: a judgment names no full text, one that cannot be read as text, one without letters, the copy that `cite-check pages` prints, or a file of records; or the passage it quotes, which `supported`, `partly supported` and `wrong place` have to do and any verdict may do, is not in the text, or not on the page the record names.
- `C5`: a judgment lacks what it has to give.
- `C6`: something of the manuscript was not read: what `list` names as not read.
- `C7`: the record of an entry has no `entry_sha256`, or that of a citation no `paragraph_sha256`, or the value is not that of the manuscript as it is now. So the record is about an unknown wording, or about another one than the manuscript has. It still counts as the record of its entry or citation.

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
| the last page in the entry `Right2001` | a `C7` for that entry |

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
