# citation-order Specification

## Purpose

The citation-order check reports every citation that points to a proposition later in reading order, and is the first check of the repository's Swift package.

## Requirements

### Requirement: A Swift package holds the command-line tools

The repository SHALL have one Swift package at its root that declares a library `PropositionsKit`, an executable `propositions`, an executable `tschema-check`, an executable `cite-check` and a test target that uses Swift Testing, kept in `tests/PropositionsKitTests/` (the manifest spells out that path, because the repository already has a lower-case `tests/` directory). New mechanical checks are written in this package. The package is not inside a plugin directory and does not ship with a plugin. What each executable prints and the exit code it uses, the reading of its arguments included, SHALL be decided in `PropositionsKit`, so that it can be tested without starting a process; the executables only print the result and exit.

The `tschema-check` executable SHALL make the checks of the specification `tschema-check` on the files given by `--records` and `--document`, both required. With `--version` alone it prints the version, and with `--help` or `-h` alone its help, on standard output, and exits with 0. With an argument it does not know, with `--version`, `--help` or `-h` beside another argument, or with one of the two files missing, it prints nothing on standard output, says what is wrong on standard error and exits with 2.

The `cite-check` executable SHALL have the subcommands `list`, `pages` and `check` of the specification `cite-check`.

#### Scenario: The package builds

- **WHEN** `swift build` runs at the repository root
- **THEN** it produces the executables `propositions`, `tschema-check` and `cite-check`

##### Example: the arguments of tschema-check

| Arguments | Standard output | Exit code |
|---|---|---|
| `--version` | the version of the package | 0 |
| `--help` | the help, which names `--records` | 0 |
| `-h` | the help, which names `--records` | 0 |
| none | nothing | 2 |
| `notes.md` | nothing | 2 |
| `--version --bogus` | nothing | 2 |
| `-h --version` | nothing | 2 |
| `--records a --document b --version` | nothing | 2 |
| `--records tschema.jsonl` | nothing | 2 |


<!-- @trace
source: idd-220-cite-check
updated: 2026-12-25
code:
  - Package.swift
  - Sources/cite-check/main.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
tests:
  - tests/PropositionsKitTests/CiteCheckTests.swift
-->

---
### Requirement: Reading order comes from each proposition's location and the input tree

The check SHALL take a proposition's position from the first line of its `location`, never from its line in the ledger. For a manuscript of several files, the text of an included file SHALL come after the line that includes it and before the next line of the including file, at every level of nesting; when one line holds several includes, the files they name come in the order the includes are written; a file included more than once counts where it is first included.

What the check agrees with is the command that writes `location` (`propositions locations`): a line number in a ledger is the number that tool counted, and a file name is the name it wrote. A `location` that writes no file is in the main file, and so is one that writes `main.tex`. No other name means the main file: the main file's own name, when it is not `main.tex`, is a name that tool neither writes nor reads, and the check reports a location that writes it as naming a file the tree does not hold. `main.tex` means the main file whatever the main file is called, because that tool writes this prefix for every proposition of the main file; an included file that is itself called `main.tex`, beside a main file of another name, can therefore not be named by a location (a known limit). An included file is named by its path from the directory of the main file, with `..` where it leaves that directory. The path is the one the `\input` writes, with each symbolic link on it replaced by what it leads to and every other part in the letters it is written in, as the tool that writes `location` has it: on a volume that ignores letter case the file may have another case on disk. A file included under two spellings that differ in letter case only is one file, read once and named as it is first written. A `location` whose file differs from the tree's name in letter case only names that file when both names lead to one file on the disk, which they do on a volume that ignores letter case; every command that places a location reads it so. The ledger validator takes the tree's name only. `main.tex` in another letter case is not matched this way, neither for the main file nor for an included file whose name in the tree is `main.tex` in some letter case. An included file that the `\input` writes as `Main` has the name `Main.tex` in the tree, and only that name names it. A `location` whose file begins with `/` names a file no tree holds.

The input tree is read by these rules: `\input` and `\include` written with braces, paths taken from the directory of the main file, `.tex` added when the name does not end in it, a file reached through a symbolic link counted as the file the link leads to. A line ends at a line feed, at a carriage return, or at the two together, and at no other character: a form feed does not end a line, as it does not for the tool that writes `location`. A command inside a `%` comment is ignored, and so is a command inside one of the environments `verbatim`, `Verbatim`, `BVerbatim`, `lstlisting`, `minted`, `comment` and `filecontents`, starred or not. Such an environment ends only at its own `\end`, and the starred form is another environment than the unstarred one; a marker of one that is itself inside a comment begins nothing; a `%` inside one starts no comment; and what stands before or after one on the same line is read like any other text. A command is read only where its backslash is not the second half of a `\\` before it: `\\input{x}` is a line break and the word "input", and includes nothing. The macros `\subimport`, `\subfile` and `\import`, starred or not, are not followed: the check goes on, and names each line that holds one on standard error with the line `[warn] non-standard import macro skipped at <file>:<line> (\subimport/\subfile/\import unsupported)`; an `\input` on the same line is still followed. An include of an absolute path, of a file that does not exist (an empty name included), a cyclic include and nesting deeper than three levels SHALL stop the check with an error.

The check reads only what these rules state. An `\input` inside a macro definition or inside a conditional is read as an include; one inside `\verb|…|`, `\Verb|…|`, `\lstinline|…|` or `\mintinline{…}|…|` whose delimiter closes on the same line, delimiters included (the last three also in braces), inside the braced argument of `\url`, `\path`, `\nolinkurl` or `\href` that closes on the same line, right after `\string`, or named by `\let` (`\let\read=\input`), is not, nor is a `%` there a comment; when the file it names does not exist the check stops, although LaTeX would compile the manuscript. This is a known limit. More limits are known, and the list is closed: an include of a file that is not a `.tex` file (`\input{figures/plot.pgf}`) is looked for with `.tex` added and stops the check when that file does not exist; text that follows an `\input` on the same line is placed at that line, before the included file; an include whose braced name stands on the line after the command is not followed; and a marker of an environment written with white space before its brace (`\begin {comment}`) is not recognised. Every command of the tool reads the input tree by these rules; the capability `multifile-manuscript-support` states them. A location in a file this tree lacks is reported as unreadable, and a file this tree cannot find stops the check.

#### Scenario: Ledger order is not reading order

- **WHEN** the ledger lists a proposition at `L30` before a proposition at `L5`
- **THEN** the proposition at `L5` comes first in reading order

##### Example: an included file sits at the line that includes it

- **GIVEN** a main file whose line 10 is `\input{parts/a}` and a proposition `P1` at `parts/a.tex:L50`, a proposition `P2` at `L12` and a proposition `P3` at `L8`
- **WHEN** reading order is computed
- **THEN** the order is `P3`, `P1`, `P2`

##### Example: an included file is known by the name the input macro writes

- **GIVEN** a volume that ignores letter case, the files `chapter.tex`, `parts/x.tex` and `real.tex`, `parts/y.tex`, the symbolic links `alias.tex` to `real.tex` and `Link` to `parts`, and a main file with the lines `\input{Chapter}`, `\input{chapter}`, `\input{Parts/./X}`, `\input{alias}` and `\input{Link/Y}`
- **WHEN** the input tree is read
- **THEN** its files are `main.tex`, `Chapter.tex`, `Parts/X.tex`, `real.tex` and `parts/Y.tex`

##### Example: a location in another letter case

- **GIVEN** the same volume, a main file that holds `\input{Chapter}`, the file `chapter.tex`, a symbolic link `alias.tex` to it, and a file `other.tex` that is not included
- **WHEN** propositions are located at line 2 of `Chapter.tex`, `chapter.tex`, `alias.tex`, `other.tex` and `MAIN.tex`
- **THEN** the first two have the same place, and the check reports each of the other three as naming a file the input tree does not hold

##### Example: a commented include is not followed

- **GIVEN** a main file whose line 3 is `% \input{parts/gone}` and no file `parts/gone.tex`
- **WHEN** the input tree is read
- **THEN** the check does not stop, and the tree holds the main file only

