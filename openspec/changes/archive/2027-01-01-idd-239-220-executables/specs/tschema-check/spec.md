## MODIFIED Requirements

### Requirement: The Swift command and the Python validator answer alike

The checks of this capability are written twice: in the executable `tschema-check` of the Swift package (specification `citation-order`), and in `plugins/tschema-check/scripts/validate-tschema.py`, which stays for the systems that have no binary. For the same files the two SHALL print the same bytes on standard output and exit with the same code. A test SHALL run both on the same cases and compare them. The Python validator takes no new feature; a bug fixed in one is fixed in the other in the same change.

These are the differences, and the list is closed:

1. For a line that is not JSON, the Swift command says `malformed JSON` and does not add the parser's own words.
2. `NaN`, `Infinity` and an escaped surrogate that has no partner are not JSON for the Swift command.
3. A `location` and an `id` hold ASCII digits only for the Swift command, and no line end after them. A number in a `location` may have any count of digits; the Python validator stops with a traceback at more than 4,300, there and in any other number of a record.
4. For a file that cannot be read, the Swift command names the path and does not add the system's own words.
5. The words of the help and of a message about a wrong argument differ, and an option of the Swift command cannot be shortened. `--version` and `--help`, or `-h` for it, are answered only when they are the whole command line; beside another argument the Swift command exits with 2.
6. A value nested more than 512 deep, or a number whose exponent has more than 15 digits, is not JSON for the Swift command.
7. Each follows the version of Unicode it was built with, so a character added to Unicode later than one of them can be normalized, or written in a message, in two ways.
8. On a disk that ignores the case of letters, the Swift command takes a path in the case the disk has, and the Python validator in the case that is written. When one of the two, `--records` or a symbolic link that names the records' directory (as an absolute link does), writes that directory in another case than the disk has, and the other does not write it in the same way, the Swift command reads the source and the Python validator reports T4.
9. An argument that begins with `-` and is a negative number, as in `--document -5`, or holds a space, is the name of a file for the Python validator; the Swift command exits with 2. Both take `--document=-5`. A trailing `--` after the two files changes nothing for the Swift command; the Python validator exits with 2.
10. A source behind a chain of more symbolic links than the system follows is T4 for the Swift command; the Python validator, which follows the links one by one, reads it.

#### Scenario: A change to one validator

- **WHEN** a change alters what one of the two prints for a case of the test and leaves the other as it was
- **THEN** the test fails

##### Example: the two validators print the same

- **GIVEN** a record whose `id` is `x'y`, whose `source_support` is `derived` and whose `semantic_distance` is the number 3
- **WHEN** both validators run on it
- **THEN** both print `[T1] L1: id "x'y" is not a UUID v7`, `[T1] L1: source_support 'derived' not in attested/doc/inferred/unsupported` and `[T1] L1: semantic_distance 3 not in verbatim/near/far`, and exit with 1

##### Example: a document read from a pipe

- **GIVEN** a record file whose one claim holds, and its checked document written to a named pipe
- **WHEN** the Swift command runs with the pipe as `--document`
- **THEN** the last line is `✓ NO ERRORS — 1 of 1 claim(s) checked against their source`, and it exits with 0

##### Example: where the two validators differ

- **GIVEN** a record file with the lines `{oops` and `{"kind": NaN}`
- **WHEN** the Swift command runs on it
- **THEN** it prints `[T1] L1: malformed JSON` and `[T1] L2: malformed JSON`, and exits with 1

##### Example: a file that cannot be read

- **GIVEN** `--records none.jsonl`, a file that does not exist
- **WHEN** the Swift command runs
- **THEN** it prints nothing on standard output, says `✗ cannot read input: none.jsonl` on standard error, and exits with 2

##### Example: arguments the two validators read differently

- **GIVEN** a directory with a record file `tschema.jsonl` whose one claim holds, and its checked document under the names `minutes.md`, `-5` and `-a b`

| Arguments after `--records tschema.jsonl` | Exit code of the Swift command | Exit code of the Python validator |
|---|---|---|
| `--document -5` | 2 | 0 |
| `--document "-a b"` | 2 | 0 |
| `--document=-5` | 0 | 0 |
| `--document minutes.md --` | 0 | 2 |

## ADDED Requirements

### Requirement: The skill runs the command and falls back to the Python validator

The skill `tschema-check:tschema-check` SHALL run the command `tschema-check` through `hooks/run-cli.sh` of its plugin and in no other way. When that prints a line that begins `tschema-check: NOT RUN`, or exits with a code other than 0, 1 and 2, the command is not installed, and the skill SHALL run `scripts/validate-tschema.py` of the plugin with the same arguments. The report SHALL say which of the two ran, and why when it was the Python validator. When neither can run, the report SHALL say that no program checked the records, and SHALL NOT call them passed.

#### Scenario: A system without the command

- **WHEN** the skill checks its records on Linux or Windows, before the download is done, or before a release has the command
- **THEN** the Python validator checks them, and the report says so with the reason the launcher gave

##### Example: the skill without the command

- **GIVEN** the text of the skill
- **WHEN** its command blocks are read
- **THEN** there are two: the call of `run-cli.sh` with `--records tschema.jsonl --document minutes.md`, and after it the call of `validate-tschema.py` with the same arguments
