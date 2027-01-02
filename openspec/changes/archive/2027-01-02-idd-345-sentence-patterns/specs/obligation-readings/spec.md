## MODIFIED Requirements

### Requirement: What the readings decide

**Contradictions.** Two propositions contradict each other when they cannot both hold under the conditions the text gives them. Every proposition of a group is compared with every other one. Each side of a contradiction SHALL get a record with `refuted` that names the other in `concerns`; `partial` is for two that conflict only in one sense of a word. A `supported` record names in `concerns` every proposition it was compared with. `inputs` lists each proposition in `concerns`, so that a change of either side makes the record out of date. A proposition that is in a listed group, but of which another group was left out or a field was not read, is `unresolved` and never `supported`. One that is in no listed group SHALL have no record, so that its entry stays unverified, and is named to the author. Of one that asserts nothing the reader says whether that is so: `supported` when it is, and `unresolved` when the sentence does state something.

**Faithful sidecars.** Five questions are asked of each proposition: whether `opens` holds the commitments the sentence makes, `discharges` those it keeps, whether `head` and `relation` fit (for the root of a paragraph, also those of the paragraph in its section), whether the role fits its section, and whether it is listed as a thesis exactly when it states the main point. The reader SHALL answer all five from the text before seeing what the sidecars say of it, but for where the paragraphs of a section begin: the first four for the whole section, with the head and the relation of each sentence and of each paragraph, and the thesis for the article. The comparison SHALL start only when these answers are saved for every section that is read. A commitment, a discharge, a head, a relation, a role or a thesis that the text rules out, and a commitment or discharge that is missing, is `refuted`; a head or relation that the text allows although another fits better, and a sentence that states the main point and is not listed, is `partial`. A role that does not fit gives every proposition of the section that status. `inputs` holds the digests of `structure.json` and `discourse.jsonl`.

**The manuscript's own data.** The reader says of each proposition whether it reports a number or a result from the manuscript's own data, by the three points that `docs/OBLIGATIONS.md` states, and SHALL NOT be told the profile, the claim types or the evidence classes. In a ledger with the default profile a proposition that does is `refuted` for `proofread:profile` and one that does not is `supported`. In a ledger with the empirical profile, `proofread:data-class` is `supported` when the proposition does not, or its class is `measured`, `tested`, `descriptive` or `not_computable`, and `refuted` when it does and its class is another one or missing. `partial` is not used.

**A method section that interprets.** Of a proposition of a section with the role `method`, in a ledger with the default profile, the reader says whether it interprets a result: `refuted` when it does, `partial` when one clause of it does. Another work's result given as the reason for a choice of the method is no interpretation.

**What nothing asked for.** Asked of each proposition whose claim type is `definition`, `example` or `result`, and of each `claim` in a ledger with the default profile, where a stated result and a step of a derivation have the same claim type. Of one that stands in the abstract the reader says only that, and it is `supported`, with a note that says so: the abstract gives results before the article asks for them, and what it says raises no question for the text. The reader reads the article in order, says of each whether it is a definition, an example, a result or a step, and for the first three looks for something earlier that raises the question it answers: a question the text asks, a need or a gap it names, a promise, or a claim that the element illustrates, is needed for or follows up. A heading, what comes after the element and what a reader knows from elsewhere do not count. `supported` when something does, and for a `claim` that is a step, with a note that says so, but `unresolved` when that `claim` stands in a theorem-like environment that is not a proof; `refuted` when nothing does; `partial` when the text before raises only a wider question; `unresolved` when the reader calls a proposition a step whose claim type is `example` or `result`, or `definition` outside a proof. A `definition` inside a proof that the reader calls a step is an object chosen there, and is `supported`, with a note that says so. The reader SHALL NOT be told the claim types or the profile. A notation that is only named, a quotation, a figure or a table, and whether the element says which question it answers, are not asked about. `inputs` holds the files of the manuscript.

#### Scenario: A profile that does not fit

- **WHEN** one proposition of a ledger with the default profile reports a mean of the manuscript's own sample
- **THEN** its record is `refuted`, and the entry `index.profile-fits-manuscript` does not hold for the article

#### Scenario: A definition that nothing asked for

- **WHEN** a section begins with a definition, and only the paragraph after it says what the definition is for
- **THEN** its record is `refuted`

#### Scenario: A step in a ledger with the default profile

- **WHEN** a `claim` only leads from the sentences before it to the result of a proof
- **THEN** its record is `supported`, and its note says that it is a step

##### Example: a contradiction is on both sides

- **GIVEN** records that refute `a` and `b` because of each other, and one that supports `c` after it was compared with `a`
- **WHEN** the text of `a` is corrected and the records are validated
- **THEN** before the correction `a` and `b` are named as refuted, and after it all three records are out of date, and `a` and `b` are named as set aside

##### Example: a contradiction that was corrected

- **GIVEN** the same records of `a` and `b`, and the correction of `a` after which the two have nothing in common and are read again in other groups
- **WHEN** the new `supported` record of `b` lists `b` and the members of its groups, without `a`; or it also names the earlier record of `b` in `supersedes`
- **THEN** `b` stays set aside in the first case, and the entry on contradictions `unverified` for it; in the second the earlier record is answered
