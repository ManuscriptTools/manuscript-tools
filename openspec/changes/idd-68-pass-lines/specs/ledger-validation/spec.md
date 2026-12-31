## ADDED Requirements

### Requirement: A pass line says no more than the rule looked at

R9, R11 and R12 can pass over a proposition: R9 one whose environment it does not find, R11 and R12 one without the field. Their pass lines SHALL say what was not found and SHALL NOT say that all propositions have the property, in both ledger validators.

#### Scenario: A proposition without a claim type or an evidence class

- **WHEN** a ledger of a schema version from 1.2 to 1.9 has a proposition without `claim_type` and without `evidence_class`, and every other proposition has values of the profile
- **THEN** the lines of R11 and R12 begin with `[PASS]`, and neither says "all props"

##### Example: the pass lines

| Rule | Profile | Words after the name of the rule |
|---|---|---|
| R9 | any | `no prop found outside its declared theorem-like env boundaries (<n> envs checked)` |
| R11 | default | `no evidence_class outside the canonical set (verified/derived/hypothesized/conventional/open)` |
| R11 | another | `no evidence_class outside profile '<name>'` |
| R12 | default | `no claim_type outside the canonical set (12-element enum per SCHEMA.md)` |
| R12 | another | `no claim_type outside profile '<name>'` |
