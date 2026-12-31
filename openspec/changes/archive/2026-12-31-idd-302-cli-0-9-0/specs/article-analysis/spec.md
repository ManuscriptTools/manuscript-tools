## MODIFIED Requirements

### Requirement: Reading the state and running the next step are two skills

`propositions:prop-status` SHALL determine the state, produce the read-out and the report, write nothing to the manuscript, the ledger, the sidecars or the outline files, and invoke no other skill. In state `ready`, or when the author asks whether the article is sound, it SHALL also run the checks of the obligations table with `--report` into its stage directory and then `propositions obligations`, and report what that command says and nothing more: whether the article is sound, the entries that failed, and those that are unverified by what is missing (no check yet, a reading or a record, the judgment of a warning). Where the tool is not installed it SHALL say that this was not computed. `propositions:prop-all` SHALL determine the state by the same procedure, act on it as the requirement "Each state has one action" says, and end with the same read-out. The two skills SHALL read the procedure that determines the state from one file of the plugin, so that on the same files they report the same state.

In the other requirements of this specification, "the skill" is `propositions:prop-all` where the requirement is about acting on a state, stopping, or the steps that run only on request. It is both skills where the requirement is about determining the state, judging coverage, what the article owes, writing nothing, or the read-out.

#### Scenario: Asking for the state changes nothing

- **WHEN** `propositions:prop-status` runs on a manuscript whose state is `ledger-incomplete`
- **THEN** it reports that state and names the skill that would run next, invokes no skill, and every file of the manuscript, the ledger, the sidecars and the outline is unchanged

#### Scenario: Both skills report the same state

- **WHEN** `propositions:prop-status` and `propositions:prop-all` each determine the state of the same ledger directory and main file
- **THEN** both name the same state

##### Example: one manuscript, two skills

| Files present | `prop-status` reports | `prop-all` does first |
| ------------- | --------------------- | --------------------- |
| a main file and no `_meta.json` | `no-ledger` | invokes `propositions:prop-onboard` |
| a ledger that fails `validate-propositions.py` | `ledger-invalid` | stops and points to `propositions:prop-validate` |
| a valid, fully covered ledger and no `structure.json` | `no-structure` | invokes `propositions:prop-annotate` |

#### Scenario: A ready article is not sound yet

- **WHEN** `propositions:prop-status` runs on a manuscript in state `ready` for which `propositions obligations` exits with 1
- **THEN** the report says that the article is not sound, names each failed entry with its units and the unverified entries by what is missing, and the reports are in the stage directory
