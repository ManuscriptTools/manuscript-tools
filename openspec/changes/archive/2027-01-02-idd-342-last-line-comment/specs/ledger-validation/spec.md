## MODIFIED Requirements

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
