# ledger-migration Specification

## Purpose

A ledger of an old layout is brought to the layout of today in two steps: from one JSON object to one line for each proposition, and from ids such as `P001` to UUID v7. This capability states what the two commands for it write, and how they compare with the Python scripts that did it first and were deleted on 2027-01-01 (issue 328).

## Requirements

### Requirement: The Swift command and the script split a ledger alike

`propositions migrate json-to-jsonl <input> [--meta-out <file>] [--jsonl-out <file>] [--delete-input] [--write] [--replace]` SHALL write the propositions of a ledger that is one JSON object one to a line, and its other keys to a file of their own. `main.json` becomes `main.jsonl` and `_meta.json`; another name, `x.json`, becomes `x.jsonl` and `x_meta.json`. For the same input the command with `--write` and `--replace` SHALL print the lines, write the files and exit with the code of the script it is the port of. `migrate-json-to-jsonl.py` was deleted on 2027-01-01 (issue 328); what is said of the script here is said of its last version. Its answers to the cases of the test are kept under `tests/fixtures/retired-python/`, and the test, which needs no Python, SHALL compare the command with them.

These are the differences, and the list is closed:

1. What the script does at once, the command does with `--write`; without it the command says, for each file, its name, how many propositions or keys it would hold and whether it would replace a file, and changes nothing. With `--write` it refuses to replace a file that is there unless `--replace` is given. `--delete-input` takes effect only with `--write`, and deletes the input only after both files were read back and hold what was written. The script has no such run, replaces every file and deletes the input without reading back.
2. Only an input inside the repository is taken. To the command that is the repository of the working directory, or the working directory itself when that is in none; to the script it is the directory above its own. A file whose name was not given has to stand inside the repository too, so that no link leads it out.
3. The input, `--meta-out` and `--jsonl-out` have to be three files, and two names for one file count as one: other letter case, a hard link, a symbolic link. A destination that is a symbolic link is refused, whatever it leads to. The script writes one over the other, and through the link.
4. The files are first written whole beside their places and then put there, so that every file is as it was when the disk does not take one of them; a file that is replaced keeps its permissions. The script leaves a ledger that is cut off.
5. An input that is not JSON is named without the parser's own words. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
6. An input that is a number, `true`, `false` or `null`, one that is a list or a text with the word `propositions` in it, and a file that cannot be read, written or deleted: the command says so in one line and exits with 2. The script ends with exit code 1, for most of them with a traceback. Of another list or text both say that it has no such key.
7. The words of the help and of a message about a wrong argument differ, an option of the command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.

#### Scenario: A ledger of one object is split

- **WHEN** `propositions migrate json-to-jsonl manuscript/propositions/main.json --write` runs
- **THEN** `main.jsonl` has one line for each proposition, in the same order, and `_meta.json` the other keys; `main.json` stays unless `--delete-input` was given

##### Example: the two versions of the first step write the same

- **GIVEN** ledgers with letters outside ASCII, numbers in rare forms, keys written twice and propositions that are no objects; names of several forms and named outputs; outputs that are there; and inputs without the key, without a list, with another suffix, outside the repository or not there
- **WHEN** the script, and the command with `--write` and `--replace`, run on each
- **THEN** what they print, every file and the exit code are the same

##### Example: where the two versions of the first step differ

- **GIVEN** an input `{oops`, one `5`, and a `--jsonl-out` that names the input
- **WHEN** the command runs on each
- **THEN** it says `error: migration failed: main.json is not JSON` and exits with 1, says `error: main.json is not a JSON object` and exits with 2, and says that the three have to be three files and exits with 2; no file changes

##### Example: a run without --write

- **GIVEN** a `main.json` with six propositions beside a `_meta.json`, and ledgers `a.jsonl` and `b.jsonl` with a file `out/b.jsonl`
- **WHEN** `migrate json-to-jsonl main.json --delete-input` and `migrate ids a.jsonl b.jsonl --out-dir out --emit-map maps/map.json` run
- **THEN** the first says `would write main.jsonl (propositions: 6)`, that `_meta.json` would be put in the place of the file that is there and that `main.json` would be deleted, the second names its three files likewise, both end with `nothing was written; --write writes`, and no file or directory was made, changed or deleted

##### Example: a file that is there

- **GIVEN** a `main.jsonl` beside `main.json`, and an `out/a.jsonl`
- **WHEN** each command runs with `--write` and without `--replace`, and `migrate ids a.jsonl --out-dir . --write` runs
- **THEN** the first two exit with 2, name the files that are there and change none, and the last replaces `a.jsonl`

