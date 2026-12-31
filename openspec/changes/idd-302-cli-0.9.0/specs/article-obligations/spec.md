## MODIFIED Requirements

### Requirement: An article is sound only when every applicable entry passes

`plugins/propositions/docs/OBLIGATIONS.md` SHALL define a sound article as one for which every entry has the outcome `passed` or `not_applicable` for every unit, and SHALL add no condition outside the table. A verdict against a proposition from a method that no entry lists SHALL count through an entry of its own, `truth.not-refuted`, which states that no verdict on the proposition that counts now, of any method and any reading, is `refuted` or `partial`; its check is `records:not-refuted`, and the specification `verification-records` says which verdict counts. The document SHALL state that an `unverified` outcome counts against soundness in the same way as `failed`, and that while any precondition entry is `failed` or `unverified` the outcomes of obligation entries are not to be trusted until the ledger, sidecars or records are corrected; those outcomes are left as computed. It SHALL state what a report names: for each outcome that is `failed` or `unverified`, the entry and the unit, and for a gap the issue in its `owner`. A report names a proposition by its id, and by its line in the ledger when the proposition has no id that is a non-empty string or shares its id with another proposition that is not retired. What else the command prints is in the specification `obligation-outcomes`.

Where it defines the word, the document SHALL state what the word does not promise: that the article is interesting, or that its argument persuades. It SHALL say that this explains the definition and is no condition outside the table. It SHALL state that the table does not record how much the argument rests on a proposition and that no entry changes with it, with the reason: passing every entry would then mean something else in every article, and an order of work can be computed from data that exists.

The document SHALL state that no article is sound yet and SHALL list the two reasons with the issue that owns each: entries whose `check` is `gap`, each owned by the issue in its `owner`; and `cross_model` records, which no tool produces yet (issue 21). It SHALL say that a check states which units it examined only with `--report` (issue 68, which takes in issue 63), which the Python scripts do not have, and that a verification record says what it covers only when it has the fields of issue 62. It SHALL name the three rules that cannot settle their entry for some articles: R9 on a manuscript without a labelled theorem-like environment, the check on the profile of a ledger without `_meta.json`, and R7, R11 and R12 under a schema version below 1.2; and the reading of contradictions, which cannot settle its entry for a proposition that is in no comparison group.

It SHALL also state how the audit's code pass runs on a manuscript that has no analysis code: on an empty directory, as the capability `manuscript-audit` requires. It SHALL state that the pass reads only `.py` files, so that for a manuscript with analysis code in other files the entries that the pass verifies are unverified. The commands of the `propositions` command-line tool are released for macOS only; where the pinned binary is not there, the checks that need it do not run, and the entries they verify are unverified.

It SHALL state one limit of what the table reaches. Numbers are compared with artifacts only in a ledger with the empirical profile. No entry compares the numbers of a manuscript whose ledger has the default profile with an artifact; that is the scope the maintainer accepted on 2026-11-13. Whether a ledger's profile fits its manuscript is a precondition that a reading decides (issue 70).

The command `propositions obligations` computes soundness by this definition. The guard checks that the document names the four outcomes and the issues that own the reasons no article is sound yet, and that it makes the two statements about the code pass.

#### Scenario: A gap keeps an article from being sound

- **WHEN** one proposition is `unverified` under `dependence.symbols-introduced`, a gap whose `owner` is 55
- **THEN** the article is not sound, and a report names that entry, that proposition and issue 55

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
