## MODIFIED Requirements

### Requirement: Reporting the state runs nothing and writes nothing

`flow:flow-status` SHALL report the version, which of the four conditions of the version hold and which do not, each condition given in the words of the last section of `plugins/flow/docs/FLOW.md`, the text of its numbered item up to the first colon, followed by the first sentence after the colon, including that a flow with no idea before its first appendix line needs no reading of main sections and that an appendix with no idea needs no reading, the positions whose source line holds `author to decide`, for version 1 the claims with no support given that no later entry settles, whether the flow stands as approved, and the one skill that does the next thing. When more than one thing is missing, it SHALL name the skill for the first of them in this order: a change or an item the version owes, content of version 1 that is not yet settled while version 1 has had no reading, a sequential reading of the whole flow, a reading of the corrections, a format problem, the author's approval. When the directory holds no file of a flow, it SHALL say so and name `flow:flow-draft`; when it holds a file of a flow but no `FLOW.md`, it SHALL say which files it holds and name no skill; in both cases it SHALL read nothing more and report no condition. When the directory holds `FLOW.md` and no `SOURCES.md`, or a `SOURCES.md` whose first line is not its version line, it SHALL say which of the two is lacking, name no skill, read nothing more and report no condition. A report that a line `Read again in:` names and that a line `Releases:` of a later entry names SHALL NOT be reported as missing. It SHALL list, beside the conditions and without a bearing on them or on the next skill: for each section or appendix with a position whose source line names a cited work, the last finished check that covers it with the positions so citing that an entry after the entry of that check gives as added or changed, or that no finished check covers it; the last check of the current version when it has no entry; and each display that `DISPLAYS.md` gives as to be made or to be redrawn. The entry of a check is the first that has a line `Applied:` and names its directory, and the sections it covers are those whose answers it holds. The one command it runs SHALL be the one that computes the two SHA-256 values; it lists files with the Glob tool and counts by reading. It SHALL invoke no skill and no agent and SHALL write no file.

#### Scenario: The next skill is named, not run

- **WHEN** `flow:flow-status` finds that the version owes no change and no item and has had no sequential reading
- **THEN** its report names `propositions:prop-proofread` as the next step and no agent has been started

##### Example: a version with no sequential reading

| Version 3 has had no sequential reading, and | Next |
| -------------------------------------------- | ---- |
| owes no change and no item | `propositions:prop-proofread` |
| still owes an item | `flow:flow-revise` |

##### Example: the last line of a report of flow:flow-status

| The next step | Last line of the report |
| ------------- | ----------------------- |
| a sequential reading | `Next: propositions:prop-proofread; this skill started no skill and no agent.` |
| the author's approval | `Next: flow:flow-approve; this skill started no skill and no agent.` |

#### Scenario: A directory without a flow is reported and nothing more is read

- **WHEN** `flow:flow-status` is asked about a directory that holds no `FLOW.md`
- **THEN** it reports no condition, says which files of a flow the directory holds, and names `flow:flow-draft` only when it holds none

##### Example: directories without a flow

| The directory holds | The report | Next |
| ------------------- | ---------- | ---- |
| no file of a flow | there is no flow to report on | `flow:flow-draft` |
| `SOURCES.md` and `readers/` only | there is no flow to report on; it holds `SOURCES.md` and `readers/` | no skill |

#### Scenario: The first missing thing names the next skill

- **WHEN** version 3 still owes an item and has had no sequential reading
- **THEN** the report names `flow:flow-revise` as the next step

##### Example: what is missing and the skill named

| What is missing in version 3 | Next |
| ---------------------------- | ---- |
| an item owed, and the sequential reading | `flow:flow-revise` |
| the sequential reading, and the reading of the corrections | `propositions:prop-proofread` |
| the reading of the corrections, and a format problem is listed | `propositions:prop-proofread` |
| only a format problem is listed | `flow:flow-revise` |
| nothing; the flow does not stand as approved | `flow:flow-approve` |
| nothing; the flow stands as approved | `flow:flow-write`, when the author wants the sentences written |

#### Scenario: Version 1 holds content that is not yet settled

- **WHEN** version 1 has had no reading, owes no change and no item, and the source line of `K5.4` holds `author to decide`
- **THEN** the report lists `K5.4` and names `flow:flow-revise` as the next step

##### Example: version 1 and the skill named

| Version 1 | Next |
| --------- | ---- |
| a source line holds `author to decide`; no reading | `flow:flow-revise`, within version 1 |
| `K5.1` is listed as a claim with no support given, and no later entry names it; no reading | `flow:flow-revise`, within version 1 |
| `K5.1` was listed so, and a later entry records the author's word that it stays as it is; no reading | `propositions:prop-proofread` |
| a source line holds `author to decide`; a reading of the whole flow is in `readers/` | `flow:flow-approve`: the content is listed, and is not one of the four conditions |

