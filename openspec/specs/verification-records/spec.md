# verification-records Specification

## Purpose

Record verdicts that external verification methods (proofread, Lean, exact certificates, CAS, cross-model re-derivation, human review) reach about individual ledger propositions, in a sidecar kept separate from the ledger, so several methods can be recorded side by side and checked mechanically.

## Requirements

### Requirement: Verification record format

A verification record SHALL be one JSON object per line in a sidecar file `verification.jsonl` placed next to the ledger's `main.jsonl`. Each record SHALL describe one verification method's verdict on one proposition. A record SHALL contain `prop_id` (a string), `method` (a string), `status` (a string), and `checked_at` (a `YYYY-MM-DD` date string). A record MAY contain `evidence_ref` (string), `evidence_snapshot` (string), `tool` (object with `name` and optional `version`), `checker` (string), `notes` (string), and the fields of the requirement "A record says what it counts for". Adding `verification.jsonl` SHALL NOT require a change to the ledger format or to `validate-propositions.py`.

#### Scenario: Several methods on one proposition

- **WHEN** a proposition has been checked by proofread and by Lean
- **THEN** `verification.jsonl` holds two records with the same `prop_id` and different `method` values, and both are valid

#### Scenario: Ledger untouched

- **WHEN** a `verification.jsonl` file is added next to a ledger
- **THEN** `validate-propositions.py` results for that ledger are unchanged


<!-- @trace
source: add-verification-records
updated: 2026-12-03
code:
  - plugins/propositions/scripts/validate-verification.py
tests:
  - tests/test_verification_records.py
-->

---
### Requirement: Method and status vocabulary

`method` SHALL be one of `proofread`, `lean`, `exact_certificate`, `cas`, `cross_model`, `human`, or a custom value that is `x-` followed by at least one character. `status` SHALL be one of `supported`, `refuted`, `partial`, `unresolved`, `not_attempted`.

#### Scenario: Custom method accepted

- **WHEN** a record has `method` equal to `x-monte-carlo`
- **THEN** the validator accepts the method value

#### Scenario: Unknown method rejected

- **WHEN** a record has `method` equal to `leanprover`
- **THEN** the validator reports an error naming the record's line and the allowed values


<!-- @trace
source: add-verification-records
updated: 2026-12-03
code:
  - plugins/propositions/scripts/validate-verification.py
tests:
  - tests/test_verification_records.py
-->

---
### Requirement: Validator checks

`validate-verification.py` SHALL take the sidecar path and the ledger path and SHALL report, per record line: malformed JSON or missing required keys (V1); a `prop_id` not present in the ledger (V2); a `method` or `status` outside the vocabulary (V3); a `checked_at` that is not a valid `YYYY-MM-DD` date (V4); a record whose `status` is not `not_attempted` but has no non-empty `evidence_ref` (V5). It SHALL warn on duplicate records with the same `prop_id`, `method`, and `evidence_ref` (V6). It SHALL exit 0 when there are no errors, 1 when there is at least one error, and 2 on usage or I/O errors. A date is four digits, two digits and two digits with hyphens between them that name a day of the calendar; no other form that Python's `date.fromisoformat` accepts, such as the ISO week date `2026-W01-1`, is one. A ledger line that is valid JSON but not an object is an input error: the run exits with 2 and names the line of the file. So does every other script of the plugin that reads the ledger with this validator's loader: `validate-propositions.py`, `proofread-to-verification.py`, `validate-structure.py`, `structure-state.py`, `structure-explain.py`, `structure-links.py`, `structure-metrics.py` and `build-link-catalog.py`. An entry that is no object in the old single-file ledger, which `validate-propositions.py --json` reads, is an input error too: the run exits with 2 and names the position of the entry, counted from 0.

##### Example: a line that is no object, read by another script

- **GIVEN** a ledger whose lines are a comment, an empty line, a proposition and `5`
- **WHEN** `validate-propositions.py`, `validate-structure.py` or `structure-state.py` reads it
- **THEN** it exits with 2 without a traceback and says that line 4 is not a JSON object

##### Example: dates and ledger lines the validator refuses

- **GIVEN** a record whose `checked_at` is `2026-W01-1`, `2026-02-30`, `2026-1-01` or `2026-01-01T`, and, in other runs, a valid record and a ledger with a line `5`, `true`, `null`, `"identity"` or `["id"]`
- **WHEN** the validator runs
- **THEN** it reports V4 for each of the dates, and exits with 2 without a traceback for each of the ledger lines

#### Scenario: Dangling proposition id

- **WHEN** a record's `prop_id` does not match any `id` in `main.jsonl`
- **THEN** the validator reports V2 for that line and exits 1

#### Scenario: Evidence required for a verdict

- **WHEN** a record has `status` `supported` and no `evidence_ref`
- **THEN** the validator reports V5 and exits 1

#### Scenario: Not attempted needs no evidence

- **WHEN** a record has `status` `not_attempted` and no `evidence_ref`
- **THEN** the validator reports no V5 finding

##### Example: an entry of the old single-file ledger that is no object

