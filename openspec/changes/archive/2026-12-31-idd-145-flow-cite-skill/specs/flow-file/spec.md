## ADDED Requirements

### Requirement: The files of a citation check stand in a directory of their own

`plugins/flow/docs/FLOW.md` SHALL say that `flow:flow-cite` keeps the files of a check under `citations/v<version>-<integer>/` of the flow, where the integer is one more than the largest of that version already there and 1 when there is none, and SHALL name them: `sections/<section>.md`, `works.json`, `answers/<section>.json`, `results.json`, `second/<section>.md` with `second/<section>-answer.md`, `report.md` and `decisions.json`. The files hold short passages of the works and no full text. A check is finished when an entry of `DECISIONS.md` that has its line `Applied:` names its directory in `Read as:`. A check is no reading: no line `Read again in:` names it, and it is not one of the conditions of a complete version.

#### Scenario: A second check of a version

- **WHEN** `citations/v3-1/` is there and the citations of version 3 are checked again
- **THEN** the files go to `citations/v3-2/`, and the first directory stays as it is

##### Example: the directory of the next check

| In `citations/` | Version | Directory |
| --------------- | ------- | --------- |
| nothing | 3 | `v3-1` |
| `v3-1`, `v3-3` | 3 | `v3-4` |
| `v3-1` | 4 | `v4-1` |