##### Example: a missing include stops the check

- **GIVEN** a main file whose line 3 is `\input{parts/missing}` and no file `parts/missing.tex`
- **WHEN** the input tree is read
- **THEN** the check stops with an error that names `parts/missing.tex` and line 3

##### Example: two includes on one line keep their order

- **GIVEN** a main file whose line 1 is `\input{a}\input{b}`
- **WHEN** reading order is computed
- **THEN** line 50 of `a.tex` comes before line 1 of `b.tex`, and both come before line 2 of the main file

##### Example: an environment marker inside a comment changes nothing

- **GIVEN** a main file whose lines are `x`, `%\begin{comment}`, `\input{a}`, `%\end{comment}`, `y`, and a file `a.tex`
- **WHEN** the input tree is read
- **THEN** the tree holds the main file and `a.tex`

##### Example: lines are counted as the tool that writes locations counts them

- **GIVEN** a main file whose text is `one`, a form feed, `x`, a form feed, `two`, a line feed, `three`, a carriage return, `\input{a}`
- **WHEN** the input tree is read
- **THEN** the include is on line 3: the form feeds end no line, the line feed and the carriage return each end one

##### Example: the main file under another name

- **GIVEN** a main file `thesis.tex` whose line 10 is `\input{main}` and a file `main.tex` beside it
- **WHEN** positions are computed for `L3`, for `main.tex:L3` and for `thesis.tex:L3`
- **THEN** the first two are line 3 of the main file, and the third names a file the tree does not hold

##### Example: an environment ends only at its own end

- **GIVEN** a main file whose lines are `\begin{verbatim}`, `\end{comment}`, `\input{gone}`, `\end{verbatim}`, `\input{a}`, a file `a.tex` and no file `gone.tex`
- **WHEN** the input tree is read
- **THEN** the check does not stop, and the tree holds the main file and `a.tex`

##### Example: an import macro that is not followed

- **GIVEN** a main file whose line 1 is `\subfile{x}\input{a}` and whose line 2 is `\import{dir/}{y}`, and a file `a.tex`
- **WHEN** the input tree is read
- **THEN** the tree holds the main file and `a.tex`, and lines 1 and 2 are named as holding a macro that was not followed

##### Example: a file reached through a symbolic link

- **GIVEN** a main file that includes `a` and then `b`, where `b.tex` is a symbolic link to `a.tex`
- **WHEN** the input tree is read
- **THEN** the tree holds the main file and `a.tex` only

##### Example: a starred environment ends at its starred end

- **GIVEN** a main file whose lines are `\begin{verbatim*}`, `\end{verbatim}`, `\input{gone}`, `\end{verbatim*}`, `\input{a}`, a file `a.tex` and no file `gone.tex`
- **WHEN** the input tree is read
- **THEN** the check does not stop, and the tree holds the main file and `a.tex`

##### Example: a line break before the word input

- **GIVEN** a main file whose line 1 is `text\\input{gone}` and whose line 2 is `more\\\input{a}`, a file `a.tex` and no file `gone.tex`
- **WHEN** the input tree is read
- **THEN** line 1 includes nothing, line 2 includes `a.tex`, and the check does not stop

##### Example: an included main.tex written in another letter case

- **GIVEN** a volume that ignores letter case, a main file `thesis.tex` whose line 1 is `\input{Main}` and whose line 2 is `\input{Chapter}`, and the files `main.tex` and `chapter.tex`
- **WHEN** positions are computed for line 2 of `Main.tex`, `main.tex`, `MAIN.tex` and `CHAPTER.tex`
- **THEN** the first is in the file that line 1 includes, the second is line 2 of the main file, the third names a file the tree does not hold, and the fourth is in the file that line 2 includes

##### Example: the tokens of \let are not carried out

- **GIVEN** a main file whose one line is `\let\read=\input{gone} \input{a}`, `\let\read\input {gone} \input{a}` or `\let\input\relax \input{a}`, and no file `gone.tex`
- **WHEN** the input tree is read
- **THEN** its files are `main.tex` and `a.tex`

<!-- @trace
source: idd-154-other-spelling
updated: 2026-12-24
code:
  - CHANGELOG.md
  - Sources/PropositionsKit/CiteOrder.swift
  - Sources/PropositionsKit/LedgerOrder.swift
  - Sources/PropositionsKit/Paragraphs.swift
  - Sources/PropositionsKit/ReadingOrder.swift
  - Sources/PropositionsKit/WriteParagraph.swift
  - tests/PropositionsKitTests/LedgerOrderTests.swift
  - tests/PropositionsKitTests/ParagraphsTests.swift
  - tests/PropositionsKitTests/ReadingOrderTests.swift
  - tests/PropositionsKitTests/WriteParagraphTests.swift
-->

<!-- @trace
source: idd-94-fix1
updated: 2026-12-24
code:
  - CHANGELOG.md
  - Sources/PropositionsKit/ReadingOrder.swift
  - tests/PropositionsKitTests/ReadingOrderTests.swift
  - tests/fixtures/input-tree-cases.json
-->

<!-- @trace
source: idd-69-fix2
updated: 2026-11-21
code:
  - tests/PropositionsKitTests/AuditTests.swift
  - Sources/PropositionsKit/AuditCitations.swift
  - Sources/PropositionsKit/AuditSymbols.swift
  - Sources/PropositionsKit/AuditRun.swift
  - Sources/PropositionsKit/AuditSource.swift
  - Sources/PropositionsKit/ReadingOrder.swift
-->

---
### Requirement: A citation of a later proposition is reported as a warning

A proposition is retired when its ledger line has a well-formed `retired` block, as `docs/SCHEMA.md` defines it and the ledger validator checks it: an object whose `since` is a calendar date written `YYYY-MM-DD`, whose `mechanism` is `comment_env`, `line_comment` or `removed`, whose `match` is `exact` or `by_reading`, and whose `reason` is a string that is not blank. Any other `retired` value retires nothing: the proposition is checked like one without it. For every proposition that is not retired, and every id in its `cites` that names a proposition of the ledger that is not retired, the check SHALL report a warning when the cited proposition's position is later than the citing one's. Each proposition is judged from its own position. Two propositions at the same position are not reported. The check SHALL NOT read `claim_type`. A roadmap or a promissory note may point forward, and which sentence is one is read from the discourse sidecar when the command is given it (`--discourse <path>`): a forward citation made by a proposition whose record there opens a commitment of the kind `plan` or `announcement` SHALL be counted apart and SHALL NOT be a warning. No other kind counts, and the commitment has to be opened by the proposition that cites, not by the one it cites. Every forward citation that proposition makes is counted apart, so the output SHALL name each of them for the author to judge. The abstract states results before the article gives them: a forward citation made by a proposition of the abstract SHALL be counted apart as well and SHALL NOT be a warning, with the discourse sidecar and without it. Only the proposition that cites counts, not the one it cites. Any other forward citation is a warning, and the author judges it.

The abstract is the first section of `structure.json` when that section has the `role` `abstract`: its propositions are the live ones, in the order of the ledger, before the `first_prop` of the second section, or all of them when there is no second. Live is meant as the structure validator has it, without a `retired` key; a proposition whose `retired` value retires nothing is in no section that can be read, and its forward citations are judged like any made outside the abstract. The file is used only when the value of `section_role` can be read, as `plugins/propositions/docs/OBLIGATIONS.md` states it for that key: the ledger's ids are usable, the file is a JSON object with the structure version `2.0`, and its section list is usable. A forward citation is counted once: one made in the abstract is counted with those of the abstract, also when its proposition opens a `plan` or an `announcement`, which check S5 forbids there (the capability `article-structure`).

Without a structure file that can be used the abstract is not known, and its forward citations are judged like all others: each is a warning, unless the discourse sidecar is given and the proposition opens a `plan` or an `announcement` in it. In a discourse sidecar that passes check S5 no proposition of the abstract does.