- **GIVEN** a file `main.json` whose `propositions` hold one valid proposition and then `5`, `null`, `"id"` or `["id"]`
- **WHEN** `validate-propositions.py --json main.json` runs
- **THEN** it exits with 2 and says `prop at index 1 is not a JSON object`

---

<!-- @trace
source: add-verification-records
updated: 2026-12-03
code:
  - plugins/propositions/scripts/validate-verification.py
tests:
  - tests/test_verification_records.py
-->

---
### Requirement: Cross-method disagreement report

`validate-verification.py` SHALL list every proposition for which one method's latest record is `supported` while another method's latest record is `refuted` or `partial`. For each such proposition it SHALL name the methods and statuses involved. Disagreements SHALL be reported as warnings, not errors. The command `propositions validate verification` does not print this warning: a proposition with such a disagreement is one that its finding `not-refuted` names, with every method and its verdict, when the proposition is not retired and no other one has its id.

#### Scenario: Lean supports, proofread finds a problem

- **WHEN** a proposition's latest `lean` record is `supported` and its latest `proofread` record is `partial`
- **THEN** the report lists that proposition with `lean=supported` and `proofread=partial`, and the exit code is not raised by this finding

#### Scenario: Latest record wins within a method

- **WHEN** a method has two records for one proposition, an older `refuted` and a newer `supported` (by `checked_at`)
- **THEN** only the newer record is used for the disagreement report


<!-- @trace
source: add-verification-records
updated: 2026-12-03
code:
  - plugins/propositions/scripts/validate-verification.py
tests:
  - tests/test_verification_records.py
-->

---
### Requirement: Proofread checklist conversion

`proofread-to-verification.py` SHALL read a `.proofread/<file>.md` checklist and the ledger, and SHALL emit one `method=proofread` record per checklist line of the form `- [<mark>] **P<seq>** \`<uuid>\` ... — "<text snippet>" ...`. The mapping SHALL be `[x]` or `[X]` to `supported`, `[~]` to `partial`, `[-]` to `not_attempted`; a line whose mark is `[ ]` SHALL be skipped, whatever follows the mark; any other content of the brackets, of whatever length, none and further brackets included, SHALL cause a non-zero exit naming the line and the mark, a character that cannot be printed written as `\x` and its code. The date the records get, `--checked-at`, SHALL be a date as the validator takes it; with any other value the converter exits with 2 and writes nothing. Each walked line SHALL carry a quoted text snippet after a dash (em dash, en dash or hyphen; straight or curly quotes); a walked line without one SHALL cause a non-zero exit naming the line. A line SHALL resolve only when its backticked id is a full UUID present in the ledger and that prop's `text` starts with the snippet, each run of white space, line breaks included, taken as one space in both and none at the ends. A snippet that was cut before its white space was joined SHALL match as well as one that was cut after. A line of the checklist SHALL end only at a line end of the file (LF, CR or CRLF), and not at another character that counts as white space. When a walked entry begins inside a line, after such a character (U+000B, U+000C, U+001C to U+001E, U+0085, U+2028 or U+2029), the converter SHALL name the line and the character and write no record, with or without `--allow-unmatched`, because the entry would otherwise give no record and no word of it. A line whose backticked id is shorter than a full UUID SHALL NOT be resolved by any means. The view ordinal `P<seq>` SHALL NOT be used to resolve a line. A line with more than one candidate SHALL cause a non-zero exit naming the line with no records written. A line with no candidate, or a line with only a short id prefix, SHALL do the same by default; with `--allow-unmatched` it SHALL be skipped and listed on stderr instead. `evidence_ref` SHALL be the checklist path with the line number. A checklist under `.proofread/ledger/`, the one of the second walk of an empirical section, SHALL be refused with exit code 2 and no record: a record of this script does not say which walk it came from. `propositions records proofread` SHALL refuse it in the same words when neither an option nor a note names the walk.

#### Scenario: Clean walk becomes supported

- **WHEN** a checklist line is `- [x] **P012** \`019e2fbe-7c1a-7d3e-9b2f-4a5c6d7e8f90\` [claim] ... — "Suppose ..."` and it resolves to one ledger id
- **THEN** the output contains a record with that full `prop_id`, `method` `proofread`, `status` `supported`, and `evidence_ref` pointing at that checklist line

##### Example: marks that are no mark

- **GIVEN** a checklist whose first line has the mark `[ok]`, `[]`, `[?]`, `[xx]`, `[done by hand]`, `[[x]]` or `[x]]` and is otherwise a walked line, and whose second line is walked with `[x]`
- **WHEN** the converter runs
- **THEN** it names line 1 and its mark, writes no record, and exits with a code other than 0

##### Example: a date the converter refuses

- **GIVEN** a checklist with one walked line
- **WHEN** the converter runs with `--checked-at 2026-W01-1`, `2026-02-30` or `20260925`
- **THEN** it names the value, writes no record, and exits with 2

#### Scenario: Short prefix is never resolved

- **WHEN** a line carries only an 8-character prefix, even with a snippet equal to one ledger prop's whole text
- **THEN** the line is not resolved; the script reports that the checklist must be regenerated with full ids

#### Scenario: Ambiguous line aborts

- **WHEN** the line's full id appears on two ledger props whose texts both start with the snippet
- **THEN** the script exits non-zero, names the line, and writes no output, with or without `--allow-unmatched`

