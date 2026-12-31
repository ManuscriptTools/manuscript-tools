## MODIFIED Requirements

### Requirement: One skill runs every validator

`propositions:prop-validate` SHALL run, on the files that exist and in this order, ten checks of the plugin's command-line tool: the ledger validator `propositions validate ledger`, `cite-order`, the structure validator `validate structure`, `outline check`, the validator of verification records `validate verification`, `overlap`, `placement`, `placeholders`, `single-sentence-paragraphs` and `symbol-order`. Where the launcher answers that the tool is not installed (exit 3), and only then, it SHALL run the Python versions of the ledger validator, the structure validator and the validator of verification records, say in the report that it did and what they leave out, and report each of the other seven as not checked. It SHALL report each rule as the validator reports it, and SHALL change no file. No other skill SHALL be the place a user is sent to validate a file; a skill that needs a validator before it writes SHALL run that validator itself as a gate.

#### Scenario: The verification records are validated

- **WHEN** `propositions:prop-validate` runs in a ledger directory that holds `verification.jsonl`
- **THEN** `propositions validate verification` is run on it and its result is in the report

#### Scenario: A missing file is reported as not present

- **WHEN** `propositions:prop-validate` runs in a ledger directory with no `structure.json`
- **THEN** the report says that the structure sidecars are not present, the structure validator is not run, and the other validators still run

##### Example: what runs for which files

| Files in the ledger directory | Validators run |
| ----------------------------- | -------------- |
| `main.jsonl`, `_meta.json` | ledger validator, `cite-order`, `overlap`, `placeholders`, `single-sentence-paragraphs`, `symbol-order` |
| the above and `structure.json`, `discourse.jsonl` | the above, the structure validator and `placement` |
| the above and `verification.jsonl` | the above and the verification validator |

#### Scenario: The tool is not installed

- **WHEN** `propositions:prop-validate` runs where the launcher prints `propositions: NOT RUN` and exits with 3
- **THEN** the ledger, the sidecars and the verification records are checked by the Python versions, the report says so, and it names the other seven checks as not checked, with the reason
