## MODIFIED Requirements

### Requirement: Undeclared ledgers see unchanged validator output

For a ledger whose `_meta.json` has no `profile` field and whose source files contain no escaped percent sign `\%`, the validator's standard output and exit status SHALL be identical, character for character, to its output before profiles existed. For a ledger whose source contains `\%`, the only permitted differences SHALL be R1 and R13 findings that change because escaped percent signs are no longer treated as comments. This is about the change that introduced profiles. A later change to what the validator prints for every ledger, with or without a profile, is stated where it was made, and this requirement does not forbid it. The validator SHALL print the line `[INFO] profile: <value>` only when `_meta.json` declares `profile`.

#### Scenario: Regression on an existing mathematical ledger

- **WHEN** the validator runs on an existing mathematical ledger that declares no profile and whose source contains no `\%`, before and after the change that introduced profiles
- **THEN** the two outputs are byte-identical and the exit statuses are equal

#### Scenario: Declared profile is announced

- **WHEN** the validator runs on a ledger declaring `"profile": "empirical"` under schema 1.7
- **THEN** the output contains the line `[INFO] profile: empirical`
