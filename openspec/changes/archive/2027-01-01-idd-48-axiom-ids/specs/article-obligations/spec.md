## MODIFIED Requirements

### Requirement: Obligations are grouped by principle

`groups` SHALL list exactly these eight groups, in this order: `dependence`, `motivation`, `commitment`, `support`, `consistency`, `truth`, `placement`, `completeness`. Each group SHALL have `id`, `zh` (a Traditional Chinese label) and `does` (one English sentence saying what the group protects). `axiom` is optional and, when present, SHALL name one axiom of the che-axiom-systems plugin as `<domain>/<axiom id>`. A group SHALL name at most one axiom. The group `dependence` SHALL name `academic-writing/A1_no_forward_dependence`, the group `motivation` `academic-writing/A2_motivated_by_prefix`, `commitment` `academic-writing/A16_commitment_kept`, `support` `academic-writing/A17_claim_carried_by_grounds`, `consistency` `academic-writing/A18_no_two_statements_conflict`, `truth` `academic-writing/A19_true_and_traceable` and `placement` `academic-writing/A20_content_in_its_section`; `completeness` SHALL name none, since that nothing unfinished is left is a state of the work and not a principle of writing. The group `motivation` stands for a principle of its own (issue 139: every example, definition or result arrives after the text before it has raised the question it answers; a property of the sequence, which no other group covers). The group `motivation` SHALL hold two obligations, whose check is the reading `proofread:motivation` of the specification `obligation-readings`: `motivation.called-for-by-prefix`, which applies to the claim types `definition`, `example` and `result`, and `motivation.claims-called-for`, which applies to the claim type `claim` in a ledger with the default profile. There a result and a step of a derivation are both `claim`, so the reader says from the text which one it is, and a step passes, because the axiom does not count it as an element. Both apply to propositions of the abstract too, because `applies` has no negation: the reading answers for them that nothing is asked there. The file SHALL NOT restate the text of an axiom.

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