##### Example: one file under two names

- **GIVEN** outputs that are the input in capital letters, as a hard link and as a symbolic link, `x.jsonl` together with `X.jsonl`, ledgers `a.jsonl` and `s/A.jsonl`, and a map that is an input or a new ledger under another name
- **WHEN** the commands run with `--write` and `--replace`
- **THEN** each exits with 2 and changes no file

##### Example: a destination that is a link

- **GIVEN** a `main.jsonl` that is a link to a file outside the repository, one that leads nowhere, an input that is a link into the repository from outside, and a link of the name `a.jsonl` in the directory for the new ledgers
- **WHEN** the commands run with `--write` and `--replace`
- **THEN** each exits with 2, and neither the file that the link leads to nor any other changes

##### Example: a write that the disk refuses

- **GIVEN** a limit of 4 KiB for a file, and a ledger that is larger, with files of the names of the outputs beside it
- **WHEN** both migrations, `propositions extract merge` and `propositions assign-ids` write it
- **THEN** each exits with 2, and every file is as it was, with no other file beside it

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/Migrations.swift
  - Sources/PropositionsKit/ToolFiles.swift
  - tests/PropositionsKitTests/MigrationsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->

---
### Requirement: The Swift command and the script give old ids the same UUID

`propositions migrate ids <ledger>… --out-dir <directory> --emit-map <file> [--write] [--replace]` SHALL give every id of the form `P001` or `C001` a UUID v7 that is made from the name of the file and the old id, so that every run gives the same one. An id in another field is looked up in the ledger itself, and then in the other ledgers given. The new ledgers are written to the directory under the names of the old ones, and the map lists the old and the new ids of each. For the same input the command with `--write` and `--replace` SHALL write the files, print the message and exit with the code of the script it is the port of. `migrate-prop-id-to-uuid.py` was deleted on 2027-01-01 (issue 328); what is said of the script here is said of its last version. Its answers to the cases of the test are kept under `tests/fixtures/retired-python/`, and the test, which needs no Python, SHALL compare the command with them.

These are the differences, and the list is closed:

1. What the script does at once, the command does with `--write`; without it the command says, for each file, its name, how many propositions or keys it would hold and whether it would replace a file, and changes nothing. With `--write` it refuses to replace a file that is there unless `--replace` is given, or the file is the ledger itself that the new one is made from. The script has no such run and replaces every file.
2. Every ledger is made before the first is written, and the files are put in place only when all were written whole, the map before the ledgers, so that an error in one of them changes none. When one cannot be put in place, those before it are put back; when that fails too, the message names the file that is the new one and the place of the earlier one. What would stop the writing also stops the run without `--write`, as far as it can be known: a directory that takes no new file, and a file in the place of a directory that another file needs, such as an `--emit-map` that names the directory for the ledgers or stands below a ledger. No directory is made before that. The script has replaced the first ledger when it finds an error in the second, and the run cannot be repeated then.
3. Two ledgers that would be written to one file are refused, and so are a new ledger in the place of another input and an `--emit-map` that is an input or a new ledger; names that lead to one file count as one, as in the first step. The script writes one over the other. A destination that is a symbolic link is refused; the script writes through it.
4. A line that is not JSON is named with the number of the line in its file, without the parser's own words. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the command.
5. A U+2028 or another separator of Unicode inside a text is text, as JSON Lines has it. The script ends the line there and says that it is not JSON.
6. A line that is JSON and not an object, a `cites` that is no list of single values, a file that cannot be read or written and a directory that cannot be made: the command says so in one line and exits with 2. The script ends with exit code 1, for some of them with a traceback.
7. The command gives the new id in every field of `docs/SCHEMA.md` that holds the id of a proposition, and the script only in `id` and `cites`. These are `cited_by_inferred`; the `replaced_by` of a retired proposition; and the `axioms` of the metadata beside a ledger (`_meta.json` beside `main.jsonl`, `x_meta.json` beside `x.jsonl`), which are then written to the directory too, under the rules for a ledger. An item of `axioms` may be an object, `{"id", "note"}`; its `id` gets the new one and the rest stays. An id that no ledger of the run has is an error as in `cites`, one of `axioms` that its ledger does not have too, and so are metadata that are not JSON. An item `{"ledger", "id"}` of `replaced_by` that names a ledger of the run gets the new id and the name of the new ledger, which stands in the same directory; one that names another ledger keeps its id and is named in the output, and its path is written anew when it would not lead to the same file from the directory of the new ledger. Ids in the free text of `notes` or `reason` stay.
8. An id in `cites`, `cited_by_inferred` or `replaced_by` that the ledger itself has is its own. One that it does not have is that of the one other ledger of the run that has it; when several have it, the command names them, writes nothing and exits with 1. The script takes the first ledger that was given and has the id, so that with `P001` in two ledgers the second cites a proposition of the first.
9. The words of the help and of a message about a wrong argument differ, an option of the command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.

