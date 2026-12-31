## MODIFIED Requirements

### Requirement: Obligations are grouped by principle

`groups` SHALL list exactly these eight groups, in this order: `dependence`, `motivation`, `commitment`, `support`, `consistency`, `truth`, `placement`, `completeness`. Each group SHALL have `id`, `zh` (a Traditional Chinese label) and `does` (one English sentence saying what the group protects). `axiom` is optional and, when present, SHALL name one axiom of the che-axiom-systems plugin as `<domain>/<axiom id>`. A group SHALL name at most one axiom. The group `dependence` SHALL name `academic-writing/A1_no_forward_dependence`, and the group `motivation` SHALL name `academic-writing/A2_motivated_by_prefix` (issue 139: every example, definition or result arrives after the text before it has raised the question it answers; a property of the sequence, which no other group covers). The group `motivation` SHALL hold the obligation `motivation.called-for-by-prefix`, which applies to the claim types `definition`, `example` and `result` and whose check is a gap owned by issue 141. It does not apply to `claim`: in a default-profile ledger a result and a step of a derivation are both `claim`, so listing it would make every derived sentence answer to the obligation, including the ones the axiom does not count as elements. The check of the entry is the reading `proofread:motivation` of the specification `obligation-readings`. Version 0.9.0 of the tool does not know it and refuses a table that names it, so the entry SHALL stay a gap while the plugin runs that version. The change that moves the plugin to 0.9.1 SHALL give the entry this check and add an entry with the same check for the propositions of claim type `claim` in a ledger with the default profile, of which a step of a derivation passes. Both apply to propositions of the abstract too, because `applies` has no negation: the reading answers for them that nothing is asked there. The file SHALL NOT restate the text of an axiom.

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