#### Scenario: Position never decides

- **WHEN** a line's snippet cannot be read, or two candidates remain and the line's `P<seq>` matches one of them
- **THEN** the script exits non-zero and writes no output; it does not pick a candidate by ordinal

#### Scenario: Rewritten text is skipped only on request

- **WHEN** a line's snippet matches no ledger prop because the text was rewritten after the checklist was generated
- **THEN** the script exits non-zero by default, and with `--allow-unmatched` skips that line, lists it on stderr, and writes the remaining records

##### Example: a line not walked yet that carries a note

- **GIVEN** a checklist whose first line begins `- [ ] [see the appendix] **P001**`, and whose second line is walked with `[x]`
- **WHEN** the converter runs
- **THEN** it exits with 0 and writes one record, for the second line

##### Example: white space in the text and on the line

- **GIVEN** a proposition whose text holds two spaces together, line breaks, a tab, a no-break space, U+2028 and a form feed, and is longer than 80 characters
- **WHEN** its walked line quotes the first 80 characters with the white space joined before the cut, joined after the cut, or with only the line breaks replaced
- **THEN** each of the three lines gives one record for that proposition, and a line whose snippet lacks one of the spaces gives none

##### Example: a character that is white space and no line end

- **GIVEN** a checklist whose first line quotes a snippet with U+2028, U+2029, a vertical tab, a form feed or U+0085 in it, and whose second line is walked
- **WHEN** the converter runs
- **THEN** it writes two records, whose `evidence_ref` end with `:L1` and `:L2`

##### Example: two entries on one line

- **GIVEN** a line that holds a checklist entry or a heading, then U+2028 or another of these characters, then an entry marked `[~]`
- **WHEN** the converter runs, with or without `--allow-unmatched`
- **THEN** it names the line and the character, writes no record, and exits with 1; when the second entry is marked `[ ]`, the first gives its record as usual

##### Example: the checklist of the second walk

- **GIVEN** one walked line in `.proofread/ledger/main.md`, `.proofread/main.md`, `.proofread/ledger.md` and `ledger/main.md`
- **WHEN** each is converted without an option that names a walk
- **THEN** the first exits with 2 and writes no record, also when the converter runs in that directory with the path `main.md`, and each of the others gives one record; with `--reading ledger` the Swift command converts the first

##### Example: a line broken inside its quoted text

- **GIVEN** a walked line whose quoted text holds a line break, so that its closing quote is on the next line
- **WHEN** the converter runs, with or without `--allow-unmatched`
- **THEN** it names line 1 as a line without a quoted snippet, writes no record, and exits with 1

<!-- @trace
source: add-verification-records
updated: 2026-12-03
code:
  - plugins/propositions/scripts/proofread-to-verification.py
tests:
  - tests/test_verification_records.py
-->

---
### Requirement: Source support has a status

When a result of the `tschema-check` plugin is written as a verification record, its `status` SHALL follow from the claim's `source_support`: `attested` and `doc` give `supported`, `inferred` gives `partial`, and `unsupported` gives `unresolved`, because a source that is silent does not show the statement false. A `partial` stands against its proposition by "Which verdict counts", so a claim that its source only implies is one that `not-refuted` names. The difference between `attested` and `doc` stays in the record: `evidence_ref` names the source, and `notes` says when it is not the primary one. `method` is the custom value `x-source-check`. `docs/VERIFICATION.md` and the format document of the plugin `tschema-check` SHALL both state the mapping.

No tool finds the propositions of these records. `propositions records verdicts --method x-source-check` writes them for verdicts that name their propositions. A record names a proposition of a ledger by its full id, and a claim of `tschema.jsonl` holds no such id: its own `id` is not one of a ledger, and its `text` and `location` belong to the checked document. A tool SHALL NOT find the proposition by comparing texts.

#### Scenario: A source that is silent

- **WHEN** a claim whose `source_support` is `unsupported` is written as a verification record
- **THEN** the status is `unresolved` and not `refuted`

##### Example: the status of each source_support

| `source_support` | `status` |
|---|---|
| `attested` | `supported` |
| `doc` | `supported` |
| `inferred` | `partial` |
| `unsupported` | `unresolved` |

---
### Requirement: A record says what it counts for

A record MAY have these further fields. A record without them stays valid, and `validate-verification.py` passes over them.

- `read_at`: the date of the reading, `YYYY-MM-DD`, not after `checked_at`. For a record that a converter makes, `checked_at` is the day of the conversion.
- `reader`: an object with `model`, a non-empty string, and optionally `run`, a non-empty string that names the session or the job.
- `covers`: a non-empty list of check ids, each once: the checks the reading did. A check id has the form `<source>:<name>`; one whose source is `proofread` is a layer of the proofread walk or one of the readings of the specification `obligation-readings`, which a record covers one at a time. The derivation walk and the empirical walk are told apart by it.
- `inputs`: a non-empty list of objects with `kind`, `ref` and `sha256`, no two with the same `kind` and `ref`. `kind` is `proposition` (`ref` is `prop_id` or an id in `concerns`), `cited_proposition`, `manuscript`, `artifact` or `sidecar`. For the last three `ref` is a path from the directory that holds the ledger, never absolute, and `sha256` that of the bytes of the file.
- `judges`: an object with `check`, a check id, and `finding`, a non-empty string: the warning that this record judges. A record with `judges` has no `covers`.
- `supersedes`: a non-empty list of record digests: the records this one replaces.
- `concerns`: a non-empty list of further proposition ids the verdict is about, without `prop_id`.

