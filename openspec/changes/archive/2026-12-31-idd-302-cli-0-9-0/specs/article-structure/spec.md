## MODIFIED Requirements

### Requirement: The Swift command and the Python validator answer alike

The checks S1 to S9 are written twice: in the command `propositions validate structure` of the Swift package, which `propositions:prop-validate` runs, and in `plugins/propositions/scripts/validate-structure.py`, which it runs where the tool is not installed, which the other skills run as a gate and which other scripts load. The command SHALL take the options `--jsonl`, `--structure`, `--discourse`, `--vocabulary`, `--partial` and `--format text|json` with the meaning they have in the Python, and for the same files the two SHALL print the same bytes on standard output and on standard error and exit with the same code. A test SHALL run both on the same cases and compare them. The Python validator takes no new feature; a bug fixed in one is fixed in the other in the same change.

These are the differences, and the list is closed:

1. For a file or a line that is not JSON, the Swift command does not add the parser's own words, and the line it names in `structure.json` is the one where its own reading stops.
2. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift command. A whole number may have any count of digits; the Python stops at more than 4,300.
3. Where the Python stops with a traceback and the exit code 1, the Swift command says what it cannot read and exits with 2: a sidecar or a vocabulary that is not UTF-8, a file that may not be read, an `id` in the ledger that is a list or an object, and a `cites` that is a number other than 0 or `true`. An `also` that is such a value is a finding of S2 for it, and the other rules run. For a ledger that is not UTF-8 both exit with 2, and the words differ.
4. When a record has a `move` or a paragraph has a `type`, the Swift command needs `--vocabulary` and exits with 2 without it: the vocabulary is a file of the plugin, and the command is not. It needs no PyYAML.
5. The Swift command reads a vocabulary in the form of `catalog/vocabulary.yaml` only: comments on lines of their own; `moves:` and `paragraph_types:` at the start of a line, alone or with `[]`; below them entries whose first key stands after `  - ` and whose other keys stand after four spaces; a value on one line, in quotes when YAML would give it another meaning. It SHALL refuse anything else with the number of the line and exit with 2, also where YAML would read it, and a key written twice in one entry among it.
6. The words of the help and of a message about a wrong argument differ, and an option of the Swift command cannot be shortened. The value of an option that begins with `-` and is a negative number, as in `--jsonl -5`, or holds a space, is the name of a file for the Python; the Swift command exits with 2. Both take `--jsonl=-5`.
7. Each follows the version of Unicode it was built with, so a character added to Unicode later than one of them can be written in a message in two ways.

#### Scenario: A change to one validator

- **WHEN** a change alters what one of the two prints for a case of the test and leaves the other as it was
- **THEN** the test fails

##### Example: the two validators print the same

- **GIVEN** three propositions A, B and C in one paragraph, where the record of B hangs on A by `Consequence`, the record of C is missing, and a record names `stray`
- **WHEN** both validators run on them
- **THEN** both print `[FAIL] S1 records-cover-ledger (2 problem(s))` and `[FAIL] S2 paragraph-trees (1 problem(s))` with the same lines below them, and exit with 1

##### Example: the two validators on generated articles

- **GIVEN** 250 articles made from fixed seeds, each with none, a few or many of these faults: rows retired or sharing an id, records missing, extra, repeated or out of order, and a value of the wrong type or outside the vocabulary in any field that a rule reads
- **WHEN** both validators run on each, with `--format text` and with `--format json`
- **THEN** they print the same bytes and exit with the same code, and the cases reach each of the nine rules and each of the three exit codes

##### Example: where the two validators differ

- **GIVEN** a `structure.json` with the lines `{`, ` "a": 1`, and ` "b": 2}`
- **WHEN** the Swift command runs on it
- **THEN** it prints nothing on standard output, says `error: structure.json: invalid JSON at line 3` on standard error, and exits with 2
