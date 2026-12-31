## MODIFIED Requirements

### Requirement: A check is named only when it is implemented

`check` SHALL be either `gap` or one id from the inventory below. The inventory is closed, has 64 ids, and is the normative list; what its members have in common is that each reports findings, or leaves records, about units under an id of its own.

- `ledger:R1`, `ledger:R1.5`, `ledger:R2`, `ledger:R3`, `ledger:R4`, `ledger:R7`, `ledger:R8`, `ledger:R9`, `ledger:R10`, `ledger:R11`, `ledger:R12`, `ledger:R13`, reported by the ledger validator;
- `ledger:profile`, the ledger validator's check that a profile declared in the ledger's `_meta.json` is one it accepts under the ledger's schema version; it reports nothing for a ledger that declares none;
- `structure:S1` to `structure:S9`, reported by the structure validator;
- `records:V1` to `records:V6`, reported by the verification records validator;
- `records:not-refuted`, a finding of the `validate verification` command of the `propositions` command-line tool: a proposition on which the verdict of some method, by some reading, that counts now is `refuted` or `partial` (specification `verification-records`, "Which verdict counts");
- `coverage:text`, the extraction coverage check;
- `order:ledger`, the dry run of `propositions ledger-order`, which reports whether the ledger's line order is the reading order;
- `ledger:replaced-by`, the `revise check` command of the `propositions` command-line tool, which reports each `retired.replaced_by` that does not name a live proposition;
- `order:cites`, the `cite-order` command of the `propositions` command-line tool, which warns about every citation of a proposition that comes later in reading order, except one made in the abstract, when the section list of `structure.json` can be read, and, when it is given the discourse sidecar, one made by a sentence that opens a `plan` or an `announcement`;
- `order:symbols`, the `symbol-order` command of the `propositions` command-line tool, which warns once about each symbol that a proposition uses and that neither it nor an earlier one introduces;
- `placement:hypothesis` and `placement:interpretation`, the two findings of the `placement` command of the `propositions` command-line tool: a proposition of a discussion section that opens a hypothesis, and one of a method section whose claim type is `interpretation`;
- `placeholder:left`, the `placeholders` command of the `propositions` command-line tool, which lists each `{PENDING: …}` left in the manuscript;
- `audit:R1`, `audit:R2`, `audit:R3`, the three passes of the cross-artifact audit (`propositions audit symbols`, `propositions audit citations` and `audit-code-manuscript.py`);
- `works:found`, `works:named` and `works:agrees`, the three rules of the `audit works` command of the `propositions` command-line tool (specification `cited-works`), which compares the records of the plugin `cite-check` with the article: whether each cited work was found, whether a proposition whose support lies outside the paper cites a work that was found, and whether a cited work says what the proposition takes from it;
- `proofread:L1` to `proofread:L5` and `proofread:E1` to `proofread:E10`, the layers listed in the per-proposition walk of the proofread skill;
- `proofread:contradiction`, `proofread:structure`, `proofread:profile`, `proofread:data-class`, `proofread:interpretation` and `proofread:motivation`, the readings that `plugins/propositions/docs/READINGS.md` describes, each of which leaves a verification record for each proposition it asks. The first starts from the groups that the command `comparison-groups` lists; where the pinned binary does not have the command the reading is not made.