The digest of a JSON object SHALL be the SHA-256 of its canonical form in UTF-8: the keys of every object sorted by code point, a key written twice once with its last value, no white space outside strings, numbers as they are written, and in strings only `"`, `\` and the characters below U+0020 escaped (`\b`, `\t`, `\n`, `\f`, `\r`, `\u00xx`). The digest of a proposition is that of its row in the ledger without the keys `location`, `notes` and `cited_by_inferred`, which hold where the text stands, a note, and a list that other propositions fill. The digest of a record is that of the whole record, so a record written before these fields existed has one too.

The fields make a record comparable with the files, the reader and the run it names. They are no proof against forgery. A record is about one proposition: a verdict on an article or a section has no record, because `prop_id` is required and names a proposition of the ledger, and a reader of the earlier format would attach such a verdict to the proposition it names.

#### Scenario: Two walks of one proposition

- **WHEN** a proposition has a `proofread` record that covers `proofread:L1` to `proofread:L5` and one that covers `proofread:E1` to `proofread:E10`
- **THEN** each says which walk it comes from, and both are valid

##### Example: a check that no reading does

- **GIVEN** records that cover `proofread:contradiction`, `proofread:structure`, `proofread:interpretation`, `proofread:profile`, `proofread:data-class` and `proofread:motivation`, and one that covers `proofread:mood`
- **WHEN** `propositions validate verification` runs
- **THEN** it reports V1 for the last only, and the checks it accepts from the source `proofread` are those that the obligations table names, and those that wait for the plugin to run the version that knows them

##### Example: the records of a reading, written by hand

- **GIVEN** the records that `docs/READINGS.md` shows, with all the fields
- **WHEN** `validate-verification.py` and `propositions validate verification` run on them
- **THEN** both exit with 0 and report none of V1 to V6

##### Example: the digest of a proposition

- **GIVEN** a ledger row whose keys stand in any order, with text outside ASCII, control characters, nested objects and the keys `location` and `notes`
- **WHEN** its digest is computed by the command and, from this description, by a program in another language
- **THEN** the two are the same, and they do not change with `location` or `notes`

##### Example: the digest of a proposition with standard tools

- **GIVEN** the `jq` command line that `docs/VERIFICATION.md` gives
- **WHEN** it runs on a ledger
- **THEN** the SHA-256 of what it prints is the digest of the proposition


<!-- @trace
source: idd-84-141-201-locators-and-motivation
updated: 2026-12-31
code:
  - Sources/PropositionsKit/ObligationChecks.swift
  - Sources/PropositionsKit/OutlineCheck.swift
  - Sources/PropositionsKit/OutlineLocators.swift
  - Sources/PropositionsKit/VerificationRecords.swift
  - plugins/flow/README.md
  - plugins/propositions/agents/outline-checker.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/READINGS.md
  - plugins/propositions/docs/VERIFICATION.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - plugins/propositions/skills/prop-proofread/SKILL.md
  - tests/PropositionsKitTests/ComparisonGroupsTests.swift
  - tests/PropositionsKitTests/FlowWritingOrderDocsTests.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationOutcomesTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
  - tests/PropositionsKitTests/OutlineTests.swift
-->

---
### Requirement: Which verdict counts

One function of `PropositionsKit` SHALL say which verdicts on a proposition count now, and every tool that reads verdicts uses it. Verdicts are kept apart by proposition, by method and by reading, which is the set of checks in `covers`; a record with `judges` is kept apart by the check and the finding it judges. Within one of these:

1. A record that another record with a verdict names in `supersedes` is replaced, and stays replaced when that other record is itself replaced or goes out of date.
2. `unresolved` and `not_attempted` are no verdicts: they do not count and they replace nothing.
3. A record with an input whose digest is not the present one, or that names a proposition no longer in the ledger, is out of date and does not count.
4. Of the records that have none of `covers`, `inputs`, `supersedes` and `judges` only the latest verdict counts: the greatest `checked_at`, and on the same day the later line. The latest is picked before the replaced records are left out, so an earlier one does not come back when the latest is replaced. Nothing else goes by date.
5. Of the verdicts that are left the unfavourable one stands: `refuted`, then `partial`, then `supported`.

A verdict is current when a record that carries it has inputs, its own proposition among them, that are all as they were read. A record that does not show this, because it has no inputs or because a file it names cannot be read, still counts when it is unfavourable; when it is `supported`, the function says that the verdict is not shown to be current.

An out-of-date `refuted` or `partial` is settled by a current record that carries the verdict only when that record lists in `inputs` every input, by `kind` and `ref`, that the out-of-date one lists. Otherwise nothing shows that what was found wrong was read again, and the function names the out-of-date record as one that is not settled.

#### Scenario: A walk of the derivation does not hide a walk of the data

- **WHEN** an empirical walk recorded `refuted` and a later derivation walk of the same proposition recorded `supported`
- **THEN** the verdict of the empirical walk stands

##### Example: which verdict counts

| Records of one proposition, in the order of the file | Stands against it |
|---|---|
| `cas` `refuted`, then `cas` `supported` on a later day, both without the further fields | nothing |
| `cas` `refuted`, then `cas` `not_attempted` on a later day | the first |
| derivation walk `refuted`, then `supported`, on the present inputs | the first |
| the same, and the second names the first in `supersedes` | nothing |
| derivation walk `refuted` on inputs that have changed, then `supported` on the present ones | nothing |
| `proofread` `partial` without the further fields, then a derivation walk `supported` that does not name it | the first |
| `proofread` `refuted`, then `supported` on a later day, both without the further fields, then a derivation walk `supported` that names the second in `supersedes` | nothing |

##### Example: a current verdict that leaves out what was found wrong

- **GIVEN** an empirical walk `refuted` whose inputs are the proposition and a model that has changed since, and a later one `supported` that lists only the proposition
- **WHEN** the command runs
- **THEN** it prints `[set-aside]` for the proposition and no `[not-refuted]` line, and the rule `not-refuted` of the report skips the proposition; when the later record also lists the model as it is now, or names the first in `supersedes`, there is no `[set-aside]` line and the proposition is examined

---
### Requirement: The command that validates verification records

`propositions validate verification --records <file> --ledger <file>` SHALL make the checks V1 to V6 of `validate-verification.py`, and these:

- V1, an error: a field of the requirement "A record says what it counts for" that is not of its form. Also a `supersedes` on a record whose status is no verdict, and one that names no record of the file, a record of another proposition or method, a record that covers a check this one does not, or one that judges another finding.
- V2, an error: an id in `concerns` that is not in the ledger. V4, an error: a `read_at` that is no date or is after `checked_at`.
- `stale`: an input whose digest is not the present one, a proposition that is no longer in the ledger, or a file that cannot be read. It is a note, not an error.
- `same-model`, a warning: a `cross_model` record whose `reader.model` is that of a `proofread` record on the same proposition that shares a check with it (or, like it, has no `covers`) and is neither replaced nor out of date.
- `not-refuted`, a warning on a proposition that is not retired: a verdict of some method by some reading, a judgement on a warning excepted, that counts by "Which verdict counts" is `refuted` or `partial`. The line names every verdict on the proposition, and the records that stand against it with their digests. It takes the place of the disagreement warning.
- `set-aside`, a note on a proposition that is not retired: a verdict against it is out of date, and no current one that lists the same inputs stands instead. The line names the records. It is no finding of the report, where it is the reason for which `not-refuted` skips the proposition.

For V6, two records of which one has any of the further fields are duplicates only when nothing in them differs. A record with an error is not used by the last four. They do not change the exit code, which is 0 without errors, 1 with at least one, and 2 when a file cannot be read or an argument is wrong.

With `--report <file>` the command SHALL write the report of the specification `check-report`, with the nine rules `V1` to `V6`, `stale`, `same-model` and `not-refuted`. The units of the first eight are the lines of the records that are not blank, and those of the last the propositions of the ledger. That rule skips a proposition that is retired, one whose id is not a string or is empty, one that shares its id with another one, one about which a record with an error may hold a verdict, and one against which only an out-of-date verdict stands and on which its reading has no current one that lists the same inputs. In the report of a run that stops with 2, every rule SHALL have `not_run` with the reason.

##### Example: an input that has changed

- **GIVEN** a `refuted` record whose inputs are its proposition, a proposition it cites and the file `../main.tex`
- **WHEN** the `claim_type` of the proposition, the text of the cited one or the file changes, or the cited one is no longer in the ledger
- **THEN** the command prints one line `[stale]` that names the input, one line `[set-aside]` that names the proposition, and no `[not-refuted]` line; when only `location` or `notes` changes it prints neither a `[stale]` line nor anything else about it; when the file is gone it says so and the refutation stands

##### Example: a second reading by the same model

- **GIVEN** a `proofread` record by the model `m1` that covers L1 to L5
- **WHEN** a `cross_model` record of the same proposition covers L4 and names the model `m1`
- **THEN** the command prints `[same-model]` with the line of the second record; with `m2`, with no `reader`, or with a record that covers only E1 to E10 it does not

##### Example: fields that are not in the format

- **GIVEN** records with `"covers": []`, `"covers": ["proofread:L6"]`, an input of the kind `file`, an input with an absolute path, `"read_at": "2026-02-30"`, a `reader` without `model`, `judges` without `finding`, and `supersedes` with a digest that no record has
- **WHEN** the command runs on each
- **THEN** it reports V1, or V4 for the date, exits with 1, and does not use the verdict of the record

##### Example: a record that cannot replace the one it names

- **GIVEN** a `refuted` record of an empirical walk
- **WHEN** a record of a derivation walk, one of another method, one of another proposition or one with the status `unresolved` names it in `supersedes`
- **THEN** the command reports V1 on that record, and the refutation stands

##### Example: the report of a run

- **GIVEN** a `refuted` record on the first of three propositions whose manuscript has changed since, a `not_attempted` record and a `cross_model` record without `reader` on the second
- **WHEN** the command runs with `--report`
- **THEN** `not-refuted` skips the first proposition because the verdict against it is about an earlier version, examines the second, and has nothing to compare for the third; `stale` skips the two records without inputs; and `same-model` skips the `cross_model` record because it names no model

---
### Requirement: The converter records the reading

`propositions records proofread --checklist <file> --ledger <file>` SHALL convert a checklist as the requirement "Proofread checklist conversion" says, with the options of `proofread-to-verification.py`. With `--reading` it SHALL add to each record `covers`, L1 to L5 for `derivation`, E1 to E10 for `empirical` and L1, L2, L3 and L5 for `ledger`, and `inputs`: the proposition, for the first and the last the propositions it cites, the files given with `--input <kind>=<path>`, and for `empirical` with `--artifact-root <directory>` the files in the `artifacts` of the proposition. `--read-at` adds `read_at`, and `--model` and `--run` add `reader`. A record for the mark `[-]` has no `inputs`, and what its proposition cites is not looked up.

A checklist MAY state the same in one line `<!-- proofread-record: {…} -->`, a JSON object whose keys are among `reading`, `read_at`, `reader`, `inputs` (files only) and `ledger_sha256`. An option that says something else, and a file given with `--input` that has another digest than the note gives, stop the run with 2. When the ledger does not have the digest `ledger_sha256`, the run stops with 2 unless `--read-ledger <file>` gives a ledger that has it; the digests of the propositions are then taken from that ledger. When neither the note nor `--read-ledger` says which ledger was read, the command says on standard error that nothing shows it. A file given with `--input` or found through `--artifact-root` is recorded with its present digest; one that the note does not list is named on standard error, because nothing shows that it is as it was read. A checklist with a `[E6: …]` note on a walked line is refused for a reading that is not `empirical`. For the reading `empirical` a walked line without such a note is refused: the walk of E1 to E10 writes it on each line it reads, and a checklist without it is of the earlier walk, which read E1 to E7, or of another one. A line marked `[-]` needs none. A note that is not in the form stops the run with 1.

##### Example: the records of a derivation walk

- **GIVEN** a checklist with an `[x]`, a `[~]` and a `[-]` line
- **WHEN** it is converted on 2026-09-26 with `--reading derivation --read-at 2026-09-25 --model m1 --run r7 --input manuscript=paper/main.tex`
- **THEN** each record has `checked_at` 2026-09-26, `read_at` 2026-09-25, the reader and the five checks; the first two list their proposition, those it cites and `../main.tex` as inputs and the third has none; and the validator calls the two stale after `main.tex` has changed; the command says on standard error that nothing shows that the ledger and `../main.tex` are as they were read

##### Example: the records of an empirical walk

- **GIVEN** a proposition whose `artifacts` name `output/model.rds`, and whose line ends with `[E6: compared]`
- **WHEN** its line is converted with `--reading empirical --artifact-root .`
- **THEN** the record lists the proposition and that file, by its path from the ledger's directory, and no cited proposition

##### Example: a checklist of the walk of seven layers

- **GIVEN** a checklist with one line, marked `[x]` or `[~]`, that has no `[E6: …]` note
- **WHEN** it is converted with `--reading empirical`, or with a note that gives this reading
- **THEN** the command names the line, writes no record, and exits with 1; without a reading it writes the record, which has no `covers`; and a line marked `[-]` is converted with `--reading empirical`

##### Example: a checklist that says what was read

- **GIVEN** a checklist whose note gives the reading, its date, the model, a file and the digest of the ledger
- **WHEN** it is converted without further options, then with `--reading ledger`, then after the ledger has changed, then with `--read-ledger` and a copy of the earlier ledger
- **THEN** the first and the last give the same records, and the other two stop with 2

##### Example: options the converter refuses

- **GIVEN** a checklist without a note
- **WHEN** it is converted with `--input` and no `--reading`, with an input of the kind `tex`, with an input that is not there, with `--run` and no `--model`, or with a `--read-at` that is no date or is after `--checked-at`
- **THEN** the command exits with 2 and prints no record

---
### Requirement: The Swift commands and the Python tools answer alike

`propositions validate verification` and `propositions records proofread` are ports of `validate-verification.py` and `proofread-to-verification.py`, which the skills run where the tool is not installed. For the same files, of the format without the further fields, and the same options the two SHALL print the same bytes on standard output and on standard error and exit with the same code. A test SHALL run both on the same cases and compare them. The Python tools take no new feature; a bug fixed in one is fixed in the other in the same change.

These are the differences, and the list is closed:

1. The Swift validator prints the lines `not-refuted` where the Python validator prints `[WARN] disagreement`. On a proposition that is retired, or that shares its id with another one, the Python validator prints a disagreement and the Swift one prints nothing; the report says that it was skipped.
2. The Swift tools read the fields of "A record says what it counts for" and the note of a checklist, and have the options that go with them. With such an option or note that names the walk, the Swift converter takes a checklist under `.proofread/ledger/`, which the Python one always refuses.
3. For a line that is not JSON the Swift tools say `malformed JSON` or `JSONL line <n> parse error` and do not add the parser's own words. For a file that cannot be read they name the path and do not add the system's own words; of a ledger that is not UTF-8 they say `the ledger is not UTF-8`.
4. `NaN`, `Infinity`, an escaped surrogate that has no partner, a value nested more than 512 deep and a number whose exponent has more than 15 digits are not JSON for the Swift tools. A whole number of more than 4,300 digits stops the Python tools with 2.
5. A ledger whose `id` is a list or an object is an input error for the Swift tools, which exit with 2; the Python tools stop with a traceback.
6. The words of the help and of a message about a wrong argument differ, and an option of the Swift commands cannot be shortened. Both exit with 2 on a wrong argument.

##### Example: the two validators print the same

- **GIVEN** record files with every kind of error, with characters that end a line only for Python, and 400 files made from a fixed start
- **WHEN** both validators run on them
- **THEN** apart from the lines `not-refuted` and `[WARN] disagreement` they print the same and exit with the same code, and each proposition of a disagreement line, none of them retired or with a shared id, has a `not-refuted` line

##### Example: a ledger that cannot be read

- **GIVEN** a ledger with a line `5`, one that starts with a byte-order mark, one with a line that is not JSON, one with a proposition without `id`, and one that holds only comments and propositions
- **WHEN** both validators and both converters read it
- **THEN** they exit with the same code and print the same, but for the words of Python's own parser

##### Example: the two converters print the same

- **GIVEN** checklists with every kind of mark, quote, dash and white space, some on a ledger that holds one proposition twice, and 200 made from a fixed start
- **WHEN** both converters run on them, also with `--allow-unmatched` and with `--checker`
- **THEN** they print the same bytes on both streams and exit with the same code

##### Example: dates the converters refuse

- **GIVEN** a checklist with one walked line
- **WHEN** both converters run with `--checked-at 2026-W01-1`, `2026-02-30`, `20260925` and `it's`
- **THEN** both exit with 2 and print the same message

