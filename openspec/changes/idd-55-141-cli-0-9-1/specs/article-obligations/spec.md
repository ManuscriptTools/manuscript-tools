## MODIFIED Requirements

### Requirement: Obligations are grouped by principle

`groups` SHALL list exactly these eight groups, in this order: `dependence`, `motivation`, `commitment`, `support`, `consistency`, `truth`, `placement`, `completeness`. Each group SHALL have `id`, `zh` (a Traditional Chinese label) and `does` (one English sentence saying what the group protects). `axiom` is optional and, when present, SHALL name one axiom of the che-axiom-systems plugin as `<domain>/<axiom id>`. A group SHALL name at most one axiom. The group `dependence` SHALL name `academic-writing/A1_no_forward_dependence`, and the group `motivation` SHALL name `academic-writing/A2_motivated_by_prefix` (issue 139: every example, definition or result arrives after the text before it has raised the question it answers; a property of the sequence, which no other group covers). The group `motivation` SHALL hold two obligations, whose check is the reading `proofread:motivation` of the specification `obligation-readings`: `motivation.called-for-by-prefix`, which applies to the claim types `definition`, `example` and `result`, and `motivation.claims-called-for`, which applies to the claim type `claim` in a ledger with the default profile. There a result and a step of a derivation are both `claim`, so the reader says from the text which one it is, and a step passes, because the axiom does not count it as an element. Both apply to propositions of the abstract too, because `applies` has no negation: the reading answers for them that nothing is asked there. The file SHALL NOT restate the text of an axiom.

Every obligation entry SHALL name one of the eight groups in `group`. A precondition entry SHALL NOT have `group`.

#### Scenario: An obligation without a group is refused

- **WHEN** an entry has `class: obligation` and no `group`
- **THEN** the guard fails and its message names the entry id

#### Scenario: A ninth group is refused

- **WHEN** `groups` has an item with the id `style`
- **THEN** the guard fails and its message names `style`

##### Example: a ninth group

- **GIVEN** a table whose `groups` holds the eight groups and a ninth item with the id `style`
- **WHEN** the format check runs
- **THEN** it reports a problem that names `style`

### Requirement: A check is named only when it is implemented

`check` SHALL be either `gap` or one id from the inventory below. The inventory is closed, has 61 ids, and is the normative list; what its members have in common is that each reports findings, or leaves records, about units under an id of its own.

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
- `proofread:L1` to `proofread:L5` and `proofread:E1` to `proofread:E10`, the layers listed in the per-proposition walk of the proofread skill;
- `proofread:contradiction`, `proofread:structure`, `proofread:profile`, `proofread:data-class`, `proofread:interpretation` and `proofread:motivation`, the readings that `plugins/propositions/docs/READINGS.md` describes, each of which leaves a verification record for each proposition it asks. The first starts from the groups that the command `comparison-groups` lists; where the pinned binary does not have the command the reading is not made.

