## ADDED Requirements

### Requirement: The extraction prompt decides the recurring sentence patterns

`plugins/propositions/docs/EXTRACTION-PROMPT.md` SHALL hold, under "Claim types for sentence patterns that recur", a closed table that gives for each of nine patterns of sentences the `claim_type`, the `evidence_class` or that it is left out, what goes into `cites`, and the reason. The patterns are: an unsolved problem or a question; software, code or a formalization; a fact of another work or of common knowledge; a reduction without loss of generality; an object chosen with its reason; an object chosen without one; an earlier result, repeated or used as a reason, or one of another work used as a reason; a fact or an announcement in the abstract or the introduction; and a plain-words account of how something works. The rows SHALL be read from the top, and the first that describes the sentence decides. A sentence that no row describes SHALL be judged by the definitions of `docs/SCHEMA.md`, and one that stays undecided SHALL be listed in the report with both types.

Every `claim_type` and `evidence_class` in the table SHALL be one that a ledger accepts. The skill `propositions:prop-extract` SHALL point to the section and not repeat it, and SHALL use the plugin's copy, for new propositions only, when the ledger's pinned copy lacks the section. In a ledger of the profile `empirical` the conventions of `references/empirical.md` come first. A ledger that exists SHALL NOT be changed because of the table.

#### Scenario: Two extractors take different parts

- **WHEN** two extractors each meet a sentence of a pattern in the table, in different parts of one manuscript
- **THEN** both give it the `claim_type` of its row

##### Example: the table of the recurring patterns

- **GIVEN** the table in `EXTRACTION-PROMPT.md`
- **WHEN** its rows are read
- **THEN** they are 1, 1a, 2, 2a, 3, 3a, 4, 5, 6, 7, 7a, 8, 8a and 9 in this order; the claim types are `claim` (1, 2, 3, 4, 5, 7a, 8, 9), `commentary` (1a, 2a, 3a, 8a), `definition` (6) and `restatement` (7); and a class that only the profile `empirical` accepts is given for that profile only

---
### Requirement: A result of another part is cited after the merge

A proposition that repeats or uses a result whose proposition is not in the ledger yet SHALL be written with its `cites` empty of that result and `cites pending: <label>` in its `notes`. After each merge into the staged copy, `propositions:prop-extract` SHALL have the model look for every live proposition with that note, add the id of the proposition that states the result when it is there, take the note out, and run the validator on the copy again before the diff is shown. A result that comes later SHALL NOT be cited by a sentence that only announces it, and SHALL be cited by one that uses it as a reason, so that the check of the citation order shows it. Every proposition that was in the ledger before and is changed so SHALL be shown to the user before the ledger is written, with every key that changed, whatever the length of the diff. The report SHALL name the citations that are still pending, and after the last part none may be left.

No executable check: these are instructions that a model follows; the validator judges the citations by R2 and R3.

#### Scenario: The part with the result is merged

- **WHEN** the ledger holds a proposition with the note `cites pending: lem:two`, and the part that states `lem:two`, which comes earlier, is merged
- **THEN** the staged copy cites the proposition of `lem:two`, the note is gone, and the user is shown both changes before confirming