<!-- @trace
source: idd-302-cli-0-9-0
updated: 2026-12-31
code:
  - docs/SCHEMA.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/READINGS.md
  - plugins/propositions/docs/SCHEMA.md
  - plugins/propositions/docs/STRUCTURE.md
  - plugins/propositions/docs/VERIFICATION.md
  - plugins/propositions/docs/skill-setup/article-state.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/hooks.json
  - plugins/propositions/hooks/run-cli.sh
  - plugins/propositions/skills/prop-all/SKILL.md
  - plugins/propositions/skills/prop-annotate/SKILL.md
  - plugins/propositions/skills/prop-extract/SKILL.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - plugins/propositions/skills/prop-onboard/SKILL.md
  - plugins/propositions/skills/prop-proofread/SKILL.md
  - plugins/propositions/skills/prop-reorganize/SKILL.md
  - plugins/propositions/skills/prop-status/SKILL.md
  - plugins/propositions/skills/prop-sync/SKILL.md
  - plugins/propositions/skills/prop-validate/SKILL.md
  - plugins/propositions/templates/ledger/_meta.template.json
  - tests/PropositionsKitTests/CheckingSkillsTests.swift
  - tests/PropositionsKitTests/ComparisonGroupsTests.swift
  - tests/PropositionsKitTests/CompositionSkillsTests.swift
  - tests/PropositionsKitTests/ConstructionSkillsTests.swift
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/LedgerSkillsTests.swift
  - tests/PropositionsKitTests/PropositionWalkTests.swift
  - tests/PropositionsKitTests/SchemaRangeTests.swift
  - tests/PropositionsKitTests/SkillShellTests.swift