#### Scenario: A flow with main sections needs a reading of the main sections

- **WHEN** an idea of `FLOW.md` of version 3 stands in its main sections, the flow has one appendix, Appendix A, which holds an idea, and `readers/` holds `v3-read-appendix-A-1.md`
- **THEN** the report gives the condition of the sequential reading as holding when `readers/` also holds `v3-read-main-1.md`, and otherwise as not holding, because there is no reading of the main sections

##### Example: the sequential reading of a flow with main sections

| The flow | Reports in `readers/` | The condition |
| -------- | --------------------- | ------------- |
| main sections and Appendix A | `v3-read-main-1.md`, `v3-read-appendix-A-1.md` | holds |
| main sections and Appendix A | `v3-read-appendix-A-1.md` | does not hold: no reading of the main sections |

#### Scenario: A flow of appendices only needs no reading of main sections

- **WHEN** the first idea of `FLOW.md` of version 3 stands after its first appendix line, the flow has one appendix, and `readers/` holds `v3-read-appendix-A-1.md`
- **THEN** the report gives the condition of the sequential reading as holding

##### Example: the sequential reading of version 3

| The flow | Reports in `readers/` | The condition |
| -------- | --------------------- | ------------- |
| Appendix A only, with no idea before it | `v3-read-appendix-A-1.md` | holds |

#### Scenario: An appendix with no idea needs no reading

- **WHEN** an idea of `FLOW.md` of version 3 stands before its first appendix line, the flow has two appendices, Appendix A, which holds an idea, and Appendix B, which holds none, and `readers/` holds `v3-read-main-1.md` and `v3-read-appendix-A-1.md`
- **THEN** the report gives the condition of the sequential reading as holding, and no reading of Appendix B as missing

##### Example: the sequential reading of a flow with an appendix that holds no idea

| The flow | Reports in `readers/` | The condition |
| -------- | --------------------- | ------------- |
| main sections, Appendix A, and Appendix B with no idea | `v3-read-main-1.md`, `v3-read-appendix-A-1.md` | holds |

#### Scenario: A version that cannot be read is reported and nothing more is read

- **WHEN** `flow:flow-status` is asked about a directory that holds `FLOW.md` and a `SOURCES.md` whose first line is `# Section 1. Introduction`
- **THEN** it reports no condition, says that the first line of `SOURCES.md` is not a version line, and names no skill

##### Example: a first line that is not a version line

| The directory holds | The report | Next |
| ------------------- | ---------- | ---- |
| `FLOW.md`, and a `SOURCES.md` whose first line is not a version line | the version cannot be read; the first line of `SOURCES.md` is not a version line | no skill |

#### Scenario: A flow file without a sources file is reported and nothing more is read

- **WHEN** `flow:flow-status` is asked about a directory that holds `FLOW.md` and no `SOURCES.md`
- **THEN** it reports no condition, says that `SOURCES.md` is lacking, points to the section "A flow in an earlier format" of the format document, and names no skill

##### Example: directories whose version cannot be read

| The directory holds | The report | Next |
| ------------------- | ---------- | ---- |
| `FLOW.md` and no `SOURCES.md` | the version cannot be read; it holds `FLOW.md` and no `SOURCES.md` | no skill |

#### Scenario: What is open beside the conditions

- **WHEN** the four conditions of version 4 hold, the finished check `citations/v3-1/` covers Section 2, `K3.4` of that section, which cites a work, was changed in version 4, and `DISPLAYS.md` gives Table 1 as to be made
- **THEN** the report lists `K3.4` as changed since the check and Table 1 as to be made, gives the four conditions as holding, and names `flow:flow-approve` when the flow does not stand as approved

##### Example: what the report says of the citations of Section 2

| The checks and the entries | Section 2 |
| -------------------------- | --------- |
| no `citations/` | not checked |
| `citations/v3-1/` with its entry, which holds only `section-3.json` | not checked |
| `citations/v3-1/` with its entry, which holds `section-2.json`; no later entry changes a position that cites a work | `citations/v3-1/`, changed since: none |
| the same; a later entry names `citations/v3-1/` too and changes `K3.4` | `citations/v3-1/`, changed since: `K3.4` |
| the same; a later entry only moves `K3.5` | `citations/v3-1/`, changed since: none |
| `citations/v4-1/`, which no entry names, holds `section-2.json` | not checked; `citations/v4-1/` is not finished |
