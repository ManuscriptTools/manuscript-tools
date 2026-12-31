## MODIFIED Requirements

### Requirement: The Swift command and the coverage script answer alike

The coverage check is written twice: in `plugins/propositions/scripts/check-extraction-coverage.py`, which the skills run as a gate, and in `propositions validate coverage` of the Swift package, which `propositions:prop-status` runs for its report. For the same files and the same `--tex`, `--lines`, `--jsonl`, `--main` and `--format` the two SHALL print the same bytes on standard output and on standard error, and exit with the same code. A test SHALL run both on the same cases, listed and generated, and compare them, and SHALL compare the two normalizations character by character, with the place in the source of each. The script takes no new feature; a bug fixed in one is fixed in the other in the same change.

These are the differences, and the list is closed:

1. For a line of the ledger that is not JSON, the Swift command says `invalid JSON` and does not add the parser's own words.
2. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift command.
3. A file that is not UTF-8, or that the system refuses, stops the Swift command with one line on standard error, `error: cannot read <file>: <reason>`, and exit code 2. The script stops there with a traceback and exit code 1, which reads as uncovered text.
4. The words of the help and of a message about a wrong argument differ, an option of the Swift command cannot be shortened, and a value that begins with `-` is taken only when it is joined to its option with `=`.
5. A line number in a `location` that does not fit in 64 bits is not read by the Swift command, so that the proposition is no candidate.
6. Each follows the version of Unicode it was built with, for which characters are letters, digits and white space.
7. A file name in a `location` and the name given to `--tex` that differ only in how an accented letter is composed (one character, or a letter and a combining mark) are one file to the Swift command, as they are on a Mac, and two to the script, which does not take the proposition for a candidate.

#### Scenario: A change to one version

- **WHEN** a change alters what one of the two prints for a case of the test and leaves the other as it was
- **THEN** the test fails

##### Example: the two coverage checks print the same

- **GIVEN** manuscripts with covered text, a dropped clause, a paraphrase, equal distances, floats, step headings, layout commands, comments, line ends of three kinds, a second file, and ranges that are wrong; 250 manuscripts put together at random from pieces of LaTeX; and the manuscripts of `tests/fixtures/_smoke_tests`
- **WHEN** both versions run on each
- **THEN** standard output, standard error (without the words of the JSON parser) and the exit code are the same

##### Example: the normalization of the coverage check in both languages

- **GIVEN** the pieces of LaTeX, 800 texts put together from them, and the fixtures
- **WHEN** both languages normalize each
- **THEN** the text and the place of each of its characters in the source are the same

##### Example: where the two coverage checks differ

- **GIVEN** a ledger whose line 1 is `{oops`, one whose line 1 holds `NaN`, and a manuscript file with the byte `0xe9` alone
- **WHEN** the Swift command runs on each
- **THEN** it says `error: main.jsonl line 1: invalid JSON`, `error: nan.jsonl line 1: invalid JSON` and `error: cannot read latin.tex: 'utf-8' codec can't decode byte 0xe9 in position 1: invalid continuation byte`, prints nothing on standard output, and exits with 2