Warnings SHALL NOT make the command fail: with warnings only, the exit code is 0. A citation of an id the ledger does not hold is not this check's concern and is skipped. When an id is used by more than one proposition, which is another check's concern, a citation of that id is judged against the first of them in the ledger's line order that is not retired and whose position could be read.

#### Scenario: A backward citation passes

- **WHEN** the proposition at `L12` cites the proposition at `L5`
- **THEN** no warning is reported

##### Example: three citations

| Citing | Cited | Result |
|---|---|---|
| `L12`, a `claim` | `L30` | warning |
| `L3`, a `restatement` | `L30` | warning |
| `L12` | `L5` | no warning |

##### Example: which commitments announce a later proposition

- **GIVEN** a proposition `A` at `L12` that cites `B` at `L30`, and a discourse record of `A` that opens one commitment

| Kind of the commitment | Result |
|---|---|
| `plan` | no warning; counted as announced |
| `announcement` | no warning; counted as announced |
| `aim`, `question`, `hypothesis`, `setup`, `future_work` | warning |

##### Example: the record of the cited proposition announces nothing

- **GIVEN** the same two propositions, where the record of `B` opens a `plan` and the record of `A` opens nothing
- **WHEN** the check runs with the sidecar
- **THEN** the citation is a warning

##### Example: a retired proposition is not checked

- **GIVEN** a retired proposition at `L3` that cites the proposition at `L30`
- **WHEN** the check runs
- **THEN** no warning is reported and the citation is not counted as checked

##### Example: warnings leave the exit code at 0

- **GIVEN** a ledger with one forward citation and no other problem
- **WHEN** `propositions cite-order` runs on it
- **THEN** it prints one `WARN cite-order:` line, a last line that says `1 forward citation(s) among 1 citation(s) checked`, and exits with 0

##### Example: a second proposition with an id already used

- **GIVEN** propositions with the id `A` at `L5` and at `L35`, the second citing `B`, and a proposition `B` at `L30` that cites `A`
- **WHEN** the check runs
- **THEN** no warning is reported: the second `A` is judged from `L35`, and the citation of `A` against the first `A`, at `L5`

##### Example: a retired block that is not well formed

- **GIVEN** a proposition at `L3` whose `retired` is `true`, or an object without `since`, and which cites the proposition at `L30`
- **WHEN** the check runs
- **THEN** the citation is checked and reported as a warning

##### Example: two announced citations and a warning

- **GIVEN** the propositions `A` at `L2` that cites `D`, `B` at `L4` that cites `E`, `C` at `L6` that cites `D`, `D` at `L20` and `E` at `L30`, and discourse records in which `A` opens a `plan`, `B` an `announcement` and `C` nothing
- **WHEN** the command runs with the sidecar
- **THEN** it prints one `WARN` line, for `C`, then two `ANNOUNCED` lines, for `A` and then for `B`, then `cite-order: 1 forward citation(s) among 3 citation(s) checked` and `cite-order: 2 more forward citation(s) announced by the sentence that makes them`

##### Example: the forward citations of the abstract

- **GIVEN** the propositions `A` at `L2` that cites `D`, `B` at `L4` that cites `D` and `A`, `C` at `L10` that cites `D`, and `D` at `L20`, and beside the ledger a `structure.json` whose sections are an `abstract` that starts at `A` and an `introduction` that starts at `C`

| The command is given | The citation of `D` by `A` | by `B` | by `C` |
|---|---|---|---|
| no option but the two paths | counted with the abstract | counted with the abstract | warning |
| `--discourse`, where `A` and `C` each open a `plan` | counted with the abstract | counted with the abstract | counted as announced |
| `--structure`, a file whose one section is an `introduction` | warning | warning | warning |

##### Example: an article that is an abstract only

- **GIVEN** the propositions `A` at `L2` that cites `D`, `B` at `L4` that cites `D` and whose `retired` is `true`, and `D` at `L20`, and a `structure.json` whose one section is an `abstract` that starts at `A`
- **WHEN** the check runs
- **THEN** the citation by `A` is counted with the abstract, and the citation by `B` is a warning


<!-- @trace
source: idd-93-fix1
updated: 2026-12-24
code:
  - CHANGELOG.md
  - Sources/PropositionsKit/Announcers.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CiteOrder.swift
  - Sources/PropositionsKit/CommandRun.swift
  - plugins/propositions/docs/OBLIGATIONS.md
tests:
  - tests/PropositionsKitTests/CiteOrderTests.swift
-->

---
### Requirement: The check says what it could not read

An empty ledger line and a line that begins with `//` are skipped, as `docs/SCHEMA.md` has it. A ledger line that is not a JSON object, a proposition without a string `id`, a `cites` that is present and is not a list of strings (`null` included), and, for a proposition that is not retired, a `location` that is missing, is not written as the schema writes it (`[<file>.tex:]L<a>[-L<b>]`, read as every command of the tool reads it) or names a file the input tree does not hold, SHALL each be reported with the ledger line number, and SHALL NOT be guessed at. A retired proposition's `location` is not read. A proposition whose `cites` could not be read is still a proposition: it has no citation of its own that can be checked, and citations of it are checked. When anything was reported this way the check is incomplete: the command prints, after the count, a line that says so, and SHALL exit with 1. A ledger or a main file that does not exist and an input tree that cannot be read SHALL exit with 2, with the reason on standard error and nothing on standard output; a wrong argument SHALL exit with 2 as well.

#### Scenario: A ledger that does not exist

- **WHEN** `propositions cite-order` is given a ledger path that names no file
- **THEN** it prints an error and exits with 2

##### Example: a location the schema does not allow

- **GIVEN** a ledger whose line 2 holds a proposition with `location` `main.tex:12`
- **WHEN** `propositions cite-order` runs on it
- **THEN** it reports line 2 as unreadable and exits with 1

##### Example: a file outside the input tree

- **GIVEN** a proposition with `location` `parts/b.tex:L4` and a main file that does not include `parts/b.tex`
- **WHEN** the check runs
- **THEN** it reports that proposition's ledger line as unreadable

##### Example: a ledger that does not exist

- **GIVEN** a ledger path that names no file
- **WHEN** `propositions cite-order` runs with it
- **THEN** it prints `cite-order: cannot read the ledger` and the path on standard error, nothing on standard output, and exits with 2

##### Example: cites that is not a list of strings

- **GIVEN** a ledger line for the proposition `A` whose `cites` is the string `B`
- **WHEN** the check runs
- **THEN** it reports that line as unreadable and checks no citation made by `A`, while a citation of `A` by another proposition is still checked

##### Example: a comment line in the ledger

- **GIVEN** a ledger whose first line is `// hand-written note`, followed by two propositions
- **WHEN** the check runs
- **THEN** nothing is reported as unreadable

---

<!-- @trace
source: idd-154-other-spelling
updated: 2026-12-24
code:
  - CHANGELOG.md
  - Sources/PropositionsKit/CiteOrder.swift
  - Sources/PropositionsKit/LedgerOrder.swift
  - Sources/PropositionsKit/Paragraphs.swift
  - Sources/PropositionsKit/ReadingOrder.swift
  - Sources/PropositionsKit/WriteParagraph.swift
  - tests/PropositionsKitTests/LedgerOrderTests.swift
  - tests/PropositionsKitTests/ParagraphsTests.swift
  - tests/PropositionsKitTests/ReadingOrderTests.swift
  - tests/PropositionsKitTests/WriteParagraphTests.swift
-->

<!-- @trace
source: idd-46-fix4
updated: 2026-12-24
code:
  - Sources/PropositionsKit/CiteOrder.swift
  - Sources/PropositionsKit/LedgerReader.swift
tests:
  - tests/PropositionsKitTests/CiteOrderTests.swift
-->

---
### Requirement: The binary is published only by the maintainer

