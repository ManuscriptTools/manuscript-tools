## MODIFIED Requirements

### Requirement: The flow plugin ships one skill for each request

The plugin `flow` SHALL ship exactly these seven skills, each in `plugins/flow/skills/<name>/SKILL.md` declaring that name, and no other skill:

| Skill | The request it answers | What it writes |
| --- | --- | --- |
| `flow-draft` | lay out the flow of an article, a section or one idea | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; on the author's word `CONTRIBUTIONS.md`, `DISPLAYS.md` |
| `flow-revise` | make the next version of a flow from the author's comments | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; on the author's word `CONTRIBUTIONS.md`, `DISPLAYS.md` |
| `flow-approve` | record that the author approves a flow | one entry appended to `APPROVALS.md` |
| `flow-status` | say which version a flow is at and what is missing | nothing |
| `flow-sync` | bring the flow into line with its manuscript after the text of the manuscript was edited | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; when it changes an environment, a line of `WRITING.md` |
| `flow-write` | write the sentences of an article from its flow | the text of the manuscript, and `WRITING.md` |
| `flow-renumber` | put the position ids of an approved flow back in reading order | the ids in `FLOW.md`, `SOURCES.md`, `WRITING.md` and the marker lines of the manuscript, the version line, `RENUMBER_v<integer>.tsv`, and one entry appended to `DECISIONS.md` |

Each description SHALL state the request, and SHALL name `propositions:prop-proofread` for the request to have a flow judged. The plugin SHALL ship no skill that judges a flow.

#### Scenario: The skills directory holds the seven names

- **WHEN** `plugins/flow/skills/` is listed
- **THEN** it holds the directories `flow-approve`, `flow-draft`, `flow-renumber`, `flow-revise`, `flow-status`, `flow-sync` and `flow-write` and no other, and each `SKILL.md` declares the name of its directory

##### Example: which skill a request goes to

| Request | Skill |
| ------- | ----- |
| lay out the flow of the Introduction | `flow:flow-draft` |
| get someone who has not seen it to read this flow from the top | `propositions:prop-proofread` |
| check every sentence of Section 2 of the flow | `propositions:prop-proofread` |
| apply my comments and give me the next version | `flow:flow-revise` |
| I approve this flow | `flow:flow-approve` |
| which version is this, and what is still missing | `flow:flow-status` |
| I edited the manuscript; bring the flow into line with it | `flow:flow-sync` |
| does the manuscript still say what the flow says | `propositions:prop-proofread` |
| write the article from this flow; the flow changed, update the manuscript | `flow:flow-write` |
| the numbers of the positions jump around; put them in order | `flow:flow-renumber` |

### Requirement: The flow plugin depends on propositions and changes none of its files

The manifest `plugins/flow/.claude-plugin/plugin.json` SHALL declare the dependency `propositions`. The skills of `flow` SHALL NOT write a ledger, a structure sidecar, an outline file or a verification record, and no skill of `flow` but `flow:flow-write` SHALL write the manuscript; `flow:flow-renumber` changes the ids in its marker lines, which are comments, and nothing else. A skill of `flow` that needs something done to one of these SHALL name the skill of `propositions` that does it: `propositions:prop-onboard` and `propositions:prop-extract` for a manuscript without a ledger, `propositions:prop-validate` for checking the ledger.

#### Scenario: A manuscript without a ledger

- **WHEN** `flow:flow-draft` is asked to lay out the flow of a manuscript that has no ledger
- **THEN** it says that sources cannot cite ledger propositions, names `propositions:prop-onboard` and `propositions:prop-extract`, and writes no ledger file

### Requirement: What no command checks is said in the output

Each skill of the `flow` plugin that reads a flow, `flow:flow-renumber` excepted, SHALL check, by reading, that both files follow the format, that ids are unique, that every position has one source line, and, in a revision, that every id of the previous version is in the flow file or the removed file. Its output SHALL say, for each of these, that no command checked it. `flow:flow-renumber` has the format, the ids and the source lines checked by `propositions flow check` and SHALL say which checks a command made and which were made by reading. `propositions:prop-proofread` makes none of these checks. To route its work it SHALL read, of the files of a flow, only the version line of `SOURCES.md` and the field line after it when there is one, the section, appendix and idea lines of `FLOW.md` and the ids of its position lines, and the headings and the lines `Read again in:` and `Releases:` of `DECISIONS.md`; reading them is not a check of their format. Every reply it gives the author about a flow, also one that stops before an agent is dispatched or that saves nothing, SHALL say that no command checked the format of the flow files and that it did not check them by reading. That statement is part of its reply; a report it saves under `readers/` is what the agent returned, unchanged. A skill SHALL NOT report a flow as valid, verified or passed.