-->

---
### Requirement: The command that records the verdicts of other methods

`propositions records verdicts --verdicts <file> --ledger <file> --method <method>` SHALL print one record for each verdict of a run of `lean`, `exact_certificate`, `cas`, `cross_model`, `human` or a method that begins with `x-`, and SHALL write no file. `proofread` is refused, because its records come from its checklist.

The file of the verdicts has one JSON object on each line that is not blank. Its keys are `prop_id`, `status`, `evidence_ref`, `evidence_snapshot`, `notes`, `inputs` (a list of `<kind>=<path>`, the kinds those of files), `supersedes` and `concerns`; another key, or a key twice, is refused. These too are refused: a `prop_id` that is not the whole id of a proposition of the ledger, whatever text or number the line gives, or that is the id of several lines of it or of the ledger of `--read-ledger`, and an id in `concerns` that is; a second verdict on one proposition; a status that is none; `not_attempted` or `partial` without `notes`; any other status than `not_attempted` without `evidence_ref`; `not_attempted` with `inputs` or `supersedes`; and a file with no verdict. The options are refused when `cross_model` has no `--model`, `human` no `--checker`, `--run` no `--model` or `--tool-version` no `--tool`, when `--covers` is given for another method than `cross_model` or is no list of checks that a reading can cover, each once, and when `--read-at` is after `--checked-at`, which is by default today in Taipei.