The repository SHALL hold a release script, `scripts/release-signed.sh`, that runs the package's tests, builds the binaries `propositions`, `tschema-check` and `cite-check`, signs each, submits each for notarization, and tags and publishes them, all three in one release with a file of the SHA-256 of each, only when each was built, reports the version of the package and has the notarization result `Accepted`, and each Linux binary of the next paragraph was built and reported that version in Linux. The release has the one tag `propositions-cli-v<version>` and each asset the name of its binary, so the address of `propositions` stays the one installed plugins use. It is not run by a skill or by this change: publishing signed binaries is the maintainer's action. No plugin directory SHALL hold a `bin/` directory: a plugin that has one is not installed by claude.ai or Cowork, and what the directory holds is put on the Bash tool's `PATH`. How a plugin obtains its binary is stated by the requirement on the session-start hook below and the one on its copies. The release script publishes binaries and changes no plugin: a plugin keeps the version its lock file names until a plugin release changes that file.

**Linux.** The same release SHALL hold the three binaries for Linux on x86-64 and on ARM64, built from the same commit on the maintainer's Mac with the Static Linux SDK of swift.org, for the architectures `x86_64` and `aarch64`. They are linked statically, the C library included, so one file runs on every distribution and in WSL. The environment variable `LINUX_SWIFT` names the version of Swift, for which the Mac needs both the toolchain of swift.org and the SDK; the script stops without it, or when the SDK of that version is not there. The SDK is given by its full name, so one of another version is not taken. Each of the six is stripped of its debug information and then run once with `--version` in a Linux container of its architecture, before anything is signed; a binary that was not built, does not run or reports another version stops the script. The release holds each as `<binary>-linux-<architecture>.gz`, compressed with gzip, and `<binary>-linux-<architecture>.sha256`, which is the SHA-256 of the unpacked file, the value that a lock file keeps. They have no signature: Developer ID and notarization are for macOS, and whoever downloads one compares its SHA-256 with a value that came another way.

The script SHALL refuse, before it runs any other tool, a version that differs from the package's version. Signing, notarization and publishing themselves have no test: they act on the maintainer's signing identity and on a release, which no test can supply. These are tested, with stand-ins for the tools the script runs, and no other path of the script is: the refusal of a version that is not the package's, of a missing version, of a missing signing identity, of a missing version of Swift for Linux, of a version without its SDK, of a working tree that is not clean, of a tag that names another commit, of a binary that was not built, that reports another version, or whose notarization is not accepted, of a Linux binary that was not built or reports another version; and the order of the steps when all of these pass. The script builds with the dependency versions that `Package.resolved` names.

#### Scenario: No plugin ships an executable directory

- **WHEN** the plugin directories of the repository are listed
- **THEN** none of them holds a `bin/` directory

##### Example: no plugin ships an executable directory

- **GIVEN** the directories under `plugins/` of the repository
- **WHEN** each is looked into
- **THEN** none of them holds a `bin/` directory

##### Example: the release script refuses a version that is not the package's

- **GIVEN** the package at version `0.1.0`
- **WHEN** the release script runs with `VERSION=9.9.9`
- **THEN** it says that the version differs from `Sources/PropositionsKit/Version.swift`, exits with 1, and has run no other tool

##### Example: a notarization that is not accepted publishes nothing

- **GIVEN** stand-ins for the tools the release script runs, with a notarization that reports `Invalid`
- **WHEN** the release script runs
- **THEN** it ran the tests before the build and the build before the notarization, says that the notarization was not accepted, exits with 1, and made no tag, pushed nothing and created no release

##### Example: an accepted notarization is tagged and published

- **GIVEN** the same stand-ins, with a notarization that reports `Accepted`
- **WHEN** the release script runs
- **THEN** it runs the tests, then the notarization, then tags `propositions-cli-v<version>`, then creates the release, in that order
- **AND** each of the three binaries was signed, verified and submitted, and the release holds, for macOS, the six files `propositions`, `propositions.sha256`, `tschema-check`, `tschema-check.sha256`, `cite-check` and `cite-check.sha256`, where each binary is the one of its name and each `.sha256` holds the SHA-256 of its own binary
- **AND** each of the three was built for both Linux architectures with the version of Swift that `LINUX_SWIFT` names, ran in Linux on its own architecture before the tag was made, and is in the release as `<binary>-linux-<architecture>.gz` with a `.sha256` that holds the SHA-256 of the unpacked file

##### Example: one of the three binaries is not good

- **GIVEN** the same stand-ins, where one of the three binaries is not built, or is not built while one of an earlier build with the same version lies in the build directory, or reports `0.0.1`, or gets the notarization result `Invalid`, and the other two are good
- **WHEN** the release script runs
- **THEN** it names that binary, exits with 1, and made no tag, pushed nothing and created no release

##### Example: one of the Linux binaries is not good

- **GIVEN** the same stand-ins, where one of the three binaries is not built for one of the two Linux architectures, or reports `0.0.1` in Linux, and all others are good
- **WHEN** the release script runs
- **THEN** it names that binary and the architecture, exits with 1, and has submitted nothing for notarization, made no tag, pushed nothing and created no release

##### Example: the release script refuses a tree or a tag that is not the commit it builds

- **GIVEN** stand-ins for the tools the release script runs, with a working tree that has a change, or with the release tag already at another commit
- **WHEN** the release script runs
- **THEN** it says so, exits with 1, and has tested, built and published nothing


<!-- @trace
source: idd-337-linux-release
updated: 2027-01-01
code:
  - .github/workflows/swift-tests.yml
  - Sources/PropositionsKit/Platform.swift
  - Sources/PropositionsKit/Version.swift
  - docs/RELEASE-FLOW.md
  - scripts/release-signed.sh
  - tests/PropositionsKitTests/PlatformTests.swift
  - tests/PropositionsKitTests/ReleaseScriptTests.swift
-->

---
### Requirement: The command states its interface

`propositions cite-order` SHALL take `--jsonl <path>` for the ledger and `--tex <path>` for the manuscript's main file, with the defaults `manuscript/propositions/main.jsonl` and `manuscript/main.tex`, `--discourse <path>` for the discourse sidecar, which has no default, and `--structure <path>` for the structure sidecar, with the default `structure.json` in the ledger's directory. With `--discourse`, one line for each citation counted apart (`ANNOUNCED cite-order: <id> (<location>) cites <id> (<location>), which comes later`) follows the warnings, a line `cite-order: <n> more forward citation(s) announced by the sentence that makes them` follows the count line, and the JSON object has the further key `announced`, a list like `forward`; a sidecar that cannot be read ends the command with 2, a blank line of it is skipped, and any other line that is not an object with a non-empty string `prop_id`, or whose `opens` is not a list of objects, is an item that could not be read.

When the structure sidecar can be used, whether or not a section of it is an abstract, one line for each citation made in the abstract (`ABSTRACT cite-order: <id> (<location>) cites <id> (<location>), which comes later`) follows the warnings and the announced citations, a line `cite-order: <n> more forward citation(s) made in the abstract` follows the count line and the line of the announced citations, and the JSON object has the further key `abstract`, a list like `forward`. A path given with `--structure` that names no file that can be read ends the command with 2. Without that option, a `structure.json` that is not there changes nothing. A structure sidecar that is there and cannot be used, because it cannot be read as UTF-8 or for one of the reasons above, SHALL change neither the output nor the exit code from what they are without it, and SHALL be named by one line on standard error, `[warn] citations made in the abstract are not counted apart: <reason>`: every forward citation is still reported, so the check is complete.

A path that is not absolute is taken from the directory the command runs in, and a message shows a path as it was given. Without `--json` it prints one line for each item that could not be read (`UNREADABLE cite-order: …`), one line for each warning (`WARN cite-order: <id> (<location>) cites <id> (<location>), which comes later`), and then the count line; an id or a location is printed with its control and format characters written as escapes, so that text from a ledger cannot start a line of its own. With `--json` it SHALL print one JSON object with exactly the keys (and `announced`, with `--discourse`, and `abstract`, when the structure sidecar can be used) `checked` (a number), `forward` (a list of objects with the keys `from`, `fromLocation`, `to` and `toLocation`) and `unreadable` (a list of strings), and the exit codes are the same. Text that comes from a manuscript file is escaped the same way where a message on standard error quotes it. An argument the command does not know SHALL exit with 2, with the usage on standard error and nothing on standard output. `propositions` with no subcommand SHALL print its help, which names `cite-order`, on standard output and exit with 0. `propositions cite-order --help`, `propositions cite-order -h` and `propositions help cite-order` SHALL print the help of `cite-order`, which names its options and its exit codes, and exit with 0. `propositions --version` SHALL print the version of the package on standard output and exit with 0; the release script compares it with the version it was asked to release.

