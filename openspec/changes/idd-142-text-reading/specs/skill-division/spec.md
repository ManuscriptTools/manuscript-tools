## MODIFIED Requirements

### Requirement: A skill that judges does not fix

`propositions:prop-proofread` SHALL examine and record judgments, and SHALL NOT change the manuscript, the ledger, the structure sidecars or the outline files, nor `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md` or `APPROVALS.md` of a flow. It SHALL host these eight procedures and no other: the walk over the propositions of a ledger (its derivation and empirical modes); the premise check of an outline, of whose eight kinds of finding the agent `propositions:outline-checker` judges all but the sixth; the readability sweep of a section against the nine stumble categories; the sequential reading of a flow, done by the agent `propositions:flow-reader`; the sentence check of a flow, done by the agent `propositions:flow-sentence-checker`; the agreement check of a manuscript with its flow, done by the agent `propositions:flow-agreement-checker`; the text reading of a manuscript written from a flow, done by the agent `propositions:flow-text-reader`; the readings for the obligations table, each done by a fresh reader as the specification `obligation-readings` states. Each of the first three procedures SHALL keep the output it had before the division into eighteen skills, apart from the kinds of finding added since. The two procedures for a flow, the agreement check and the text reading SHALL save their reports under `readers/` of the flow, as the specification `flow-skills` states, and SHALL write no other file of the flow.

`propositions:prop-fix` SHALL change files only for findings that the author names from an examination by `propositions:prop-proofread`, from a report of `propositions:prop-audit`, from a list of the body paragraphs that hold one sentence (the capability `single-sentence-paragraphs`, or the author's own list), or from the entries of the obligations table that failed, as `propositions:prop-status` reports them. The skill SHALL give each check of the inventory in the capability `article-obligations` exactly one route. An entry that is unverified is no finding. An entry that rests on a reading is not passed by the correction: the proposition is read again. What changes what the paper claims is decided by the author. For each finding it SHALL choose the edit (the ledger, the manuscript, or the manuscript's sibling files) by the routes that Step 5 of the proofread walk used, show the change, and write it only after the author confirms. A finding whose repair changes what the article claims SHALL be put to the author with the evidence and the options, and SHALL NOT be decided by the skill. It SHALL NOT produce findings of its own.

`propositions:prop-clarify` SHALL, for a passage the author points at, diagnose what stalls a reader and rewrite the passage in one request. It SHALL run without a ledger.

#### Scenario: An examination leaves the files as they were

- **WHEN** `propositions:prop-proofread` finishes any of its eight procedures
- **THEN** the manuscript, the ledger, the structure sidecars, the outline files and the five files of a flow named above are byte-identical to what they were, and the findings are in the output of that procedure

#### Scenario: Fixing starts from findings the author names

- **WHEN** the author asks `propositions:prop-fix` to fix two findings of a walk
- **THEN** it proposes an edit for each of the two, shows them, writes each only after confirmation, and reports no finding beyond the two

#### Scenario: A passage is rewritten in one request

- **WHEN** the author quotes a paragraph and says it is hard to read
- **THEN** `propositions:prop-clarify` names what stalls the reader and gives the rewritten paragraph, without asking for a ledger

##### Example: who does what after a sweep

| Request | Skill | Files changed |
| ------- | ----- | ------------- |
| read section 3 and tell me where a reader stalls | `propositions:prop-proofread` | none |
| fix the stalls you found in section 3 | `propositions:prop-fix` | the manuscript, after confirmation |
| this paragraph is hard to read | `propositions:prop-clarify` | the passage in the manuscript, rewritten as the rewriting method says (explained first, then edited and compiled) |

##### Example: where a failed entry of the obligations table goes

| The check of the entry | What the skill does |
| ---------------------- | ------------------- |
| `ledger:R13` | sends the author to `propositions:prop-sync` |
| `structure:S4`, a commitment that is never kept | shows the author the two choices: keep it, or do not make it |
| `placeholder:left` | asks the author for what is missing |
| `proofread:E5` | the route of that layer of the walk |

### Requirement: The description of prop-proofread is shown whole

The skill listing of Claude Code shows the first 1,536 characters of a description. The whole description of `prop-proofread` SHALL be at most that long. It SHALL hold the phrases a user says for each of its eight procedures, and SHALL send each request of the table below to the skills named there.

#### Scenario: A passage that is hard to read is not a sweep

- **WHEN** a user points at one passage, says that it is hard to read and asks to have it changed
- **THEN** the part of the description of `prop-proofread` that the listing shows names `/propositions:prop-clarify` for it

##### Example: what the description of prop-proofread sends away

| Request it sends away | Named skill |
|---|---|
| fixing the findings | `/propositions:prop-fix` |
| rewriting one passage the author points at | `/propositions:prop-clarify` |
| laying out, revising, approving or reporting on a flow | `/flow:flow-draft`, `/flow:flow-revise`, `/flow:flow-approve` or `/flow:flow-status` |
| bringing a flow into line with its manuscript | `/flow:flow-sync` |