#### Scenario: The output names the checks that were read

- **WHEN** `flow:flow-status` reads a flow and finds no format problem
- **THEN** its output says that it found none by reading and that no command checked the format, the ids or the source lines

##### Example: the checks in a reply of flow:flow-status

| Check | Line of the reply |
| ----- | ----------------- |
| the format | `- both files follow the format: no problem found (no command checked the format)` |
| the ids | `- ids are unique: no problem found (no command checked the ids)` |
| the source lines | `- every position has one source line: no problem found (no command checked the source lines)` |

#### Scenario: The judging skill says it did not check

- **WHEN** `propositions:prop-proofread` finishes a sequential reading of a flow
- **THEN** its output says that no command checked the format of the flow files and that it did not check them by reading

##### Example: the reply after a sequential reading

| Part of the reply | Text |
| ----------------- | ---- |
| the counts | `v3-read-main-1.md: 2 HIGH, 3 MEDIUM and 1 LOW findings; 2 questions left open.` |
| the statement | `No command checked the format of the flow files, and this skill did not check them by reading either: of SOURCES.md it reads only the version line and the field line, and flow:flow-status reports those checks.` |

#### Scenario: The judging skill reads to route, not to check

- **WHEN** `propositions:prop-proofread` is asked to read the corrected ideas again and an entry of `DECISIONS.md` for the current version holds a line `Read again in:` whose report is not in `readers/` and that no line `Releases:` of a later entry names
- **THEN** it reads that line and the idea lines of `FLOW.md` to dispatch the reading, reports no format problem of its own, and its reply says that no command checked the format and that it did not check it by reading

##### Example: one reading of corrected ideas, routed from the records

| Line read | File | What it routes |
| --------- | ---- | -------------- |
| `> version: 3` | `SOURCES.md` | the version in the name of the report |
| `- Read again in: v3-read-K3-K3-1.md` | `DECISIONS.md`, an entry headed version 3 | one reading of `K3` to `K3`, saved as `v3-read-K3-K3-1.md`, since `readers/` does not hold it |
| `## K3 Why the timetable changed` | `FLOW.md` | `K3` stands in the main sections, so one reader reads from the top to the end of `K3` |

##### Example: what the judging skill reads of each file

| File of the flow | What `propositions:prop-proofread` reads | What for |
| ---------------- | ---------------------------------------- | -------- |
| `SOURCES.md` | the version line and the field line | to name its reports, and to decide whether the task message holds the sentence on support by analogy |
| `FLOW.md` | the section, appendix and idea lines, and the ids of the position lines | to turn a section into a range of ideas and a range into one range for each part, to tell a part that holds no idea, and to tell whether a sentence report has a line for every point and position of its range |
| `DECISIONS.md` | the headings and the lines `Read again in:` and `Releases:` | to find the readings of corrections still owed |
| `REMOVED.md`, `APPROVALS.md` | nothing | |

### Requirement: Judging a flow belongs to prop-proofread and is done by agents that can only read

The request to have a flow judged SHALL be answered by `propositions:prop-proofread`, which judges and SHALL NOT change `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md` or `APPROVALS.md`. It SHALL offer two procedures for a flow and run the one, or both, that the author asks for:

- the sequential reading: the agent `propositions:flow-reader` is given the path of `FLOW.md`, the part to examine and, when the field line says that analogy is not accepted, the fixed sentence on support by analogy, and nothing else, reads the positions in order without looking ahead, and reports findings, each of one of the eight kinds `FORWARD`, `GAP`, `ORDER`, `RETURN`, `REPEAT`, `CONTRA`, `OVERCLAIM`, `WORDING`, with one of the severities `HIGH`, `MEDIUM`, `LOW`, the position, and the question a reader would ask there; at the end it lists the questions still open;
- the sentence check: the agent `propositions:flow-sentence-checker` is given the paths of `FLOW.md` and `DECISIONS.md`, those of the mapping files `RENUMBER_v<integer>.tsv` when there are any, the range of ideas to examine and, when the field line says that analogy is not accepted, the same sentence, and nothing else, and gives every point and every position of the range one line with one of `ok`, `finding` with the number of the item, or `cannot-tell`, against these six items and no other: (1) the sentence holds one main proposition; (2) what the sentence refers to can be identified from this sentence and the ones before it; (3) a sentence that states a gap or a criticism says what the problem is and whether the conclusion still holds; (4) every thread in the positions of an idea is in its point or has a recorded reason for being left out; (5) the sentence does what the author's recorded comment asks of it and no more; (6) the sentence is not a step supported only by analogy. Item (6) applies only when the task message holds the sentence on support by analogy, to a position that gives a claim or the support of one, and not to a position for which an entry of `DECISIONS.md` records the author's words that the step stays as it is and no later entry records a change. Item (5) applies to a sentence that a line `Applied:` of `DECISIONS.md` names as changed; a sentence that an entry names only under `To do in version <integer>:` holds a comment not yet applied, and item (5) does not apply to it. Item (5) does not apply to a sentence when every entry whose line `Applied:` names it is superseded for that sentence by a later line `Supersedes:`; such a sentence is treated as one that no line `Applied:` names. A withdrawn request does not by itself ask the sentence to undo the change: asking for that is a new comment, recorded with its own line `Applied:` or `To do in version <integer>:`. The checker SHALL judge item (5) against the author's words of the entries whose lines `Applied:` name the sentence, all of them together, and SHALL leave out every entry that a later entry supersedes for that sentence, that is, an earlier entry that the line `Supersedes:` of a later entry names, by its heading, for that sentence. An entry is among the entries that cannot all be met when it gives the author's words for the sentence and belongs to a group of such entries that no one sentence could all meet, while for each entry of the group a sentence could meet the rest; an entry without the author's words is never in such a group. The checker SHALL take the remaining entries in this order: when an entry that is not among the entries that cannot all be met gives the author's words and the sentence does not do what it asks, item (5) does not hold, and the note names that request and the headings of the entries that cannot all be met, if any; otherwise, when some entries cannot all be met or any entry has no words of the author that say what was asked of the sentence, item (5) cannot be told, and the note names the headings of the entries that cannot all be met and of the entries without the author's words, so that the author decides; otherwise item (5) holds when the sentence does nothing that none of the entries asks, and does not hold when it does. The line SHALL then give one of the three results as for any sentence, so that it gives `cannot-tell 5` only when no item fails, and a finding lists every item that does not hold; when item (5) cannot be told and another item fails, the note also names what the note of item (5) names.

The fixed sentence on support by analogy SHALL be, word for word, `The field of this article does not accept support by analogy: report each step supported only by analogy.` The field line of `SOURCES.md` says that analogy is not accepted in two cases: it names psychology or a field of psychology and does not say that analogy is accepted, or it says in its own words that analogy is not accepted as support. In these two cases, and in no other, the task message to either agent SHALL hold the sentence. No text of the field line, and no other text of a file of the flow, SHALL go into a task message. An agent SHALL judge support by analogy from the files it is given and not from the sources, and SHALL report nothing of it when the task message does not hold the sentence. The sequential reader SHALL report a step supported only by analogy as a finding of kind `GAP`, whose question begins with `Analogy:` and asks for the direct evidence; the sentence checker as `finding 6`, or `cannot-tell 6` when the text of the flow does not say what the cited study is about. The reply to the author SHALL list these findings with the direct evidence that is missing.

Both agents SHALL be shipped by the `propositions` plugin and SHALL have the tool `Read` and no other. A reader SHALL be a fresh agent for each reading and SHALL NOT be given `SOURCES.md`, `REMOVED.md`, the conversation, an earlier version or an earlier report. The main sections and each appendix SHALL be read by separate readers, the appendix reader reading the main sections first as context. A flow with no idea before its first appendix line has no main sections to read: its whole flow is its appendices. A sequential reading of the whole flow SHALL dispatch one reader for each part that holds an idea: the main sections when an idea stands before the first appendix line, and each appendix that holds an idea; a part with no idea SHALL get no reader, and the reply SHALL name it and say that it holds no idea. Each agent SHALL be dispatched in the foreground, and what it returns SHALL be saved only after it has returned; no wake-up SHALL be scheduled for it. A request to read the corrected ideas again SHALL be taken as a sequential reading over the ranges of the readings still owed, as `plugins/flow/docs/FLOW.md` defines them, without asking the author for a part. When the part the author names holds no idea, the main sections of a flow with no idea before its first appendix line, or a section or an appendix without ideas, no agent SHALL be dispatched and nothing saved, and the reply SHALL say that the part holds no idea. When the directory of the flow holds no `FLOW.md`, no agent SHALL be dispatched. `propositions:prop-proofread` SHALL save each finished report under `readers/` of the flow, named as the format gives, and SHALL write no other file of the flow; a reply that examined nothing, an empty reply and a reply that is not a finished report SHALL NOT be saved: a sequential-reading report is finished when it ends with its line `Read:`, and a sentence report when every point and every position of the range has its line. For a reply that examined nothing, the reply to the author SHALL give the reason the agent gave; for an empty reply or a reply that is not a finished report, it SHALL show the author what came back and say that the reading, or the check, is to be run again. A point or position that a sentence report does not list has not been examined.

#### Scenario: The reader is not given the sources

- **WHEN** `propositions:prop-proofread` dispatches `propositions:flow-reader`
- **THEN** the task message names `FLOW.md` and the part to examine, and names no other file, whether or not it holds the sentence on support by analogy

