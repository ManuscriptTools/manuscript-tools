## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: The Swift ledger validator and the Python one answer alike

The ledger validator is written twice until the skills call the published binary: in `plugins/propositions/scripts/validate-propositions.py`, which the skills run, and as `propositions validate ledger`. The command SHALL take the options `--jsonl`, `--json`, `--meta`, `--tex` and `--strict` and the subcommand `view-ordinal <path> [--uuid <id>]`. For the same files and arguments the two SHALL print the same bytes on standard output and on standard error and exit with the same code: 0 when there is no error, 1 when there is one or, with `--strict`, a warning, and 2 when the check could not be done. Neither SHALL write the ledger, its metadata or the manuscript. A test SHALL run both on the fixtures, on a table of cases that reaches every rule and on generated ledgers, and compare them. A bug fixed in one is fixed in the other in the same change; what is new goes into the Swift command only.

These are the differences, and the list is closed:

1. R9 lists the propositions it did not examine, as the requirement below says.
2. For a ledger of schema version 1.10 or later the Swift command reports the propositions without a `claim_type` or an `evidence_class`, as the requirement below says.
3. Where a field has a type that a rule cannot use, the Python validator stops with a traceback and exits with 1, the code of a finding. The Swift command prints nothing on standard output, names the entry and the field in one line on standard error, and exits with 2. The fields are `text` (missing, or not a string), `location` and `containing_block` (not a string, and not empty; for `containing_block` also `null` beside strings from schema version 1.2 on), `cites`, `asserts` and `introduces` (not a list, a string or an object), the items of `cites` (a list or an object) and of `asserts` (not a string), `claim_type` and `id` (a list or an object), and `schema_version` (not a string). The same holds for a ledger of the older layout that is not an object, for `propositions` that is `null`, a number, `true` or `false`, for `view-ordinal` with a line that is not an object or has no `id`, and for a file that cannot be read or, the manuscript's, is not UTF-8. The Python validator goes on in two cases that the Swift command refuses: a `containing_block` that is a number or a list in every proposition of a manuscript without theorem-like environments, and, for `view-ordinal`, an `id` that is a list or an object.
4. For a file that is not JSON or not UTF-8 the words after `parse error:` differ. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift command. It keeps a number as it is written, so that one past the range of a double is not `inf`; it reads a whole number of more than 4300 digits, at which the Python validator exits with 2.
5. The Python validator stops with a traceback at a chain of about a thousand citations, and at a circle of citations through an `id` that is not a string. The Swift command follows both.
6. Without `--jsonl` and `--json` the Swift command looks for `manuscript/propositions/main.jsonl` with its `_meta.json`, then for `manuscript/propositions/main.json`, and without `--tex` for `manuscript/main.tex`, in the working directory; the Python validator looks for them beside its own directory.
7. The input tree and the `\section` commands of R1.5 are read as the specification `multifile-manuscript-support` says, with the two differences it lists; where one of them changes the tree, or the number of a line in a warning about an import macro, what is printed differs. A `%` or a backslash with a combining mark after it begins a comment or a command for the Python validator only. A `\section` whose short title holds an `\href` with options is read by the Swift command only. For an `\input` nested too deep the Python validator names the file by its resolved path and the Swift command as it is written. When the tree cannot be read, the Swift command does not print the warnings about import macros that came before, and on a disk that ignores the case of letters a message names a file in the case the disk has, and two spellings of one file are one file.
8. A line number in a `location` that does not fit into 64 bits makes the location unreadable for the Swift command.
9. The words of the help and of a message about a wrong argument differ, an option of the Swift command cannot be shortened, and an argument that begins with `-` is a value only when it is written with `=`.
10. Each follows the version of Unicode it was built with.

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