The following SHALL NOT be inventory ids: the fourth pass of the cross-artifact audit (it runs the ledger validator); the theorem-boundary audit (it compares what `ledger:R9` compares; what it reports beyond R9, the environments it could not close and the propositions whose block it could not resolve, belongs to issue 68); the dry run of the location refresh (it has no rule id of its own; it searches the manuscript for each proposition's text and reports every `location` that differs from where it finds the text, which is more than `ledger:R13`, the check on that field, reports; what R13 passes over in silence belongs to issue 68); the link catalog's currency check (its subject is a file of the plugin, not a manuscript); the checks of the `tschema-check` plugin; the stumble categories that `propositions:prop-clarify` and the readability sweep of `propositions:prop-proofread` use, the counts in the summary of `propositions:prop-annotate` and the states that `propositions:prop-status` reports (none of them leaves a finding or a record for a unit under an id); the `location` layer of the proofread walk (a spot-check of the field that `ledger:R13` checks; the skill's layer table names R13 as its mechanical form); the warning of `validate-verification.py` that two methods disagree on a proposition (it has no rule id of its own, and what it reports is part of what `records:not-refuted` reports); the lines `stale` and `same-model` of the `validate verification` command (they say which records are about an earlier version and which second reading is by the model of the first; they settle no entry by themselves, and the outcome rules of issue 71 use them); and the command `comparison-groups` (it lists what is worth reading and judges nothing).

A change that implements a new check SHALL add its id to this inventory and to the guard in the same change. When `check` is `gap`, the entry SHALL have `owner`, the number of the issue in this repository that will supply the check. When `check` is an inventory id, the entry SHALL NOT have `owner`. The entry `consistency.variable-roles` SHALL have `check: proofread:E8`, `truth.composite-holds-per-component` SHALL have `check: proofread:E9` and `support.exposures-separable` SHALL have `check: proofread:E10`.

For a gap, `unit`, `verified_by` and `on_warning` say how the entry is expected to be verified. They are provisional: the change that supplies the check SHALL set them to what the check does.

#### Scenario: An entry that points at another layer is refused

- **WHEN** the entry `truth.composite-holds-per-component` has `check: proofread:E10`
- **THEN** the guard fails and its message names the entry id and `proofread:E9`

##### Example: the entry for E9 pointed at E10

- **GIVEN** the committed table, with the check of `truth.composite-holds-per-component` changed to `proofread:E10`
- **WHEN** the check on the reviewed entries runs
- **THEN** it reports a problem that names `truth.composite-holds-per-component` and `proofread:E9`

#### Scenario: A gap without an owner is refused

- **WHEN** an entry has `check: gap` and no `owner`
- **THEN** the guard fails and its message names the entry id

#### Scenario: An id outside the inventory is refused

- **WHEN** an entry has `check: ledger:R6`
- **THEN** the guard fails and its message names the entry id and `ledger:R6`

##### Example: the forward-citation obligation

- **GIVEN** the `cite-order` command reports each citation of a proposition that comes later
- **WHEN** the entry `dependence.cites-backward` is read
- **THEN** it has `class: obligation`, `group: dependence`, `unit: proposition`, `applies` with `cites: [present]` and no other key, `check: order:cites`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`; its `criterion` names a roadmap, a promissory note and the abstract as what may point forward, and the example in `plugins/propositions/docs/OBLIGATIONS.md` quotes that `criterion` as it is

##### Example: the obligation on symbols

- **GIVEN** the `symbol-order` command reports each symbol that is used before a proposition introduces it
- **WHEN** the entry `dependence.symbols-introduced` is read
- **THEN** it has `class: obligation`, `group: dependence`, `unit: proposition`, no `applies`, `check: order:symbols`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`

##### Example: the placement obligations

- **GIVEN** the `placement` command reports the two findings above, and can read whether a proposition interprets a result only in a ledger with the empirical profile
- **WHEN** the entries `placement.discussion-opens-no-hypothesis`, `placement.method-does-not-interpret` and `placement.method-does-not-interpret-default` are read
- **THEN** each has `class: obligation`, `group: placement` and `unit: proposition`; the first has `applies` with `section_role: [discussion]` and no other key, `check: placement:hypothesis`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`; the second has `applies` with `profile: [empirical]` and `section_role: [method]` and no other key, `check: placement:interpretation`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`; the third has `applies` with `profile: [default]` and `section_role: [method]` and no other key, `check: proofread:interpretation`, no `owner` and `verified_by: [proofread, cross_model]`

##### Example: the entries that a reading decides

- **GIVEN** the six readings above
- **WHEN** the entries that name them are read
- **THEN** each has `unit: proposition`, `verified_by: [proofread, cross_model]` and no `owner`; and they are the obligation `consistency.no-contradiction` of the group `consistency` without `applies`, the precondition `index.structure-faithful` without `applies`, the precondition `index.profile-fits-manuscript` with `profile: [default]`, the precondition `index.data-claims-carry-data-class` with `profile: [empirical]`, the obligation `placement.method-does-not-interpret-default`, and the obligations `motivation.called-for-by-prefix`, with `claim_type: [definition, example, result]`, and `motivation.claims-called-for`, with `profile: [default]` and `claim_type: [claim]`

##### Example: the placeholder obligation

- **GIVEN** the `placeholders` command lists each placeholder left in the manuscript
- **WHEN** the entry `completeness.no-placeholder` is read
- **THEN** it has `class: obligation`, `group: completeness`, `unit: article`, no `applies`, `check: placeholder:left`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`

##### Example: the obligation on verdicts

- **GIVEN** the `validate verification` command reports each proposition that a verdict stands against
- **WHEN** the entry `truth.not-refuted` is read
- **THEN** it has `class: obligation`, `group: truth`, `unit: proposition`, no `applies`, `check: records:not-refuted`, no `owner`, `verified_by: [mechanical]` and `on_warning: judge`

### Requirement: Each entry states how it is verified

`verified_by` SHALL be a non-empty list. It SHALL be either exactly `[mechanical]` or a list drawn from the six built-in verification methods of `plugins/propositions/docs/VERIFICATION.md` (`proofread`, `lean`, `exact_certificate`, `cas`, `cross_model`, `human`); every listed method is required.

- An entry whose `check` comes from the ledger, structure, records, coverage, order, placement, placeholder, audit or works sources SHALL have `[mechanical]`.
- An entry with `unit: article` SHALL have `[mechanical]`, because a verification record names a proposition.
- An entry whose `check` comes from the proofread source SHALL list `proofread`.
- Every entry that lists `proofread` SHALL also list `cross_model`: each proofread layer is read by a language model, and a judgment by a language model needs a second reading by another model.

The three kinds of verification that issue 47 names are stated on each entry as follows. A check by a script is `mechanical`. A judgment by a language model is `proofread` together with `cross_model`. A prover, a certificate, a computer-algebra system and a human review are the methods of those names. A check that has to consult a source outside the manuscript's repository is marked with `external_source: true`, whether a script or a reading decides it; the mark is a key of its own for that reason, and an entry keeps it when a gap's check is supplied. Exactly three entries SHALL carry it: `truth.references-exist`, `truth.external-support-found` and `truth.cited-work-agrees`. Each of them SHALL have `verified_by: [mechanical]` and `on_warning: judge`: a script decides them from the records of the plugin `cite-check`, whose readers asked the source.

`truth.cited-work-agrees` SHALL be an obligation of the group `truth`, decided for each proposition, with no `applies`. It states that each work outside the manuscript that the proposition's text cites says what the proposition takes from it. It has no `applies` because only the empirical profile has an evidence class for support outside the paper, and a proposition of a ledger with the default profile that relies on another work has to be asked too. Its check is `works:agrees`. `truth.external-support-found` SHALL be an obligation of the same group, decided for each proposition, with `applies` holding `profile: [empirical]` and `evidence_class: [external]`; it states that a proposition whose support lies outside the paper cites the work that supports it, and that this work can be found. Its check is `works:named`. A proposition of that class that cites no work is a warning for the author to settle: the text names the work, or a record judges the warning, and `plugins/propositions/docs/OBLIGATIONS.md` SHALL say how. `truth.references-exist` SHALL be decided for the article, with no `applies` and `check: works:found`. The document SHALL say that the records are kept beside the ledger as `cite-check.jsonl` and the full texts never in a repository, and that without the records these three entries are `unverified` and nothing else is affected.

`on_warning` SHALL be present on every entry whose `verified_by` is `[mechanical]` and absent from every other entry. Its value SHALL be `judge` or `info`, with no third value:

- `judge`: the unit cannot pass until someone has judged the warning.
- `info`: the warning is listed in a report. It neither keeps the unit from passing nor makes the entry fail for the unit.

A warning is what a check reports about a unit without reporting it as an error, whatever the script itself calls it. The level says how the script treats what it reports, not whether the criterion is violated: some checks only warn, and what they warn of is that the criterion does not hold. Which outputs of a check are errors and which are warnings, and what a judgment does to the outcome, are left to the outcome rules of issue 71.

`on_warning: info` SHALL appear only on entries that the maintainer has reviewed for it. The guard holds the list of those entries, each named by its `id` together with its `check`: `index.proposition-is-cited` with `ledger:R3`, `index.arcs-do-not-cross` with `structure:S7`, `consistency.code-symbols-mentioned` with `audit:R3` and `completeness.bibliography-entries-cited` with `audit:R2`. Each of them SHALL have `on_warning: info`. Every other entry whose `verified_by` is `[mechanical]` SHALL have `judge`, including another entry that names one of those checks, and a listed entry whose `check` has been changed.

The criterion of each of the four states the condition that its warning reports, so a unit can pass such an entry while the criterion does not hold for it. That is the maintainer's decision: the condition is worth listing, and an article can be sound without it. `info` covers that one warning and nothing else that the check reports.

#### Scenario: A judgment by a language model needs a second reading

- **WHEN** an entry's `verified_by` lists `proofread` without `cross_model`
- **THEN** the guard fails and its message names the entry id

#### Scenario: A mechanical entry without a warning rule is refused

- **WHEN** an entry with `verified_by: [mechanical]` has no `on_warning`
- **THEN** the guard fails and its message names the entry id

#### Scenario: An unreviewed entry cannot set a warning aside

- **WHEN** the entry whose `check` is `ledger:R1.5` has `on_warning: info`
- **THEN** the guard fails and its message names the entry id

#### Scenario: Another entry of a reviewed check cannot set a warning aside

- **WHEN** the obligation stating that citations form no cycle, whose `check` is `ledger:R3`, has `on_warning: info`
- **THEN** the guard fails and its message names the entry id

#### Scenario: A warning rule on a non-mechanical entry is refused

- **WHEN** an entry with `verified_by: [proofread, cross_model]` has `on_warning: judge`
- **THEN** the guard fails and its message names the entry id

#### Scenario: The entries that need an outside source are marked

- **WHEN** the entries that carry `external_source` are listed
- **THEN** they are exactly `truth.references-exist`, `truth.external-support-found` and `truth.cited-work-agrees`, and the guard fails when one of them loses the mark or another entry gains it

#### Scenario: The entry on cited works reaches a ledger with the default profile

- **WHEN** the entry `truth.cited-work-agrees` is read
- **THEN** it is an obligation decided for each proposition, with `check: works:agrees`, `verified_by: [mechanical]`, `on_warning: judge`, `external_source: true`, no `owner` and no `applies`, and the guard fails when it gains `applies`

##### Example: a citation that the work does not support

- **GIVEN** an article in order, and a record of `cite-check` that gives `not supported` for the citation of its fourth proposition, with a decision of the author to keep it
- **WHEN** `audit works` runs and `propositions obligations` is given its report
- **THEN** `truth.cited-work-agrees` is `failed` for that proposition and `passed` for the fifth, which cites no work

#### Scenario: The citations were not checked against the works

- **WHEN** there is no `cite-check.jsonl`
- **THEN** the three entries are `unverified` for every unit they apply to, and no other entry changes

##### Example: an article whose citations were not checked

- **GIVEN** an article in order but for the missing `cite-check.jsonl`, whose fifth proposition has the evidence class `external`
- **WHEN** the checks run and `propositions obligations` is given their reports
- **THEN** no entry is `failed`; `truth.references-exist`, `truth.external-support-found` and `truth.cited-work-agrees` are `unverified` and no other entry is; and `truth.external-support-found` is `not_applicable` for the fourth proposition, whose evidence class is `measured`

##### Example: the entries the maintainer reviewed

| Entry | class | on_warning |
| ----- | ----- | ---------- |
| `dependence.cites-backward` | obligation | judge |
| the entry whose `check` is `structure:S6` | obligation | judge |
| `index.arcs-do-not-cross`, `check: structure:S7` | precondition | info |
| `index.proposition-is-cited`, `check: ledger:R3` | precondition | info |
| `consistency.code-symbols-mentioned`, `check: audit:R3` | obligation | info |
| `completeness.bibliography-entries-cited`, `check: audit:R2` | obligation | info |
| the entry whose `check` is `ledger:R1.5` | precondition | judge |

### Requirement: Each entry has one of four outcomes for a unit

`plugins/propositions/docs/OBLIGATIONS.md` SHALL define the outcome of an entry for one unit as exactly one of four:

- `not_applicable`: the entry does not apply to the unit;
- `passed`: the entry applies to the unit and is settled in the unit's favour;
- `failed`: the entry applies to the unit and is settled against it;
- `unverified`: none of the other three is established.

What settles an entry in a unit's favour or against it, that is, what the entry's check has to report or its verification records have to hold, is in the specification `obligation-outcomes`, with the command that computes it.

This capability fixes seven points that those rules have to keep:

1. `unverified` is what remains: whenever none of the other three outcomes is established, the outcome is `unverified`.
2. `passed` needs the entry's check to have examined the unit. `passed` SHALL NOT be presented as proof that the criterion holds: a check can be weaker than the criterion it serves, and that difference is corrected in the check, not by rewording the criterion to follow the code.
3. `failed` needs a finding of the entry's check, or a record of one of its methods, that stands against the unit. Where there is none, the outcome is not `failed`.
4. Under `on_warning: info`, the warning that the entry was reviewed for is no reason against `passed` and no reason for `failed`.
5. Under `on_warning: judge`, a warning that nobody has judged keeps the unit from `passed`.
6. A `supported` record counts only for the checks that its reading performed.
7. A mechanical check shows that it examined a unit only by the report of the specification `check-report` (issue 68), and a record shows it only by the fields that say which reading produced it and which version was read (issue 62). A run of a Python script, and a record without these fields, let no outcome be `passed`.

Three outcomes follow from the data file and from the manuscript's ledger and sidecars alone. The first of these rules that fits decides:

1. A value that `applies` needs can be read for the unit and is not in the entry's list: `not_applicable`.
2. A value that `applies` needs cannot be read for the unit: `unverified`.
3. `check` is `gap`: `unverified`.

Rule 2 is a consequence of the definitions: when the value cannot be read, whether the entry applies to the unit is not established, so none of the other three outcomes is. It holds also when a check printed something about the unit.

For every other entry and unit the outcome is `passed`, `failed` or `unverified`, and the specification `obligation-outcomes` says which.

The table below holds what follows from the data file and the document alone. An independent reader decided its cases; the cases, the reader's answers and the commit they were decided against are recorded on issue 47.

#### Scenario: A reader derives the same outcome from the rules

- **WHEN** a reader who has only the data file and the document is given an entry and a unit with its fields
- **THEN** the reader reaches the outcome in the table below

| Entry | Unit | Outcome |
| ----- | ---- | ------- |
| the entry whose `check` is `proofread:E1` | a proposition in a ledger with the default profile | `not_applicable` |
| the entry whose `check` is `proofread:E1` | a proposition whose `evidence_class` is `external`, in a ledger with the empirical profile | `not_applicable` |
| the entry whose `check` is `proofread:E1` | a proposition of a ledger with the empirical profile whose ledger entry has no `evidence_class` | `unverified` |
| the entry whose `check` is `proofread:E1` | a proposition of a ledger with the default profile whose ledger entry has no `evidence_class` | `not_applicable` |
| the entry whose `check` is `proofread:E1` | a proposition of a ledger with the empirical profile whose `evidence_class` is `null` | `unverified` |
| the entry whose `check` is `proofread:E1` | a proposition of a ledger with the empirical profile whose `evidence_class` is the string `Measured` | `unverified` |
| the entry whose `check` is `proofread:E1` | a proposition whose `evidence_class` is `measured`, in a ledger whose `_meta.json` cannot be parsed | `unverified` |
| `dependence.cites-backward` | a proposition whose `cites` list is empty | `not_applicable` |
| the entry whose `check` is `ledger:R2` | a proposition whose `cites` field is `null` | `unverified` |
| the entry whose `check` is `ledger:R2` | a proposition whose `cites` field is the string `abc`; the ledger validator reported an id that does not resolve for each character | `unverified` |
| the entry whose `check` is `structure:S6` | a proposition whose one record in the discourse sidecar has an empty `opens` list | `not_applicable` |
| the entry whose `check` is `structure:S6` | a proposition whose one record in the discourse sidecar has no `opens` key; `structure.json` is missing | `not_applicable` |
| the entry whose `check` is `structure:S6` | a proposition with two records in the discourse sidecar | `unverified` |
| `placement.method-does-not-interpret` | a proposition with no record in the discourse sidecar; the section list is usable and places it in a section whose role is `results` | `not_applicable` |
| `placement.method-does-not-interpret` | a proposition in a section whose role is `results`; another section's `parent` names a later section, and S5 reports nothing else | `not_applicable` |
| `placement.method-does-not-interpret` | a proposition of a manuscript in which one section's `first_prop` names a proposition whose ledger entry carries a `retired` key | `unverified` |

#### Scenario: Nothing passes without a report

- **WHEN** an entry whose `check` is not `gap` applies to a unit, and no check wrote a report
- **THEN** its outcome for that unit is never `passed`, and the document says which runs are needed

#### Scenario: A gap is unverified wherever it applies

- **WHEN** an entry has `check: gap` and a unit satisfies its `applies`
- **THEN** the outcome is `unverified`

### Requirement: An article is sound only when every applicable entry passes

`plugins/propositions/docs/OBLIGATIONS.md` SHALL define a sound article as one for which every entry has the outcome `passed` or `not_applicable` for every unit, and SHALL add no condition outside the table. A verdict against a proposition from a method that no entry lists SHALL count through an entry of its own, `truth.not-refuted`, which states that no verdict on the proposition that counts now, of any method and any reading, is `refuted` or `partial`; its check is `records:not-refuted`, and the specification `verification-records` says which verdict counts. The document SHALL state that an `unverified` outcome counts against soundness in the same way as `failed`, and that while any precondition entry is `failed` or `unverified` the outcomes of obligation entries are not to be trusted until the ledger, sidecars or records are corrected; those outcomes are left as computed. It SHALL state what a report names: for each outcome that is `failed` or `unverified`, the entry and the unit, and for a gap the issue in its `owner`. A report names a proposition by its id, and by its line in the ledger when the proposition has no id that is a non-empty string or shares its id with another proposition that is not retired. What else the command prints is in the specification `obligation-outcomes`.

Where it defines the word, the document SHALL state what the word does not promise: that the article is interesting, or that its argument persuades. It SHALL say that this explains the definition and is no condition outside the table. It SHALL state that the table does not record how much the argument rests on a proposition and that no entry changes with it, with the reason: passing every entry would then mean something else in every article, and an order of work can be computed from data that exists.

The document SHALL state what an article needs from outside the plugin before it can be sound: the records of the plugin `cite-check`, by which the three entries that need an outside source are decided (issue 50); and `cross_model` records, which `propositions records verdicts` writes from the verdicts of another model (issue 21), so that the reading itself is what is missing. It SHALL say that an entry whose `check` is `gap` keeps every article from being sound, and that its `owner` is the issue that will supply the check; no entry is a gap today. It SHALL say that a check states which units it examined only with `--report` (issue 68, which takes in issue 63), which the Python scripts do not have, and that a verification record says what it covers only when it has the fields of issue 62. It SHALL name the checks that cannot settle their entry for some articles: the check on the profile of a ledger without `_meta.json`; R7, R11 and R12 under a schema version below 1.2; and the reading of contradictions, which cannot settle its entry for a proposition that is in no comparison group.

It SHALL also state how the audit's code pass runs on a manuscript that has no analysis code: on an empty directory, as the capability `manuscript-audit` requires. It SHALL state that the pass reads only `.py` files, so that for a manuscript with analysis code in other files the entries that the pass verifies are unverified. The commands of the `propositions` command-line tool are released for macOS only; where the pinned binary is not there, the checks that need it do not run, and the entries they verify are unverified.

It SHALL state one limit of what the table reaches. Numbers are compared with artifacts only in a ledger with the empirical profile. No entry compares the numbers of a manuscript whose ledger has the default profile with an artifact; that is the scope the maintainer accepted on 2026-11-13. Whether a ledger's profile fits its manuscript is a precondition that a reading decides (issue 70).

The command `propositions obligations` computes soundness by this definition. The guard checks that the document names the four outcomes and the issues by which the checks and records that they rest on are made, and that it makes the two statements about the code pass.

#### Scenario: A gap keeps an article from being sound

- **WHEN** the article is `unverified` under an entry whose `check` is `gap` and whose `owner` is 7, and every other outcome is `passed` or `not_applicable`
- **THEN** the article is not sound, and a report names that entry, the article and issue 7

#### Scenario: An article is sound

- **WHEN** every check has run, the readings and the records of `cite-check` support the article, and each warning that has to be judged is judged in its favour
- **THEN** every outcome is `passed` or `not_applicable`, and the article is sound

#### Scenario: A sound article need not be interesting

- **WHEN** every entry is `passed` or `not_applicable` for every unit, and a reader finds the article neither interesting nor persuasive
- **THEN** the article is sound, and the reader's finding is no failed entry

#### Scenario: A proposition that the argument rests on is asked the same

- **WHEN** an entry applies to two propositions, one that many others depend on and one that none does
- **THEN** the entry has the same criterion and the same `verified_by` for both

#### Scenario: A verdict from a method that no entry lists counts inside the table

- **WHEN** the latest `lean` record for one proposition is `refuted` and no entry lists `lean` in `verified_by`
- **THEN** the verdict counts under `truth.not-refuted`, whose check `records:not-refuted` reports the proposition, and under no condition outside the table

#### Scenario: A failed precondition is corrected first

- **WHEN** `index.text-in-manuscript` is `failed` for one proposition
- **THEN** the article is not sound, and the outcomes of the obligation entries are marked as not to be trusted

#### Scenario: A proposition without an id of its own is named by its line

- **WHEN** two propositions that are not retired share an id and an entry is `unverified` for each of them
- **THEN** a report names each of the two by its line in the ledger

### Requirement: The explanatory document describes the table without restating it

`plugins/propositions/docs/OBLIGATIONS.md` SHALL describe the keys of the data file, the two classes and how to tell them apart, the eight groups and their axioms (and why `motivation` is a group of its own rather than part of `placement`), how applicability is stated and the cases in which a value cannot be read, which checks count as implemented and why the excluded ones are excluded, what the fields of a gap mean, which entries need an external source and why that mark is a key of its own, the two values of `on_warning`, that `info` covers only the warning an entry was reviewed for and that a unit can pass one of the four `info` entries while its criterion does not hold, the four outcomes, the seven points that the outcome rules have to keep, the three outcomes that the table decides by itself, as rules of which the first that fits decides, and that the second of them holds also when a check printed something about the unit, how the outcomes are computed: the runs that are needed, when a report counts, and what a finding, a judgment and a reading do; what lets an entry pass, soundness, what an article still needs to be sound, how to add or change an entry, why the seventh kind of the premise check of an outline does not fill the entries of the group `motivation` (it reads a plan, and a verdict on a proposition of the ledger needs a reading of the text whose records cover their check), and how the kinds of finding of `propositions:flow-reader` stand to the groups. It SHALL NOT list the entries: it SHALL mention at most two entry ids, as examples.

The specification `obligation-outcomes` holds the rules in full; the document gives them in short and points there. No executable check for this list beyond what the guard requirement names. A search for a phrase shows that a sentence is present and not that the document explains the thing, and no such search is written for the rest of the list. An independent reader decides cases about outcomes and about the scope of the table from the data file and the document alone; the cases, the reader's answers and the commit they were decided against are recorded on issue 47. What the list asks beyond those cases is checked by review only.

`plugins/propositions/docs/VERIFICATION.md` SHALL say that its description of a `supported` proofread record is of the derivation walk, that a record does not say which walk produced it, and that its rule of taking each method's latest record is for the disagreement warning only. For how a record counts toward an article being sound it SHALL point to `OBLIGATIONS.md` and state no rule of its own. It SHALL NOT change the record format. The guard checks for the three phrases that carry these statements: `derivation walk`, `for this warning only` and `OBLIGATIONS.md`.

#### Scenario: A copy of the table in the document is refused

- **WHEN** the document mentions three or more entry ids of the data file
- **THEN** the guard fails and its message gives the number found

##### Example: a document that names three entries

- **GIVEN** a table with three entries and a document whose text contains the ids of all three
- **WHEN** the document check runs
- **THEN** it reports a problem that gives the number 3

##### Example: a verification document without the pointer

- **GIVEN** the text of a verification document that names neither `OBLIGATIONS.md` nor the derivation walk
- **WHEN** the check on that document runs
- **THEN** it reports a problem for each missing phrase, and one of them names `OBLIGATIONS.md`