##### Example: the task message of a reader

| Part to examine | Task message | Files it names |
| --------------- | ------------ | -------------- |
| the main sections | `flow/FLOW.md; part: the main sections` | `FLOW.md` |
| Appendix B | `flow/FLOW.md; part: appendix B` | `FLOW.md` |
| ideas `K3` to `K5` | `flow/FLOW.md; part: K3-K5` | `FLOW.md` |

#### Scenario: A finding has a kind from the list

- **WHEN** a reader reports that a position uses a term defined two ideas later
- **THEN** the finding is of kind `FORWARD`, has a severity, names the position and is written as a question

##### Example: a finding line of a reader's report

| What the reader met at `K4.2` | Line of the report |
| ----------------------------- | ------------------ |
| "the second ferry", which only `K5.1` introduces | `FORWARD \| HIGH \| K4.2 \| What is the second ferry, which only K5.1 introduces?` |

##### Example: findings and their kinds

| What the reader met | Kind |
| ------------------- | ---- |
| a symbol used before the position that defines it | `FORWARD` |
| a claim whose reason is not given before the next claim builds on it | `GAP` |
| an example placed before the question it illustrates | `ORDER` |
| a topic closed in one idea and taken up again three ideas later | `RETURN` |
| a sentence that says again what an earlier position said, with no new use | `REPEAT` |
| two positions that give the same quantity two different signs | `CONTRA` |
| a point that states more than its positions support | `OVERCLAIM` |
| a sentence the reader cannot parse | `WORDING` |

#### Scenario: A sentence report lists every sentence it examined

- **WHEN** the sentence check is run on ideas `K1` to `K3`, which hold three points and eleven positions, and in each row of the Example below no item fails but the one its line names
- **THEN** the report holds fourteen lines, one for each, and each line gives `ok`, `finding` with an item number, or `cannot-tell`

##### Example: lines of a sentence report

| Sentence | Line of the report |
| -------- | ------------------ |
| a point that joins three unrelated statements | `K2 point \| finding 1 \| three statements: ...` |
| a position that says "its inequality" with no inequality named before | `K2.3 \| finding 2 \| "its inequality": none named in K2.3 or before` |
| a position with one statement and nothing unnamed | `K2.4 \| ok` |
| a point that a line `Applied:` names as changed, when the one entry that names it gives no words of the author for that change | `K3 point \| cannot-tell 5 \| Applied: names it as changed; 2026-12-01, version 2 gives no words of the author for that change` |

#### Scenario: The flow is unchanged by a judging

- **WHEN** `propositions:prop-proofread` finishes a procedure on a flow
- **THEN** the SHA-256 of `FLOW.md` and of `SOURCES.md` are what they were before, and the only new files are under `readers/`

##### Example: the directory before and after a sequential reading of the main sections

| File | Before | After |
| ---- | ------ | ----- |
| `FLOW.md` | SHA-256 `9995fb9c0ea57b55cd255f6e8e054bd32c9eb18c23ddf3301d29b7cc6c2335b5` | SHA-256 `9995fb9c0ea57b55cd255f6e8e054bd32c9eb18c23ddf3301d29b7cc6c2335b5` |
| `SOURCES.md` | SHA-256 `4cee9503f5ee2027abc5ae2882f873b9e964db6762ed59b9e7b24cd829de94ab` | SHA-256 `4cee9503f5ee2027abc5ae2882f873b9e964db6762ed59b9e7b24cd829de94ab` |
| `readers/` | `v3-read-appendix-A-1.md` | `v3-read-appendix-A-1.md` and `v3-read-main-1.md` |

#### Scenario: A flow with main sections is read by one reader for each part

- **WHEN** an idea of `FLOW.md` stands in its main sections, every appendix of the flow holds an idea, and the author asks for a sequential reading of the whole flow
- **THEN** one reader is dispatched for the main sections and one for each appendix

##### Example: the readers of a flow with main sections

| The flow | Readers for the whole flow |
| -------- | -------------------------- |
| main sections and Appendices A and B | three: the main sections, Appendix A, Appendix B |
| main sections and no appendix | one: the main sections |

#### Scenario: A flow of appendices only is read without a reading of the main sections

- **WHEN** the first idea of `FLOW.md` stands after its first appendix line and the author asks for a sequential reading of the whole flow
- **THEN** one reader is dispatched for each appendix that holds an idea and none for the main sections

##### Example: the readers of the whole flow

| The flow | Readers for the whole flow |
| -------- | -------------------------- |
| Appendix A only, with no idea before it | one: Appendix A |

#### Scenario: An appendix with no idea gets no reader

