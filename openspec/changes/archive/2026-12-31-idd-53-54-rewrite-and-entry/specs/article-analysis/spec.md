## ADDED Requirements

### Requirement: An article without text begins at its outline

Before they determine a state, `propositions:prop-status` and `propositions:prop-all` SHALL look at what there is, by one table in the file they share. The body has text when a sentence stands between the beginning and the end of the document, in the main file or in a file it includes. The first of these that holds decides:

1. a topic, no outline and no text: `propositions:prop-outline-draft`;
2. an outline with a section that does not stand as approved, and no text: the author reads it and approves it with `propositions:prop-approve`. `propositions:prop-all` SHALL stop here, because only the author's own words approve;
3. an approved outline derived from this manuscript, with a paragraph that is not written: `propositions:prop-reorganize`. `propositions:prop-all` SHALL stop here, because it rewrites the whole manuscript;
4. any other outline whose sections stand as approved, with a paragraph that is not written: `propositions:prop-write`, one paragraph at a time, each confirmed inside that skill. Without a main file the skill SHALL stop and ask the author to make one; without a ledger `propositions:prop-onboard` comes first. This does not hold while the ledger or a sidecar is invalid; the empty pair of sidecars beside a ledger without a proposition does not count as invalid;
5. otherwise the states.

An outline is derived from this manuscript when the `from` of a record names a file of the manuscript. A paragraph is written when a record of `outline-trace.jsonl` names it or its record has such a `from`; one that carries `dropped`, or stands in an option that was not chosen, is not to be written. When the only paragraphs left wait for a choice, the skill SHALL stop and name `propositions:prop-outline-revise`. This look comes before the ledger and the main file are asked for. When the last case holds and there is an outline, the skill SHALL name the sections that do not stand as approved.

For the first paragraph of an article, whose ledger holds no proposition, `propositions:prop-write` SHALL create the two sidecars with empty lists after the author agrees, and SHALL NOT stop because these lists are empty.

`propositions:prop-status` SHALL name the skill of the row, and `propositions:prop-all` SHALL invoke it. Neither SHALL restate the procedure of that skill or keep a file of the progress.

#### Scenario: The author has a topic only

- **WHEN** the author asks where to begin an article for which there is neither an outline nor a manuscript with text
- **THEN** `propositions:prop-all` invokes `propositions:prop-outline-draft` and asks for no ledger

#### Scenario: A paragraph is declined

- **WHEN** the author declines the second paragraph that `propositions:prop-write` proposes
- **THEN** the run stops, the first paragraph stays in the manuscript, and the next run begins at the second

##### Example: where an article begins

| Outline | Text in the body | Ledger | `propositions:prop-all` does first |
| ------- | ---------------- | ------ | ---------------------------------- |
| none | none | none | invokes `propositions:prop-outline-draft` |
| one section not approved | none | none | stops and names `propositions:prop-approve` |
| approved, no paragraph written | a main file with an empty body | none | invokes `propositions:prop-onboard`, then `propositions:prop-write` |
| approved, no paragraph written | no main file | none | stops and asks the author to make one |
| derived from the text, one paragraph added, approved | a finished article | valid | stops and names `propositions:prop-reorganize` |
| approved, all written but one group that waits for a choice | eight paragraphs | valid | stops and names `propositions:prop-outline-revise` |
| approved, two of nine paragraphs written | two paragraphs | valid | invokes `propositions:prop-write` for the third |
| none | a finished article | none | state `no-ledger` |
| derived from the text, every record with `from` | a finished article | valid | the states |


## MODIFIED Requirements

### Requirement: Each state has one action

`propositions:prop-all` SHALL act on the state as follows and in no other way, once the requirement "An article without text begins at its outline" sends it to the states: `no-ledger` invokes `propositions:prop-onboard`; `ledger-invalid` stops and points to `propositions:prop-validate`; `ledger-incomplete` invokes `propositions:prop-extract` on one section at a time; `no-structure` invokes `propositions:prop-annotate`, which annotates in batches when the ledger holds 100 or more propositions that are not retired or is not in reading order, and in one pass otherwise; `structure-invalid` stops and points to `propositions:prop-annotate`; `no-moves` invokes `propositions:prop-annotate`, which takes its moves-only path at any length when the tree is in place and moves and types are the only thing missing, and otherwise does everything that is missing by one full annotation; `ready` produces the read-out and the report, and then invokes `propositions:prop-status` for what the obligations table says of the article. After an invoked skill finishes, the skill SHALL determine the state again. The skill SHALL NOT restate the procedure of an invoked skill.

#### Scenario: A long manuscript without sidecars

- **WHEN** the state is `no-structure` and the ledger holds 300 propositions
- **THEN** the skill invokes `propositions:prop-annotate`, which annotates in batches

#### Scenario: A short manuscript without sidecars

- **WHEN** the state is `no-structure` and the ledger holds 40 propositions in reading order
- **THEN** the skill invokes `propositions:prop-annotate`, which annotates in one pass

##### Example: short ledgers without sidecars

| Ledger | `propositions:prop-annotate` annotates |
| ------ | -------------------------------------- |
| 40 propositions in reading order | in one pass |
| 40 propositions, two of them out of reading order | in batches |

#### Scenario: A short manuscript without moves

- **WHEN** the state is `no-moves`, the ledger holds 40 propositions and the tree is in place
- **THEN** the skill invokes `propositions:prop-annotate`, which takes the moves-only path when the tree is in place and leaves the dependency tree alone

##### Example: no-moves and the tree

| The sidecars | `propositions:prop-annotate` does |
| ------------ | --------------------------------- |
| the tree is in place; moves and types are missing | the moves-only path; the tree is left alone |

#### Scenario: A manuscript without moves whose tree has a pending head

- **WHEN** the state is `no-moves` and a head of the tree is still `pending`
- **THEN** the skill invokes `propositions:prop-annotate`, which does everything that is missing by one full annotation

##### Example: no-moves and a pending head

| The sidecars | `propositions:prop-annotate` does |
| ------------ | --------------------------------- |
| a head is still `pending`; moves and types are missing | one full annotation |

#### Scenario: An invalid ledger is not repaired

- **WHEN** the state is `ledger-invalid`
- **THEN** the skill reports the validator's failures and invokes no other skill

### Requirement: Reading the state and running the next step are two skills

`propositions:prop-status` SHALL determine the state, produce the read-out and the report, write nothing to the manuscript, the ledger, the sidecars or the outline files, and invoke no other skill. In state `ready`, or when the author asks whether the article is sound, it SHALL also run the checks of the obligations table with `--report` into its stage directory and then `propositions obligations`, and report what that command says and nothing more: whether the article is sound, the entries that failed, and those that are unverified by what is missing (no check yet, a reading or a record, the judgment of a warning). Where the tool is not installed it SHALL say that this was not computed. `propositions:prop-all` SHALL determine the state by the same procedure, act on it as the requirement "Each state has one action" says, and end with the same read-out, followed by what `propositions:prop-status` reports of the obligations table, in its words. For the entries that failed both SHALL name `propositions:prop-fix`, which takes the ones the author names. The two skills SHALL read the procedure that determines the state from one file of the plugin, so that on the same files they report the same state.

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
