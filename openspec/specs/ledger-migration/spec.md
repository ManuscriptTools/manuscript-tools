# ledger-migration Specification

## Purpose

A ledger of an old layout is brought to the layout of today in two steps: from one JSON object to one line for each proposition, and from ids such as `P001` to UUID v7. This capability states what the two commands for it write, and how they compare with the Python scripts that did it first.

## Requirements

### Requirement: The Swift command and the script split a ledger alike

`propositions migrate json-to-jsonl <input> [--meta-out <file>] [--jsonl-out <file>] [--delete-input]` and `plugins/propositions/scripts/migrate-json-to-jsonl.py` SHALL write the propositions of a ledger that is one JSON object one to a line, and its other keys to a file of their own. `main.json` becomes `main.jsonl` and `_meta.json`; another name, `x.json`, becomes `x.jsonl` and `x_meta.json`. Files of these names are replaced. For the same input the two SHALL print the same lines, write the same files and exit with the same code, and a test SHALL compare them. The script takes no new feature.

These are the differences, and the list is closed:

1. Only an input inside the repository is taken. To the command that is the repository of the working directory, or the working directory itself when that is in none; to the script it is the directory above its own.
2. The input, `--meta-out` and `--jsonl-out` have to be three files. The script writes one over the other.
3. An input that is not JSON is named without the parser's own words. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
4. An input that is a number, `true`, `false` or `null`, one that is a list or a text with the word `propositions` in it, and a file that cannot be read, written or deleted: the command says so in one line and exits with 2. The script ends with exit code 1, for most of them with a traceback. Of another list or text both say that it has no such key.
5. The words of the help and of a message about a wrong argument differ, an option of the command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.

#### Scenario: A ledger of one object is split

- **WHEN** `propositions migrate json-to-jsonl manuscript/propositions/main.json` runs
- **THEN** `main.jsonl` has one line for each proposition, in the same order, and `_meta.json` the other keys; `main.json` stays unless `--delete-input` was given

##### Example: the two versions of the first step write the same

- **GIVEN** ledgers with letters outside ASCII, numbers in rare forms, keys written twice and propositions that are no objects; names of several forms and named outputs; outputs that are there; and inputs without the key, without a list, with another suffix, outside the repository or not there
- **WHEN** both versions run on each
- **THEN** what they print, every file and the exit code are the same

##### Example: where the two versions of the first step differ

- **GIVEN** an input `{oops`, one `5`, and a `--jsonl-out` that names the input
- **WHEN** the command runs on each
- **THEN** it says `error: migration failed: main.json is not JSON` and exits with 1, says `error: main.json is not a JSON object` and exits with 2, and says that the three have to be three files and exits with 2; no file changes

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/Migrations.swift
  - Sources/PropositionsKit/ToolFiles.swift
  - plugins/propositions/scripts/migrate-json-to-jsonl.py
  - tests/PropositionsKitTests/MigrationsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->

---
### Requirement: The Swift command and the script give old ids the same UUID

`propositions migrate ids <ledger>… --out-dir <directory> --emit-map <file>` and `plugins/propositions/scripts/migrate-prop-id-to-uuid.py` SHALL give every id of the form `P001` or `C001` a UUID v7 that is made from the name of the file and the old id, so that every run gives the same one. A citation is looked up in all the ledgers given, in their order. The new ledgers are written to the directory under the names of the old ones, and the map lists the old and the new ids of each. For the same input the two SHALL write the same files, print the same message and exit with the same code, and a test SHALL compare them. The script takes no new feature.

These are the differences, and the list is closed:

1. Two ledgers of one name are refused. The script writes the second over the first.
2. A line that is not JSON is named with the number of the line in its file, without the parser's own words. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
3. A line that is JSON and not an object, a `cites` that is no list of single values, a file that cannot be read or written and a directory that cannot be made: the command says so in one line and exits with 2. The script ends with exit code 1, for some of them with a traceback.
4. The words of the help and of a message about a wrong argument differ, an option of the command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.

#### Scenario: Two ledgers cite each other

- **WHEN** `main.jsonl` cites `C001`, which is a proposition of `pilot.jsonl`, and both are given
- **THEN** the new `main.jsonl` cites the UUID of that proposition

##### Example: the two versions of the second step write the same

- **GIVEN** one ledger and two that cite each other, in both orders; digits of another script, line ends of two kinds and an empty ledger; a `cites` that is a text or an object; a citation of nothing, an id used twice and ids of other forms
- **WHEN** both versions run on each
- **THEN** the new ledgers, the map, what they print and the exit code are the same

##### Example: where the two versions of the second step differ

- **GIVEN** a ledger whose line 2 is a comment, one whose line is `[1]`, and two ledgers named `a.jsonl`
- **WHEN** the command runs on each
- **THEN** it says `ERROR: line 2 of a.jsonl is not JSON` and exits with 1, says `ERROR: a.jsonl:1: not a JSON object` and exits with 2, and says `ERROR: two ledgers have the name a.jsonl` and exits with 2

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/Migrations.swift
  - Sources/PropositionsKit/UUIDv7.swift
  - plugins/propositions/scripts/migrate-prop-id-to-uuid.py
  - tests/PropositionsKitTests/MigrationsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->