- **WHEN** an idea of `FLOW.md` stands before its first appendix line, the flow has two appendices, Appendix A, which holds an idea, and Appendix B, which holds none, and the author asks for a sequential reading of the whole flow
- **THEN** one reader is dispatched for the main sections and one for Appendix A, none for Appendix B, and the reply names Appendix B and says that it holds no idea

##### Example: the readers of a flow with an appendix that holds no idea

| The flow | Readers for the whole flow |
| -------- | -------------------------- |
| main sections, Appendix A, and Appendix B with no idea | two: the main sections, Appendix A |

#### Scenario: A reader is waited for in the foreground

- **WHEN** `propositions:prop-proofread` dispatches a reader
- **THEN** it waits for the reader to return before it saves the report, and schedules no wake-up for it

##### Example: one reading, dispatched and saved

| Step | What happens |
| ---- | ------------ |
| 1 | `propositions:flow-reader` is dispatched in the foreground for Appendix A of version 3 |
| 2 | the skill waits for it; no wake-up is scheduled |
| 3 | the reader returns a report that ends `Read: 4 points and 17 positions, from A1 to A4.` |
| 4 | the report is saved as `v3-read-appendix-A-1.md` |

##### Example: dispatching and saving

| How the agent was dispatched | When the report is saved |
| ---------------------------- | ------------------------ |
| in the foreground, waited for | after the agent has returned |
| in the background with a wake-up scheduled | not done: the procedure does not dispatch so |

#### Scenario: A comment not yet applied is not judged by item 5

- **WHEN** an entry of `DECISIONS.md` names `K2.3` only under `To do in version 4:` and the sentence check runs on version 3
- **THEN** the line of `K2.3` does not give `finding 5`

##### Example: when item 5 applies

| What `DECISIONS.md` says of `K2.3` | Item 5 for `K2.3` |
| ---------------------------------- | ----------------- |
| a line `Applied:` names `K2.3` as reworded | applies |
| only a line `To do in version 4:` names `K2.3` | does not apply |
| no entry names `K2.3` | does not apply |
| a line `Applied:` names `K2.3` only in entries that a later line `Supersedes:` replaces for `K2.3` | does not apply |

#### Scenario: Two entries that agree on a sentence are both met

- **WHEN** the lines `Applied:` of the entries `2026-12-01, version 2` and `2026-12-02, version 3` both name `K4.2`, the first asking it to name the second ferry and the second asking it to give that ferry's departure time, and no other item fails for `K4.2`
- **THEN** item 5 of `K4.2` is judged against both entries together: it holds when `K4.2` does what each of them asks and nothing that neither of them asks, and it does not hold when `K4.2` leaves one of them undone

##### Example: two entries that agree on a sentence

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: name the second ferry; `2026-12-02, version 3`: give its departure time | "The second ferry leaves at 7:10." | `K4.2 \| ok` |
| `2026-12-01, version 2`: name the second ferry; `2026-12-02, version 3`: give its departure time | "A second ferry also runs." | `K4.2 \| finding 5 \| no departure time, which 2026-12-02, version 3 asks for` |

#### Scenario: Two entries that conflict on a sentence go to the author

- **WHEN** the line `Applied:` of the entry `2026-12-01, version 2` names `K4.2` for adding the fare, the line `Applied:` of the entry `2026-12-02, version 3` names `K4.2` for dropping the fare, and no other item fails for `K4.2`
- **THEN** the line of `K4.2` gives `cannot-tell 5`, and its note names both entries by their headings

##### Example: two entries that conflict on a sentence

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: drop the fare | "The fare of the second ferry is 40 crowns." | `K4.2 \| cannot-tell 5 \| conflicting entries: 2026-12-01, version 2 (add the fare); 2026-12-02, version 3 (drop the fare)` |

#### Scenario: Reading the corrected ideas again takes its ranges from the records

- **WHEN** the author asks to read the corrected ideas again
- **THEN** the skill asks for no part, runs one sequential reading for each report named by a line `Read again in:` of an entry for the current version that is not yet in `readers/` and that no line `Releases:` of a later entry names, and runs none when there is no such report

##### Example: the readings of the corrections

| Lines `Read again in:` of version 3 and `readers/` | Readings run |
| -------------------------------------------------- | ------------ |
| `v3-read-K3-K3-1.md`, not in `readers/` | one, saved as `v3-read-K3-K3-1.md` |
| `v3-read-K3-K3-1.md` and `v3-read-B2-B2-1.md`, neither in `readers/` | two |
| `v3-read-K3-K3-1.md`, already in `readers/` | none: that reading has been made |
| no such line | none |

#### Scenario: A conflict on a sentence that fails another item gives that finding