Each record SHALL have under `inputs` the proposition with its digest, the propositions of `concerns`, for `cross_model` the propositions that it cites, unless `--covers` names only checks other than L1 to L5, and the files of `--input` and of the verdict, each once. The file of the records is refused as one of them, because it changes when the record is appended. Each record is one line also for a reader that ends a line at U+0085, U+2028 or U+2029: these are escaped. A record with `not_attempted` has none, and no `reader`, `read_at` or `covers`. `--model` and `--run` give `reader`, never `tool`. With `--read-ledger` the digests of the propositions are taken from that ledger; without it the command says on standard error that nothing shows which ledger was checked, and it says so of the files too.

The records SHALL be judged by the checks of `propositions validate verification`, together with those of `--records`, by default `verification.jsonl` beside the ledger when it is there; a link there that leads to nothing stops the run. An error in one of them stops the run. One verdict that cannot be used stops the run, every such line is named on standard error, and nothing is printed. A `cross_model` record that names the model of the first reading, a duplicate, and a new record with an input that has changed already, as with `--read-ledger`, are named on standard error. So is a file of records whose last line has no line end.

For a new record that is `supported` or `partial` the command SHALL name on standard error each earlier `refuted` or `partial` record of the same method on the same proposition that no record replaces and that counts by "Which verdict counts", or that is out of date and unsettled, as `set-aside` of the validator has it once the new records are there: no present verdict by the same reading lists every input that it lists. The line gives the digest to write under `supersedes`, or says that the new record cannot replace it because the earlier one covers a check that this one does not. The command SHALL NOT add `supersedes` itself.

