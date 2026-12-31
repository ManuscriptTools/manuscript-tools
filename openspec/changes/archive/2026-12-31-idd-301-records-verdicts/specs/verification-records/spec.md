## ADDED Requirements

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