- **WHEN** the lines `Applied:` of the entries `2026-12-01, version 2` and `2026-12-02, version 3` name `K4.2`, the first for adding the fare and the second for dropping it, and `K4.2` joins three unrelated statements, and no item other than item 1 fails for `K4.2`
- **THEN** the line of `K4.2` gives `finding 1`, and its note also names both entries by their headings

##### Example: a conflict on a sentence that fails another item

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: drop the fare | "The second ferry leaves at 7:10, the harbour café opens at six, and the fare is 40 crowns." | `K4.2 \| finding 1 \| three statements: the departure, the café and the fare; conflicting entries: 2026-12-01, version 2 (add the fare); 2026-12-02, version 3 (drop the fare)` |

#### Scenario: An entry without the author's words among several

- **WHEN** the lines `Applied:` of the entries `2026-12-01, version 2` and `2026-12-02, version 3` name `K4.2`, the first holds no words of the author that say what was asked of `K4.2`, and the second asks `K4.2` to give the departure time of the second ferry, and no other item fails for `K4.2`
- **THEN** the line of `K4.2` gives `finding 5` when `K4.2` gives no departure time, and `cannot-tell 5` when it gives one

##### Example: an entry without the author's words among several

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: no words of the author; `2026-12-02, version 3`: give the second ferry's departure time | "A second ferry also runs." | `K4.2 \| finding 5 \| no departure time, which 2026-12-02, version 3 asks for` |
| `2026-12-01, version 2`: no words of the author; `2026-12-02, version 3`: give the second ferry's departure time | "The second ferry leaves at 7:10." | `K4.2 \| cannot-tell 5 \| 2026-12-01, version 2 gives no words of the author for its change` |

#### Scenario: A superseded entry is left out of item 5

- **WHEN** the lines `Applied:` of `2026-12-01, version 2` and `2026-12-02, version 3` name `K4.2`, the first for adding the fare and the second for giving the departure time without the fare, and the line `Supersedes:` of the entry `2026-12-03, version 3` names `2026-12-01, version 2` for `K4.2`, or no entry supersedes it, and no other item fails for `K4.2`
- **THEN** with that line `K4.2` is judged against `2026-12-02, version 3` alone, and without it the two entries cannot all be met

##### Example: a superseded entry is left out

| Entries whose `Applied:` names `K4.2`, and what each asked | Line `Supersedes:` of `2026-12-03, version 3` | `K4.2` | Line of the report |
| ---------------------------------------------------------- | --------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: give the second ferry's departure time without the fare | `(2026-12-01, version 2) for K4.2` | "The second ferry leaves at 7:10." | `K4.2 \| ok` |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: give the second ferry's departure time without the fare | `(2026-12-01, version 2) for K4.2` | "The fare of the second ferry is 40 crowns." | `K4.2 \| finding 5 \| the fare, which 2026-12-02, version 3 leaves out` |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: give the second ferry's departure time without the fare | none | "The fare of the second ferry is 40 crowns." | `K4.2 \| cannot-tell 5 \| conflicting entries: 2026-12-01, version 2 (add the fare); 2026-12-02, version 3 (drop the fare)` |

#### Scenario: A sentence whose every entry is withdrawn has no item 5

- **WHEN** the only entry whose line `Applied:` names `K4.2` is `2026-12-01, version 2`, which added the fare, the line `Supersedes:` of `2026-12-03, version 3`, written from the words "I withdraw my request to add the fare to K4.2.", names it for `K4.2`, and no other item fails for `K4.2`
- **THEN** item 5 does not apply to `K4.2`, and the line of `K4.2` gives `ok` whether or not `K4.2` gives the fare

##### Example: a sentence whose every entry is withdrawn

| Entries whose `Applied:` names `K4.2`, and what each asked | Line `Supersedes:` of `2026-12-03, version 3` | `K4.2` | Line of the report |
| ---------------------------------------------------------- | --------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare | `(2026-12-01, version 2) for K4.2` | "The fare of the second ferry is 40 crowns." | `K4.2 \| ok` |
| `2026-12-01, version 2`: add the fare | `(2026-12-01, version 2) for K4.2` | "The second ferry leaves at 7:10." | `K4.2 \| ok` |

#### Scenario: A conflict with a further entry that is not met gives finding 5

- **WHEN** the lines `Applied:` of `2026-12-01, version 2`, `2026-12-02, version 3` and `2026-12-02, version 3 (2)` name `K4.2`, the first two adding and dropping the fare and the third asking for the departure time of the second ferry, `K4.2` gives no departure time, and no other item fails for `K4.2`
- **THEN** the line of `K4.2` gives `finding 5`, and its note names the departure time asked for and both conflicting entries by their headings