#### Scenario: Two ledgers cite each other

- **WHEN** `main.jsonl` cites `C001`, which is a proposition of `pilot.jsonl`, and both are given
- **THEN** the new `main.jsonl` cites the UUID of that proposition

##### Example: the two versions of the second step write the same

- **GIVEN** one ledger and two that cite each other, in both orders; digits of another script, line ends of two kinds and an empty ledger; a `cites` that is a text or an object; a citation of nothing, an id used twice and ids of other forms
- **WHEN** the script, and the command with `--write` and `--replace`, run on each
- **THEN** the new ledgers, the map, what they print and the exit code are the same

##### Example: where the two versions of the second step differ

- **GIVEN** a ledger whose line 2 is a comment, one whose line is `[1]`, and two ledgers `a.jsonl` and `b/a.jsonl`
- **WHEN** the command runs on each
- **THEN** it says `ERROR: line 2 of a.jsonl is not JSON` and exits with 1, says `ERROR: a.jsonl:1: not a JSON object` and exits with 2, and says `ERROR: a.jsonl and b/a.jsonl would be written to one file, out/a.jsonl` and exits with 2; no file changes

##### Example: every field that holds an id

- **GIVEN** `l/main.jsonl` with a retired `P001` that is replaced by `P002`, by `P001` of `../s/pilot.jsonl` and by `P009` of `gone/x.jsonl`, `s/pilot.jsonl` with propositions `C001` and `P001`, of which the first cites `P002` and `P001`, and `l/_meta.json` with the axioms `P002` and `{"note": "P001", "id": "P001"}`
- **WHEN** `migrate ids` runs on the two ledgers with `--write`
- **THEN** the new `main.jsonl` names the UUID of `P002`, and that of `P001` of `pilot.jsonl` with the ledger `pilot.jsonl`, and keeps `P009`, now of `../l/gone/x.jsonl`, which the output names; the new `pilot.jsonl` cites the `P002` of `main.jsonl` and its own `P001`, where the script cites the `P001` of `main.jsonl`; the new `_meta.json` holds the UUIDs of both axioms and the note; and with an id that no ledger has in one of the fields the command exits with 1 and changes no file

##### Example: an id of several ledgers

- **GIVEN** `a.jsonl` and `b.jsonl`, each with a `P001`, and `c.jsonl` without one, which names `P001` in `cites`, in `cited_by_inferred` or in `replaced_by`
- **WHEN** `migrate ids` runs on the three, with and without `--write`
- **THEN** it says `ERROR: c.jsonl:1: cite 'P001' is an id of several ledgers: a.jsonl, b.jsonl`, with the name of the field, exits with 1 and writes nothing

##### Example: the way to a ledger that was not given

- **GIVEN** `l/main.jsonl`, whose `P001` is replaced by `Q` of `x.jsonl`, and the directories `l/v7` and `k` for the new ledger
- **WHEN** `migrate ids` runs with `--write`
- **THEN** the new ledger names `../x.jsonl` in the first and `../l/x.jsonl` in the second, and the output says so; written to `l`, it still names `x.jsonl`

##### Example: a run without --write finds what would stop the writing

- **GIVEN** an `--emit-map` that is the directory for the new ledgers or `new/a.jsonl/map.json` with the new ledger `new/a.jsonl`, and a directory without the permission to write in it
- **WHEN** `migrate ids` runs, with and without `--write`
- **THEN** each run exits with 2 and the same message, and no file or directory was made

##### Example: a file that cannot be put in place

- **GIVEN** a map and three ledgers, two of which replace a file
- **WHEN** the system refuses to put one of them in place, whichever it is
- **THEN** the command names it, says that nothing was changed, and every file is as it was

<!-- @trace
source: idd-328-ids-audits-migrations
updated: 2027-01-01
code:
  - Sources/PropositionsKit/Migrations.swift
  - Sources/PropositionsKit/UUIDv7.swift
  - tests/PropositionsKitTests/MigrationsTests.swift
  - tests/PropositionsKitTests/PortedTool.swift
-->