The following SHALL NOT be inventory ids: the fourth pass of the cross-artifact audit (it runs the ledger validator); the theorem-boundary audit (it compares what `ledger:R9` compares; what it reports beyond R9, the environments it could not close and the propositions whose block it could not resolve, belongs to issue 68); the dry run of the location refresh (it has no rule id of its own; it searches the manuscript for each proposition's text and reports every `location` that differs from where it finds the text, which is more than `ledger:R13`, the check on that field, reports; what R13 passes over in silence belongs to issue 68); the link catalog's currency check (its subject is a file of the plugin, not a manuscript); the checks of the `tschema-check` plugin; the stumble categories that `propositions:prop-clarify` and the readability sweep of `propositions:prop-proofread` use, the counts in the summary of `propositions:prop-annotate` and the states that `propositions:prop-status` reports (none of them leaves a finding or a record for a unit under an id); the `location` layer of the proofread walk (a spot-check of the field that `ledger:R13` checks; the skill's layer table names R13 as its mechanical form); the warning of `validate-verification.py` that two methods disagree on a proposition (it has no rule id of its own, and what it reports is part of what `records:not-refuted` reports); the lines `stale` and `same-model` of the `validate verification` command (they say which records are about an earlier version and which second reading is by the model of the first; they settle no entry by themselves, and the outcome rules of issue 71 use them); and the command `comparison-groups` (it lists what is worth reading and judges nothing).

A change that implements a new check SHALL add its id to this inventory and to the guard in the same change. When `check` is `gap`, the entry SHALL have `owner`, the number of the issue in this repository that will supply the check. When `check` is an inventory id, the entry SHALL NOT have `owner`. The entry `consistency.variable-roles` SHALL have `check: proofread:E8`, `truth.composite-holds-per-component` SHALL have `check: proofread:E9` and `support.exposures-separable` SHALL have `check: proofread:E10`. At least one entry SHALL have the owner 50.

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

---

### Requirement: An article is sound only when every applicable entry passes

`plugins/propositions/docs/OBLIGATIONS.md` SHALL define a sound article as one for which every entry has the outcome `passed` or `not_applicable` for every unit, and SHALL add no condition outside the table. A verdict against a proposition from a method that no entry lists SHALL count through an entry of its own, `truth.not-refuted`, which states that no verdict on the proposition that counts now, of any method and any reading, is `refuted` or `partial`; its check is `records:not-refuted`, and the specification `verification-records` says which verdict counts. The document SHALL state that an `unverified` outcome counts against soundness in the same way as `failed`, and that while any precondition entry is `failed` or `unverified` the outcomes of obligation entries are not to be trusted until the ledger, sidecars or records are corrected; those outcomes are left as computed. It SHALL state what a report names: for each outcome that is `failed` or `unverified`, the entry and the unit, and for a gap the issue in its `owner`. A report names a proposition by its id, and by its line in the ledger when the proposition has no id that is a non-empty string or shares its id with another proposition that is not retired. What else the command prints is in the specification `obligation-outcomes`.

Where it defines the word, the document SHALL state what the word does not promise: that the article is interesting, or that its argument persuades. It SHALL say that this explains the definition and is no condition outside the table. It SHALL state that the table does not record how much the argument rests on a proposition and that no entry changes with it, with the reason: passing every entry would then mean something else in every article, and an order of work can be computed from data that exists.

The document SHALL state that no article is sound yet and SHALL list the two reasons with the issue that owns each: entries whose `check` is `gap`, each owned by the issue in its `owner`; and `cross_model` records, which `propositions records verdicts` writes from the verdicts of another model (issue 21), so that the reading itself is what is missing. It SHALL say that a check states which units it examined only with `--report` (issue 68, which takes in issue 63), which the Python scripts do not have, and that a verification record says what it covers only when it has the fields of issue 62. It SHALL name the checks that cannot settle their entry for some articles: the check on the profile of a ledger without `_meta.json`; R7, R11 and R12 under a schema version below 1.2; and the reading of contradictions, which cannot settle its entry for a proposition that is in no comparison group.

It SHALL also state how the audit's code pass runs on a manuscript that has no analysis code: on an empty directory, as the capability `manuscript-audit` requires. It SHALL state that the pass reads only `.py` files, so that for a manuscript with analysis code in other files the entries that the pass verifies are unverified. The commands of the `propositions` command-line tool are released for macOS only; where the pinned binary is not there, the checks that need it do not run, and the entries they verify are unverified.

It SHALL state one limit of what the table reaches. Numbers are compared with artifacts only in a ledger with the empirical profile. No entry compares the numbers of a manuscript whose ledger has the default profile with an artifact; that is the scope the maintainer accepted on 2026-11-13. Whether a ledger's profile fits its manuscript is a precondition that a reading decides (issue 70).

The command `propositions obligations` computes soundness by this definition. The guard checks that the document names the four outcomes and the issues that own the reasons no article is sound yet, and that it makes the two statements about the code pass.

#### Scenario: A gap keeps an article from being sound

- **WHEN** one proposition is `unverified` under `truth.cited-work-agrees`, a gap whose `owner` is 50
- **THEN** the article is not sound, and a report names that entry, that proposition and issue 50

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

`plugins/propositions/docs/OBLIGATIONS.md` SHALL describe the keys of the data file, the two classes and how to tell them apart, the eight groups and their axioms (and why `motivation` is a group of its own rather than part of `placement`), how applicability is stated and the cases in which a value cannot be read, which checks count as implemented and why the excluded ones are excluded, what the fields of a gap mean, which entries need an external source and why that mark is a key of its own, the two values of `on_warning`, that `info` covers only the warning an entry was reviewed for and that a unit can pass one of the four `info` entries while its criterion does not hold, the four outcomes, the seven points that the outcome rules have to keep, the three outcomes that the table decides by itself, as rules of which the first that fits decides, and that the second of them holds also when a check printed something about the unit, how the outcomes are computed: the runs that are needed, when a report counts, and what a finding, a judgment and a reading do; why no entry passes yet, soundness, the reasons no article is sound yet, how to add or change an entry, why the seventh kind of the premise check of an outline does not fill the entries of the group `motivation` (it reads a plan, and a verdict on a proposition of the ledger needs a reading of the text whose records cover their check), and how the kinds of finding of `propositions:flow-reader` stand to the groups. It SHALL NOT list the entries: it SHALL mention at most two entry ids, as examples.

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