##### Example: a conflict with a further entry that is not met

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: drop the fare; `2026-12-02, version 3 (2)`: give the second ferry's departure time | "The fare of the second ferry is 40 crowns." | `K4.2 \| finding 5 \| no departure time, which 2026-12-02, version 3 (2) asks for; conflicting entries: 2026-12-01, version 2 (add the fare); 2026-12-02, version 3 (drop the fare)` |

#### Scenario: An entry without the author's words while the others conflict

- **WHEN** the lines `Applied:` of `2026-12-01, version 2` and `2026-12-02, version 3` name `K4.2` for adding and dropping the fare, the line `Applied:` of `2026-12-02, version 3 (2)` names `K4.2` and that entry holds no words of the author that say what was asked of it, and no other item fails for `K4.2`
- **THEN** the line of `K4.2` gives `cannot-tell 5`, and its note names the two conflicting entries and the entry without the author's words

##### Example: an entry without the author's words while the others conflict

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: add the fare; `2026-12-02, version 3`: drop the fare; `2026-12-02, version 3 (2)`: no words of the author | "The fare of the second ferry is 40 crowns." | `K4.2 \| cannot-tell 5 \| conflicting entries: 2026-12-01, version 2 (add the fare); 2026-12-02, version 3 (drop the fare); 2026-12-02, version 3 (2) gives no words of the author for its change` |

#### Scenario: More than one entry without the author's words

- **WHEN** the lines `Applied:` of `2026-12-01, version 2`, `2026-12-02, version 3` and `2026-12-02, version 3 (2)` name `K4.2`, the first two hold no words of the author that say what was asked of `K4.2`, the third asks for the departure time of the second ferry, and no other item fails for `K4.2`
- **THEN** the line of `K4.2` gives `finding 5` when `K4.2` gives no departure time, and `cannot-tell 5` naming both entries without words when it gives one

##### Example: more than one entry without the author's words

| Entries whose `Applied:` names `K4.2`, and what each asked | `K4.2` | Line of the report |
| ---------------------------------------------------------- | ------ | ------------------ |
| `2026-12-01, version 2`: no words of the author; `2026-12-02, version 3`: no words of the author; `2026-12-02, version 3 (2)`: give the second ferry's departure time | "A second ferry also runs." | `K4.2 \| finding 5 \| no departure time, which 2026-12-02, version 3 (2) asks for` |
| `2026-12-01, version 2`: no words of the author; `2026-12-02, version 3`: no words of the author; `2026-12-02, version 3 (2)`: give the second ferry's departure time | "The second ferry leaves at 7:10." | `K4.2 \| cannot-tell 5 \| 2026-12-01, version 2 and 2026-12-02, version 3 give no words of the author for their changes` |

#### Scenario: A part that holds no idea is not dispatched

- **WHEN** the author asks for a sequential reading of the main sections of a flow whose first idea stands after its first appendix line
- **THEN** no reader is dispatched, nothing is saved, and the reply says that the main sections hold no idea

##### Example: parts that hold no idea

| The author asks to read | The flow | Dispatched |
| ----------------------- | -------- | ---------- |
| the main sections | its first idea stands after `# Appendix A. Proofs` | nothing: the part holds no idea |
| Section 3 | `# Section 3. Data` is followed by `# Section 4. Results`, with no idea between them | nothing: the part holds no idea |
| Appendix B | `# Appendix B. Tables` is the last line of the flow | nothing: the part holds no idea |
| Section 2 | Section 2 holds `K2` to `K4` | one reader, over `K2` to `K4` |

#### Scenario: An unfinished report is not saved

- **WHEN** the sentence check of `K1` to `K3`, which hold three points and eleven positions, returns thirteen lines and none for `K3.4`
- **THEN** nothing is saved, the author is shown what came back, and the reply says that the check is to be run again

##### Example: replies that are and are not finished reports

| Procedure | What came back | Saved |
| --------- | -------------- | ----- |
| sequential reading of the main sections | findings, then `Read: 3 points and 11 positions, from K1 to K3.` | yes |
| sequential reading of the main sections | findings, and no line `Read:` at the end | no |
| sentence check of `K1` to `K3` | fourteen lines, one for each point and position | yes |
| sentence check of `K1` to `K3` | thirteen lines, none for `K3.4` | no |

#### Scenario: The field decides whether support by analogy is reported

- **WHEN** a judging is asked for and the second line of `SOURCES.md` is a field line that says that analogy is not accepted
- **THEN** the task message holds the fixed sentence and no word of the field line, and with any other second line it holds neither

##### Example: a step supported only by analogy, as the two agents report it

`K4.5` claims that ferry passengers who choose their seat judge the crossing as shorter, and `K4.6` gives as its support a study of office workers who chose their music.