##### Example: the JSON object

- **GIVEN** a ledger with the proposition `A` at `L12` citing the proposition `B` at `L30`
- **WHEN** `propositions cite-order --json` runs on it
- **THEN** it prints `{"checked":1,"forward":[{"from":"A","fromLocation":"L12","to":"B","toLocation":"L30"}],"unreadable":[]}` and exits with 0

##### Example: the JSON object with a discourse file

- **GIVEN** the same ledger and a discourse record of `A` that opens a `setup` and a `plan`
- **WHEN** `propositions cite-order --json --discourse` runs on them
- **THEN** it prints `{"announced":[{"from":"A","fromLocation":"L12","to":"B","toLocation":"L30"}],"checked":1,"forward":[],"unreadable":[]}`

##### Example: the JSON object with a structure file

- **GIVEN** the same ledger and a structure file whose sections are an `abstract` that starts at `A` and an `introduction` that starts at `B`
- **WHEN** `propositions cite-order --json --structure` runs on them
- **THEN** it prints `{"abstract":[{"from":"A","fromLocation":"L12","to":"B","toLocation":"L30"}],"checked":1,"forward":[],"unreadable":[]}`

##### Example: a structure file that cannot be used

- **GIVEN** the ledger of the example on the forward citations of the abstract, with three forward citations

| The structure file | Standard output | Standard error | Exit code |
|---|---|---|---|
| none beside the ledger | three warnings and the count line | nothing | 0 |
| `--structure nope.json`, where there is no such file | nothing | `cite-order: cannot read the structure file nope.json` | 2 |
| beside the ledger, the text `{` | the same three warnings and count line | the `[warn]` line with `the structure file is not a JSON object` | 0 |
| beside the ledger, with the structure version `1.0` | the same | the `[warn]` line with `the structure file does not have the structure version 2.0` | 0 |
| beside the ledger, whose second section starts at a proposition that is not in the ledger | the same | the `[warn]` line with `section 2 of the structure file has a first_prop that is not the id of a live proposition` | 0 |

##### Example: a discourse file that cannot be used

- **GIVEN** a path at which there is no file, and a file with the lines `{not json`, `{"opens": []}`, `{"prop_id": "A", "opens": "plan"}` and `{"prop_id": ""}`
- **WHEN** the command runs with each as `--discourse`
- **THEN** for the first it says that it cannot read the discourse file and exits with 2; for the second it prints one `UNREADABLE cite-order: discourse line <n>` line for each of the four and exits with 1

##### Example: the lines of a discourse file

- **GIVEN** a proposition `A` at `L12` that cites `B` at `L30` and `C` at `L5`, and a discourse file, named by a path that is not absolute, with a blank line, a record of `A` that opens an `aim`, a `plan` and a `setup`, a line of two spaces and a record of `B`
- **WHEN** the command runs on them
- **THEN** it prints `ANNOUNCED cite-order: A (L12) cites B (L30), which comes later`, `cite-order: 0 forward citation(s) among 2 citation(s) checked` and `cite-order: 1 more forward citation(s) announced by the sentence that makes them`, and exits with 0

##### Example: the defaults of the two paths

- **GIVEN** a directory that holds `manuscript/propositions/main.jsonl` and `manuscript/main.tex`, and a directory that holds neither
- **WHEN** `propositions cite-order` runs with no option in each
- **THEN** in the first it checks that ledger against that main file, and in the second it says that it cannot read the ledger `manuscript/propositions/main.jsonl` and exits with 2

##### Example: a wrong argument

- **GIVEN** the argument `--bogus`
- **WHEN** `propositions cite-order --bogus` runs
- **THEN** it prints nothing on standard output, names `--bogus` on standard error and exits with 2

##### Example: the version

- **GIVEN** the package at version `0.1.0`
- **WHEN** `propositions --version` runs
- **THEN** it prints `0.1.0` on standard output and exits with 0

##### Example: the line for an import macro that is not followed

- **GIVEN** a main file whose line 1 is `\subfile{x}` and a ledger with nothing forward
- **WHEN** `propositions cite-order` runs on them
- **THEN** standard error holds the one line `[warn] non-standard import macro skipped at main.tex:1 (\subimport/\subfile/\import unsupported)` and the exit code is 0

##### Example: no subcommand

- **GIVEN** no argument
- **WHEN** `propositions` runs
- **THEN** it prints help that names `cite-order` on standard output, nothing on standard error, and exits with 0

##### Example: help for the subcommand

- **GIVEN** the arguments `cite-order --help`
- **WHEN** `propositions` runs with them
- **THEN** it prints help that names `--jsonl` and the exit codes on standard output, and exits with 0


<!-- @trace
source: idd-93-fix1
updated: 2026-12-24
code:
  - CHANGELOG.md
  - Sources/PropositionsKit/Announcers.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CiteOrder.swift
  - Sources/PropositionsKit/CommandRun.swift
  - plugins/propositions/docs/OBLIGATIONS.md
tests:
  - tests/PropositionsKitTests/CiteOrderTests.swift
-->

---
### Requirement: A plugin session fetches the pinned binary and verifies it

The `propositions` plugin SHALL have, in its `hooks/` directory, a SessionStart hook `fetch-cli.sh`, a launcher `run-cli.sh`, and a lock file `cli.lock`. The lock file SHALL be exactly five lines, in this order: `version=` and three numbers separated by dots (the release), `sha256=` and 64 lower-case hexadecimal digits (the SHA-256 of the macOS binary), `team=` and ten characters that are digits or upper-case letters (the signing team), `linux-x86_64=` and `linux-aarch64=`, each with 64 lower-case hexadecimal digits (the SHA-256 of that Linux binary, unpacked). A lock file of any other form is unusable: a repeated line, a line too few, a sixth line (an empty one included), a NUL byte anywhere in the file, a file that is missing or cannot be read. A missing newline after the fifth line is accepted.

**The systems.** A release has a binary for macOS, and one for Linux on each of two processors. Which one is meant follows from what `uname -s` and `uname -m` print, in the hook and in the launcher alike: `Darwin` and any processor, the line `sha256`; `Linux` and `x86_64`, the line `linux-x86_64`; `Linux` and `aarch64` or `arm64`, the line `linux-aarch64`. These are all. WSL is Linux. Below, "the hash in the lock" and "the pinned SHA-256" are those of the line for the system.

**What this guards against.** A downloaded file that is not the release the lock names, or that was altered on the way; and a skill running a binary of another pin, a session of another plugin version that starts in the meantime included. It is no guard against a process that can already write in the user's home directory: such a process can change the skill itself.

**The hook.** The hook SHALL put the binary of the pinned release at `bin/propositions-<sha256>` under the plugin's data directory, the directory Claude Code names in `CLAUDE_PLUGIN_DATA`, where `<sha256>` is the hash in the lock, and write nowhere else. It SHALL remove from `bin` the partial files of downloads that began more than an hour ago, which a hook that was killed leaves behind. Each pin so has a path of its own: the hook SHALL NOT remove or replace the binary of another pin, which a session of another plugin version may be using. Binaries of earlier pins therefore stay in the data directory until the user removes them. It downloads over HTTPS from the release `propositions-cli-v<version>` of this repository, without reading the user's curl configuration, and asks curl to give up after 600 seconds, or when less than 1,000 bytes a second arrive for 60 seconds, and for a limit of 50 MB of download (a curl older than 8.4.0 does not hold the size limit for a response of unknown length; the time limit and the hash still apply). The hook's entry in `hooks.json` SHALL have `"async": true`, so that Claude Code runs it in the background and a slow download delays no session. Until the download is done the launcher answers that the tool is not installed. On macOS it downloads the asset with the name of the binary; on Linux the asset `<binary>-linux-<architecture>.gz`, which it unpacks, 200 MB at most. It SHALL install a downloaded file only when its SHA-256, after it was unpacked, is the one in the lock, and, on macOS, `codesign` also verifies it against Apple's Developer ID requirement for the team in the lock. Linux has no signature of this kind: there the SHA-256 is the whole check. It comes with the plugin, from the marketplace, and not with the download. The SHA-256 is computed with `shasum`, or with `sha256sum` where that is missing.