Exit codes: 0 the records were printed; 1 a verdict cannot be used; 2 a file cannot be read or an argument is wrong.

##### Example: the records of a run of Lean

- **GIVEN** a verdict file with a `supported`, a `partial` with notes and an `evidence_snapshot`, and a `not_attempted` with notes, and the options for the tool, the checker and one artifact
- **WHEN** the command runs with `--method lean`, what it prints is appended to the sidecar, and later the text of the first proposition changes
- **THEN** the first two records have the proposition and the artifact under `inputs`, without the propositions it cites, and the third has no `inputs`; the validator finds no error, reports the `partial`, and after the change calls the first record stale; with the earlier ledger given as `--read-ledger` the digest is the one of the earlier text

##### Example: the records of another model

- **GIVEN** a `proofread` record of the model `m1` that covers L1, and a verdict of another model whose reply is a file
- **WHEN** the command runs with `--method cross_model` without `--model`, with `--model m2 --covers proofread:L1`, and with `--model m1 --covers proofread:L1`
- **THEN** the first run stops with 2; the second prints a record with `reader`, `covers`, and under `inputs` the proposition, the one it cites and the reply; the third says that this is no second reading

##### Example: an earlier verdict that is against the proposition

- **GIVEN** an earlier `refuted` of `lean` without `inputs` and a new `supported`; the same with its digest under `supersedes`; an earlier `partial` on an earlier version, with and without a file that the new one does not list; an earlier `partial` that covers more; an earlier `refuted` that is followed by a later record of the earlier format; and one of another method
- **WHEN** the command runs on each
- **THEN** it names the first with its digest, and the validator still finds the `refuted` against the proposition once the records are appended; with `supersedes` it names nothing and the validator finds nothing; it names the `partial` with the file and not the one without; it says that the one that covers more cannot be replaced, out of date or not; and it names neither of the last two

##### Example: what is printed can be appended

- **GIVEN** verdicts whose notes and evidence hold U+0085, U+2028 or U+2029; a file of records whose last line has no line end; the same file given as an input; a link to nothing in its place; a ledger with one id on two lines; and `--covers proofread:interpretation`
- **WHEN** the command runs on each
- **THEN** it prints one line for each verdict and the validator takes what is appended; it says that a line end is missing; it refuses the input, the link and the id; and the last record has no cited proposition under `inputs`

##### Example: verdicts that cannot be used

- **GIVEN** a good verdict and after it one with a short prefix as `prop_id`, one on the same proposition, one with the status `proved`, one without evidence, one with blank evidence, a `not_attempted` without notes or with `inputs`, a `partial` without notes, one with the key `text`, one with a key twice, a `prop_id` that is a number, a line that is no object, `inputs` that is no list or has another kind, `supersedes` with an unknown digest, or `concerns` with an unknown id
- **WHEN** the command runs on each
- **THEN** it prints no record, names line 2 with the reason, and exits with 1

##### Example: options of the verdicts that are refused

- **GIVEN** one good verdict
- **WHEN** the command runs with `--method proofread`, with `--method Lean`, with a date that is none, with `--read-at` after `--checked-at`, with `--tool-version`, `--run` or `--covers` alone, with `--method human` and no or a blank `--checker`, with an `--input` without a kind or of a file that is not there, or with a `--records` or `--read-ledger` that is not there
- **THEN** it prints nothing on standard output, says why, and exits with 2; with `x-simulation`, and with `human` and a `--checker`, it exits with 0

<!-- @trace
source: idd-301-records-verdicts
updated: 2026-12-31
code:
  - Sources/PropositionsKit/ProofreadRecords.swift
  - Sources/PropositionsKit/VerdictRecords.swift
  - tests/PropositionsKitTests/VerdictRecordsTests.swift
  - tests/PropositionsKitTests/VerificationRecordsTests.swift
-->