| Second line of `SOURCES.md` | Line of the sequential reading | Line of the sentence check, when no other item fails |
| --------------------------- | ------------------------------ | ---------------------------------------------------- |
| `> field: psychology` | `GAP \| MEDIUM \| K4.6 \| Analogy: which study of ferry passengers, and not of office workers, shows that choosing shortens the time they feel?` | `K4.6 \| finding 6 \| the study is about office workers; missing: a study in which ferry passengers choose their seat` |
| `> field: mathematics` | none for the analogy | `K4.6 \| ok` |
| a section line | none for the analogy | `K4.6 \| ok` |

## REMOVED Requirements

### Requirement: The flow plugin ships no executable code

**Reason**: `flow:flow-renumber` runs the command-line tool, and an installed plugin has no way to name the files of another plugin, so the `flow` plugin fetches the tool itself.
**Migration**: the requirement "The flow plugin runs one pinned tool and no other program" says what the plugin may hold.

## ADDED Requirements

### Requirement: The flow plugin runs one pinned tool and no other program

The only source files under `plugins/flow/` (`.py`, `.sh`, `.swift`, or a file with a shebang) SHALL be `hooks/fetch-cli.sh` and `hooks/run-cli.sh`. They SHALL be those of `plugins/propositions/hooks/` with the name of the plugin changed and nothing else: the first fetches the binary that `hooks/cli.lock` names, in the background when a session starts, on macOS only, into the data directory of the `flow` plugin and no other; the second runs that binary only when it has the pinned SHA-256, and otherwise prints one line that begins `flow: NOT RUN` and exits with 3. `hooks/cli.lock` and `hooks/hooks.json` SHALL be byte for byte those of the `propositions` plugin.

No `SKILL.md` or document of the plugin SHALL hold a program handed to an interpreter. The only command lines in the text of the plugin SHALL be `shasum -a 256 FLOW.md SOURCES.md`, run in the directory of the flow, and in `flow-renumber` the five that call `run-cli.sh` with `flow check`, `flow renumber`, `flow renumber` with `--write`, `flow renumber-check` and `flow markers`.

#### Scenario: The tool is not there

- **WHEN** `flow:flow-renumber` runs `run-cli.sh` and the pinned binary is not in the data directory of the plugin
- **THEN** the line begins `flow: NOT RUN`, and the skill changes no file, says so and does not work out ids by hand

##### Example: text that is and is not allowed in the flow plugin

| Text or file in the plugin | Allowed |
| -------------------------- | ------- |
| `shasum -a 256 FLOW.md SOURCES.md` | yes |
| the line of `flow-renumber` that calls `run-cli.sh` with `flow renumber-check` | yes |
| the same line with `flow id` | no |
| a fenced block beginning `python3 - <<'PY'` | no |
| `jq '.version' file.json` | no |
| a file `plugins/flow/scripts/check.sh` | no |
| `hooks/run-cli.sh` with one byte changed | no |

### Requirement: Renumbering shows the places first and is checked before anything else changes

`flow:flow-renumber` SHALL run the dry run and show the author the positions whose ids are out of order, and SHALL renumber only a flow that stands as approved and only after the author says so in the message being answered. Directly after the write, and before any other change, it SHALL run the check that puts the earlier ids back; when that check does not end with exit code 0 it SHALL change nothing more and say so. It SHALL then change, by the mapping file and from the text as it was, the ids in the marker lines of the manuscript, in `WRITING.md` outside the author's words, and in the notes and sources of `SOURCES.md` outside the tags, where the text means a position. It SHALL run the marker command over every idea before and after: there is no marker problem, no position out of order and no command it could not follow, and the positions without a marker afterwards SHALL be those without one before, under their new ids. Only then SHALL it append the entry of the renumbering. It SHALL NOT renumber a flow whose manuscript has markers that fail this before the write or cannot be changed. It SHALL NOT change a record of an earlier version, and it SHALL name `flow:flow-approve` as the next step.

#### Scenario: The flow does not stand as approved

- **WHEN** the author asks to renumber a flow that was changed after its last approval
- **THEN** the skill shows no list to agree to, changes no file and names `flow:flow-status`

##### Example: what a run does

| State | What the skill does |
| ----- | ------------------- |
| every id is in order | says so and stops |
| the flow has a format problem | lists it, names `flow:flow-revise` and stops |
| the author wants the order at one place changed first | changes nothing and names `flow:flow-revise` |
| the check after the write ends with 1 | stops, shows what it reports, and changes no note, marker or record |
| the manuscript has a marker problem before the renumbering | stops and changes nothing |
| a run was interrupted after the write | finishes the renumbering, with the manuscript put back to the revision before it |
| a marker still has its earlier id after the change, in a manuscript written in part | the positions without a marker differ, and the skill puts the marker right before it writes the entry |