When a regular file that can be executed and has the pinned SHA-256 is already there, the hook SHALL do nothing and print nothing. When anything else is at that path (a file that was cut off or altered, a file that cannot be executed), the hook SHALL remove it before it downloads, so that a failed download or a failed check leaves nothing there. When it cannot remove what is there (a directory, for one), it SHALL say so and download nothing. When `curl` or `gzip` is missing, it SHALL say which, and download nothing.

The hook SHALL do nothing at all, whatever is at that path left as it is, in these cases, which are all of them: the system is none of those above; `CLAUDE_PLUGIN_DATA` is not set; the last component of `CLAUDE_PLUGIN_DATA` is neither `propositions` nor a name that starts with `propositions-` (a shell can carry the data directory of another plugin; this is a check of the name, which keeps the hook out of the directories it has been seen to inherit, and not a proof that the directory is this plugin's); the lock file is unusable; `bin` under the data directory is a symbolic link. In the last two cases it prints one line that says which; in the first three it prints nothing.

The hook SHALL always exit with 0 and SHALL print at most one line, a JSON object whose `hookSpecificOutput.additionalContext` is the message, because Claude Code passes on nothing else of a hook that runs in the background; the messages of the tools it runs are not shown: a session does not fail because the binary could not be fetched. It decides nothing about a ledger or an outline.

**The launcher.** `run-cli.sh <data directory> <subcommand> [arguments]` SHALL run `bin/propositions-<sha256>` under that data directory, the path of the pin in the lock, with the arguments it is given, each passed on as it came, and exit with what the binary exits with, only when all of these hold: the last component of the data directory is `propositions` or starts with `propositions-`; the lock file is usable, by the same rule as for the hook, the `team` line included; `bin` is not a symbolic link; the binary is a regular file, not a link, that can be executed; and its SHA-256 is the one in the lock. In every other case but the one of the next paragraph, a call without a subcommand included, it SHALL run nothing, print one line that starts with `propositions: NOT RUN (` and gives the reason, and exit with 3. The subcommands exit with 0, 1 or 2, so 3 means only that nothing ran. One case falls outside this: when the file is there with the pinned hash and the system still cannot start it, the shell's own message is printed and the status is the shell's, 126 or 127; the skill reports every status but 0 as not checked. The launcher compares the hash each time it is called: what a session finds at its start is not what a later call relies on.

**A build of the user's own.** The release has no binary for a system other than those above. So that the skills can work there, the launcher SHALL run `own/propositions` under the same data directory, when all of these hold: the data directory and the lock file are as above; nothing at all is at the path of the pin, a link that leads nowhere included, and neither `bin` nor `own` is a symbolic link; `own/propositions` is a regular file, not a link, that can be executed; and what it prints for `--version` is the version in the lock. Before each run it SHALL print one line on standard error that starts with `propositions: YOUR OWN BUILD of v`, names the version and the file, and says that the file has no pinned SHA-256; standard output and the exit status are those of the build. When something is at `own/propositions` and one of the last two does not hold, it SHALL run nothing and say so in the line `NOT RUN`. On a system for which the release has a binary, the line for a build of another version says that the tool is fetched after a session starts, and not that it has to be built again. The pinned binary always goes first, and a file at the path of the pin that has another hash is refused as before, whatever is under `own`: for a user who puts nothing there, nothing changes. No hook, skill or document of the plugin SHALL write under `own` by itself: `docs/skill-setup/scripts-and-paths.md` gives the lines that build the tool from this repository at the tag of the release and put it there, and the user decides to run them. A file there is not guarded against: who can write in the data directory can change the skill itself.

**The skill.** The skill for the mechanical gate (`/propositions:prop-validate`) SHALL run `propositions cite-order` after the ledger validator, through the launcher and in no other way. It names the launcher once, in a line that sets `CLI` to the launcher and the data directory, and every call of the tool begins with `"${CLI[@]}"`; the data directory is written as `${CLAUDE_PLUGIN_DATA}` in that line, which Claude Code replaces when it loads the skill (the Bash tool's environment does not hold this plugin's value). It writes the two paths as `--jsonl=` and `--tex=`, so that a path that starts with a hyphen is not read as an option. It SHALL report the citation direction as checked only when the command exits with 0, and as not checked for every other result. A warning from the command does not fail the operation. On a system or in a session in which the launcher runs nothing the citation direction is therefore not checked, and nothing else checks it. What a skill does when the launcher runs nothing, and what it tells the user to do, SHALL be written once, in `docs/skill-setup/scripts-and-paths.md` under "When the tool did not run", and every skill that calls the tool SHALL refer to it. The same skill SHALL run the format check of the outline files, `propositions outline check`, through the launcher and in no other way, with the ledger directory written after `--`, so that a directory whose name starts with a hyphen is not read as an option. It SHALL report the outline files as passing the format check only when that command exits with 0; when it exits with 1 it SHALL list the findings the command printed; for every other result it SHALL report the outline files as not checked.

Both scripts are tested under `/bin/bash` with stand-ins for `curl`, `codesign` and `uname`; nothing is downloaded in a test. The stand-in for `codesign` checks the arguments it is handed, the requirement character for character, and not a signature: that Apple's tool accepts the requirement and a release passes it is checked by hand when the lock is changed. No test starts two sessions at once: that sessions of two pins do not disturb each other rests on each pin having its own path. The lock file of the repository is tested for its form only: that it names a release that exists, and that release's hash, is checked by the maintainer when the lock is changed (`docs/RELEASE-FLOW.md`). Of the skill, a test checks that its text holds the line that names the launcher and each call through it once, and no path to the binary; what a model does with that text has no test.

#### Scenario: A session on macOS gets the pinned binary

- **WHEN** a session starts with the plugin enabled, on macOS, and no binary is in the plugin's data directory
- **THEN** the hook downloads the release the lock names and installs it only if its SHA-256 and its Developer ID signature are the ones the lock asks for

#### Scenario: A slow download delays no session

- **WHEN** a session starts and the download takes several minutes
- **THEN** the session goes on without waiting, a skill that calls the launcher before the end is told that the tool is not installed, and a download that fails is reported to Claude

#### Scenario: A binary of another version is never run

- **WHEN** no binary is at the path of the pin in the lock, or the file there has another hash, and a skill calls the launcher
- **THEN** the launcher runs nothing and exits with 3, and the skill reports the check as not run

#### Scenario: A session on Linux gets the pinned binary

- **WHEN** a session starts with the plugin enabled, on Linux with an x86-64 or ARM64 processor, WSL included, and no binary is in the plugin's data directory
- **THEN** the hook downloads the release the lock names for that processor, unpacks it, and installs it only if its SHA-256 is the one the lock has for it

#### Scenario: A system without a released binary

- **WHEN** a user of a system that the release has no binary for has built the tool at the tag of the release, has put it at `own/propositions` in the plugin's data directory, and a skill calls the launcher
- **THEN** the launcher runs the build, and its output begins with the line that says so

##### Example: when a build of the user's own runs

- **GIVEN** a lock file with version `9.9.9` and a data directory with the files of the row, where a build is a program that prints `9.9.9` for `--version`
- **WHEN** the launcher is called with a subcommand
- **THEN** this happens:

| At the path of the pin | At `own/propositions` | The launcher |
| --- | --- | --- |
| nothing | a build | runs the build, with the line `YOUR OWN BUILD` on standard error |
| the pinned binary | a build | runs the pinned binary, without the line |
| a file with another hash | a build | `NOT RUN`, exit 3 |
| a link that leads nowhere | a build | `NOT RUN`, exit 3 |
| nothing | a program that prints `9.9.8` | `NOT RUN`, exit 3, and the line names version 9.9.9 |
| nothing | a build that cannot be executed | `NOT RUN`, exit 3 |
| nothing | a link to a build | `NOT RUN`, exit 3 |
| nothing | a build, and `own` is a link to another directory | `NOT RUN`, exit 3 |

##### Example: the hook says what it needs

- **GIVEN** a system without `curl`, or without `gzip`
- **WHEN** the hook runs
- **THEN** it prints one line that names the missing program, and downloads and writes nothing

##### Example: the hook installs the binary that has the pinned hash and team

- **GIVEN** a lock file with version `9.9.9`, the SHA-256 of a stand-in file and a team, and stand-ins that serve that file and accept that team
- **WHEN** the hook runs with a data directory named `propositions-test`
- **THEN** it runs one download, from the release `propositions-cli-v9.9.9`, with the options named above, redirects followed and no other option, hands `codesign` the file it downloaded and the requirement for the team in the lock, the file is at `bin/propositions-<sha256>` under the data directory and can be executed, the hook prints the one line that it installed version 9.9.9, exits with 0, and leaves no other file in the data directory

##### Example: each system gets its own binary

- **GIVEN** a lock file whose line in the second column has the SHA-256 of the stand-in file, while the other lines have other hashes
- **WHEN** the hook runs on a system for which `uname` prints the words of the first column
- **THEN** it downloads the asset `propositions` with the ending of the third column, installs the stand-in file, hands it to `codesign` on macOS only, and the launcher runs it there; with the hash in another line instead, the hook installs nothing and names the pinned SHA-256

| `uname -s` and `uname -m` | The line of the lock | The ending of the asset |
| --- | --- | --- |
| `Darwin` `arm64` | `sha256` | (none) |
| `Darwin` `x86_64` | `sha256` | (none) |
| `Linux` `x86_64` | `linux-x86_64` | `-linux-x86_64.gz` |
| `Linux` `aarch64` | `linux-aarch64` | `-linux-aarch64.gz` |
| `Linux` `arm64` | `linux-aarch64` | `-linux-aarch64.gz` |

##### Example: a Linux download that is not good

- **GIVEN** the same lock file, a system that is Linux on x86-64, and a cut-off file at the pinned path
- **WHEN** the hook runs and the download is not compressed, or holds another file, or fails
- **THEN** nothing is at the pinned path, no other file is left in the data directory, and the one line says that the download could not be unpacked, does not have the pinned SHA-256, or could not be had

##### Example: the hook is silent when the pinned binary is already there

- **GIVEN** the same lock file, and the stand-in file already at the pinned path, executable
- **WHEN** the hook runs
- **THEN** it prints nothing, runs no download, and exits with 0

##### Example: the hook replaces what is not the pinned binary

- **GIVEN** the same lock file, and at the pinned path either a file with other content, or the stand-in file without permission to execute
- **WHEN** the hook runs
- **THEN** it downloads, and the stand-in file is at the pinned path and can be executed

##### Example: the hook leaves the binary of another pin alone

- **GIVEN** a lock file with another hash, a file at the path of the first pin, and a download that fails
- **WHEN** the hook runs
- **THEN** the file at the path of the first pin is as it was

##### Example: a failed check leaves no binary

- **GIVEN** the same lock file and a cut-off file at the pinned path
- **WHEN** the hook runs and one of these holds:

| What fails | The hook's line names |
| ---------- | --------------------- |
| the downloaded file has another SHA-256 | the pinned SHA-256 |
| the downloaded file is empty | the pinned SHA-256 |
| the signature is of another team | the Developer ID signature of the pinned team |
| `codesign` does not verify the signature | the Developer ID signature of the pinned team |
| the download fails | the download |

- **THEN** nothing is at the pinned path, no other file is left in the data directory, the hook prints one line, and exits with 0

##### Example: the hook does nothing outside its own data directory

- **GIVEN** the same lock file, and a cut-off file at the pinned path
- **WHEN** the hook runs on a system whose `uname` prints `FreeBSD` and `amd64`, or `Linux` and `riscv64`, or with a data directory called `codex-openai-codex` or `my-propositions`
- **THEN** it prints nothing, runs no download, leaves that file as it is, writes nothing, and exits with 0

##### Example: the hook writes through no link and into no directory

- **GIVEN** the same lock file, and `bin` under the data directory a symbolic link to another directory
- **WHEN** the hook runs
- **THEN** it says that the directory is a link, runs no download, and nothing is written in the directory the link names

##### Example: an unusable lock file fetches nothing

- **GIVEN** a lock file in which one thing is wrong:

| What is wrong | The hook's line names |
| ------------- | --------------------- |
| `version=1.0;rm` | `version` |
| `version=1.0` | `version` |
| `version=1..0` | `version` |
| `version=1.0.0.0` | `version` |
| `sha256=abc` | `sha256` |
| `sha256=` and 64 hexadecimal digits in upper case | `sha256` |
| no line after `team=` | `linux-x86_64` |
| `linux-x86_64=` and nothing after that line | `linux-aarch64` |
| the two Linux lines in the other order | `linux-x86_64` |
| `linux-x86_64=abc` | `linux-x86_64` |
| `linux-aarch64=` and 64 hexadecimal digits in upper case | `linux-aarch64` |
| `team=` and nothing | `team` |
| `team=short` | `team` |
| two `version=` lines | the form |
| a sixth line | the form |
| an empty sixth line | the form |
| a NUL byte after the fifth line | the form |
| a NUL byte inside the first line | the form |
| the `sha256=` line first | `version` |
| an empty file | `version` |
| no file | the form |
| a file that cannot be read (not tried when the tests run as root) | the form |

- **WHEN** the hook runs
- **THEN** it prints one line that says the lock has no usable part of that name, runs no download, installs nothing, and exits with 0

##### Example: the repository's lock file has the five fields

- **GIVEN** `plugins/propositions/hooks/cli.lock` of the repository
- **WHEN** it is read
- **THEN** it has exactly five lines, with or without a newline after the fifth: `version=` with three numbers, `sha256=` with 64 lower-case hexadecimal digits, `team=6W377FS7BS`, and `linux-x86_64=` and `linux-aarch64=` with 64 such digits each, and the three hashes differ

##### Example: the launcher runs the pinned binary with the arguments it is given

- **GIVEN** the lock file of the examples above and the stand-in file at the pinned path, executable, set to exit with 0, 1 or 2
- **WHEN** the launcher is called with the data directory and `cite-order --tex "a b.tex"`
- **THEN** the stand-in file gets exactly three arguments, the third `a b.tex`, and the launcher exits with what the file exits with

##### Example: the launcher runs nothing but the pinned binary

- **GIVEN** the same lock file
- **WHEN** the launcher is called with `cite-order` and the pinned path is one of these:

| At the pinned path | The launcher's line says |
| ------------------ | ------------------------ |
| nothing | the tool is not installed |
| an executable file with other content | the file does not have the pinned SHA-256 |
| the stand-in file without permission to execute | the tool is not installed |
| a directory | the tool is not installed |
| a link to the stand-in file, executable | the tool is not installed |
| the stand-in file, executable, in a `bin` that is a link | the tool is not installed |

- **THEN** the file at the pinned path is not started, the launcher prints one line that starts with `propositions: NOT RUN (`, and exits with 3

##### Example: the skill calls the binary only through the launcher

- **GIVEN** the text of the skill `/propositions:prop-validate`
- **WHEN** it is read
- **THEN** it holds, inside code fences (of backticks or tildes, indented or not), the line that sets `CLI` to `bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}"` exactly once, and exactly once each of the nine calls of the requirement "One skill runs every validator" of the specification `skill-division`, the line `"${CLI[@]}" cite-order --jsonl="$JSONL" --tex="$TEX"` and the line `"${CLI[@]}" outline check -- "$LEDGER"` among them; no other line inside a code fence that names the launcher, `CLI`, `cite-order`, `propositions outline`, `CLAUDE_PLUGIN_DATA` or `bin/propositions` or that starts with `propositions`, and nowhere `.claude/plugins/data`; a text with a second call of any, with other spacing or by another path, is found by the same check

##### Example: the launcher runs nothing with an unusable lock

- **GIVEN** the stand-in file at the pinned path, executable, and a lock file that is unusable while its `sha256` line, where it has one, still names that file: each row of the table of unusable lock files above except the two with another `sha256` value
- **WHEN** the launcher is called with `cite-order`
- **THEN** nothing runs, the launcher prints one line that starts with `propositions: NOT RUN (` and names `cli.lock`, and exits with 3

##### Example: partial files of earlier downloads

- **GIVEN** in `bin` the partial file `.fetch.old123` of a download that began two hours ago, `.fetch.new123` of one that began five minutes ago, and the binary of another pin
- **WHEN** the hook runs
- **THEN** `.fetch.old123` is gone and the other two are as they were


<!-- @trace
source: idd-337-linux-plugins
updated: 2027-01-01
code:
  - .claude-plugin/marketplace.json
  - CHANGELOG.md
  - CLAUDE.md
  - README.md
  - docs/RELEASE-FLOW.md
  - plugins/cite-check/.claude-plugin/plugin.json
  - plugins/cite-check/README.md
  - plugins/cite-check/hooks/cli.lock
  - plugins/cite-check/hooks/fetch-cli.sh
  - plugins/cite-check/hooks/run-cli.sh
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/flow/.claude-plugin/plugin.json
  - plugins/flow/README.md
  - plugins/flow/docs/COMMAND-LINE-TOOL.md
  - plugins/flow/hooks/cli.lock
  - plugins/flow/hooks/fetch-cli.sh
  - plugins/flow/hooks/run-cli.sh
  - plugins/propositions/.claude-plugin/plugin.json
  - plugins/propositions/README.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/docs/skill-setup/scripts-and-paths.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/run-cli.sh
  - plugins/tschema-check/.claude-plugin/plugin.json
  - plugins/tschema-check/README.md
  - plugins/tschema-check/hooks/cli.lock
  - plugins/tschema-check/hooks/fetch-cli.sh
  - plugins/tschema-check/hooks/run-cli.sh
  - plugins/tschema-check/skills/tschema-check/SKILL.md
  - scripts/run-tool.sh
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/OwnBuildTests.swift
  - tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - tests/PropositionsKitTests/RootEntriesTests.swift
-->

---
### Requirement: Every command prints its own help

For every command of `propositions`, a group of commands included, `propositions <command> --help`, `propositions <command> -h` and `propositions help <command>` SHALL print the help of that command on standard output and exit with 0. The command is looked up in the list of commands that the argument parser reads, never in a second list. The words before the first argument that starts with a hyphen name the command, as far as each names a command below the one before it; a word that names none, and the words after it, are ignored.

#### Scenario: A new command has its help

- **WHEN** a command is added to the parser's list of commands
- **THEN** its help is printed, and the test covers it, with no other change

##### Example: the help of every command

- **GIVEN** each command that the parser's list holds, at every level

| Arguments | The help that is printed |
|---|---|
| the command and `--help`, the command and `-h`, or `help` and the command | that of the command: its own description, and `USAGE: propositions <command>` |
| `--help`, `bogus --help` | that of `propositions` |
| `outline bogus --help` | that of the group `outline` |
| `outline check status --help` | that of `outline check` |

- **WHEN** `propositions` runs with the arguments
- **THEN** it prints that help on standard output and exits with 0

---
### Requirement: The other plugins with a command have copies of the hook

The plugins `tschema-check` and `cite-check` SHALL each have in `hooks/` a `hooks.json` that is byte for byte that of the `propositions` plugin, and a `fetch-cli.sh` and a `run-cli.sh` that are those of the `propositions` plugin with four things changed and nothing else: the name of the plugin; the name of the binary, installed as `bin/<binary>-<sha256>`; the name of the asset that is downloaded from the release `propositions-cli-v<version>`; and the words of the comment that say what the script decides nothing about. What the requirement on the session-start hook says of the hook and the launcher holds for these copies with those names in place. A test SHALL compare the copies. The copy in the `flow` plugin, which runs the `propositions` binary, is stated in the specification `flow-skills`.

Each of the two plugins has a `cli.lock` of its own, which holds the SHA-256 of its own asset for each system. The lock of a plugin whose asset is in no release yet SHALL be the three lines `version=unreleased`, `sha256=` and `team=6W377FS7BS`. That is a form both scripts refuse: the hook makes no download and says in its one line that the lock has no usable version, and the launcher runs nothing and exits with 3. The version of the plugin SHALL NOT change while its lock is in this form.

#### Scenario: A session before the first release of the command

- **WHEN** a session starts with one of the two plugins enabled, and its lock waits for a release
- **THEN** nothing is downloaded, and the skill reports that the command is not installed and works without it

##### Example: the copies of the hook

- **GIVEN** `fetch-cli.sh` and `run-cli.sh` of the `propositions` plugin, with `propositions` replaced by `cite-check` everywhere but in `propositions-cli-v`, and `a ledger or an outline` by `a manuscript`
- **WHEN** they are compared with the scripts in `plugins/cite-check/hooks/`
- **THEN** they are the same, and the same holds for `tschema-check` with `a document`

##### Example: the copies fetch and run their own command

- **GIVEN** a lock that names version 9.9.9, and stand-ins for `curl` and `codesign`
- **WHEN** the hook of `cite-check` runs, and then its launcher with `--version`, each with the data directory `cite-check-test`
- **THEN** the hook downloads an address that ends in `/releases/download/propositions-cli-v9.9.9/cite-check`, installs it and says `cite-check: installed the command-line tool v9.9.9`; the launcher runs it with `--version`; and with the data directory `propositions-test` the launcher prints a line that begins `cite-check: NOT RUN (` and exits with 3

##### Example: a lock that waits for a release

- **GIVEN** the lock `version=unreleased`, `sha256=`, `team=6W377FS7BS`
- **WHEN** the hook of `tschema-check` runs, and then its launcher
- **THEN** the hook starts no download and says `tschema-check: cli.lock has no usable version; the command-line tool was not fetched`, and the launcher prints `tschema-check: NOT RUN (cli.lock is unusable)` and exits with 3

##### Example: the locks of the repository

- **GIVEN** `plugins/tschema-check/hooks/cli.lock` and `plugins/cite-check/hooks/cli.lock` of the repository
- **WHEN** each is read
- **THEN** it has the five fields of a usable lock with the team `6W377FS7BS`

<!-- @trace
source: idd-337-linux-plugins
updated: 2027-01-01
code:
  - .claude-plugin/marketplace.json
  - CHANGELOG.md
  - CLAUDE.md
  - README.md
  - docs/RELEASE-FLOW.md
  - plugins/cite-check/.claude-plugin/plugin.json
  - plugins/cite-check/README.md
  - plugins/cite-check/hooks/cli.lock
  - plugins/cite-check/hooks/fetch-cli.sh
  - plugins/cite-check/hooks/run-cli.sh
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/flow/.claude-plugin/plugin.json
  - plugins/flow/README.md
  - plugins/flow/docs/COMMAND-LINE-TOOL.md
  - plugins/flow/hooks/cli.lock
  - plugins/flow/hooks/fetch-cli.sh
  - plugins/flow/hooks/run-cli.sh
  - plugins/propositions/.claude-plugin/plugin.json
  - plugins/propositions/README.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/docs/skill-setup/scripts-and-paths.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/run-cli.sh
  - plugins/tschema-check/.claude-plugin/plugin.json
  - plugins/tschema-check/README.md
  - plugins/tschema-check/hooks/cli.lock
  - plugins/tschema-check/hooks/fetch-cli.sh
  - plugins/tschema-check/hooks/run-cli.sh
  - plugins/tschema-check/skills/tschema-check/SKILL.md
  - scripts/run-tool.sh
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/OwnBuildTests.swift
  - tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - tests/PropositionsKitTests/RootEntriesTests.swift
-->