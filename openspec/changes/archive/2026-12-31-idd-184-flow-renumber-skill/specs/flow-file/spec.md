## MODIFIED Requirements

### Requirement: Ideas and positions carry identifiers that are never reused

An idea id SHALL be one capital letter followed by an integer, optionally followed by one lower-case letter that marks an idea split off from, or inserted after, the idea with the same letter and integer. A position id SHALL be formed when the position is created, from the idea it is created in: the id of that idea without its lower-case letter, a period, and an integer. The prefix of a position id SHALL NOT change afterwards, except by a renumbering, as the requirement "A renumbering is a version in which only position ids differ" says: a position that has moved to another idea stands under an idea whose id its own id need not begin with, and that SHALL NOT be reported as a format problem. Within one flow, every idea id SHALL be unique and every position id SHALL be unique. A position SHALL keep its id when it is reworded and when it moves to another idea. A new position SHALL take the next integer that has not been used for that letter and integer in the flow file or in the removed file. An id that has left the flow SHALL NOT be given to another position before the next renumbering. After one, an id that `REMOVED.md` holds under a heading of an earlier version than that of the last mapping file SHALL NOT count as used.

#### Scenario: A reworded position keeps its id

- **WHEN** the content of position `K3.4` is reworded in a revision
- **THEN** the line still begins `- K3.4 |`

##### Example: a position before and after it is reworded

| Version | Line of `FLOW.md` |
| ------- | ----------------- |
| 2 | `- K3.4 \| claim \| The second ferry was withdrawn in March.` |
| 3, after the rewording | `- K3.4 \| claim \| The second ferry was withdrawn on 4 March.` |

#### Scenario: A new position takes an unused number

- **WHEN** a position is added to idea `K3b` and the ids `K3.1` to `K3.6` are in the flow file and `K3.7` is in the removed file
- **THEN** the new position is `K3.8`

##### Example: the id a new position takes

| Ids in `FLOW.md` | Ids in `REMOVED.md` | Idea the position is added to | Id of the new position |
| ---------------- | ------------------- | ----------------------------- | ---------------------- |
| `K3.1` to `K3.6` | `K3.7` | `K3b` | `K3.8` |
| `K3.1` to `K3.6` | none | `K3` | `K3.7` |
| `K4.1`, `K4.2` | `K4.3` | `K4` | `K4.4` |

##### Example: ids that are and are not well formed

| Id | Kind | Well formed | Notes |
| -- | ---- | ----------- | ----- |
| `K3` | idea | yes | |
| `K3b` | idea | yes | split off from K3 |
| `K03` | idea | yes | read as written; leading zeros are not removed |
| `k3` | idea | no | lower-case letter first |
| `K3.4` | position | yes | created under K3 or K3b |
| `K3b.4` | position | no | a position id drops the lower-case letter |
| `K3.4a` | position | no | no letter after the number |

#### Scenario: A moved position keeps the prefix of the idea it was created in

- **WHEN** position `K3.6`, created under idea `K3`, is moved to idea `K4`
- **THEN** its line still begins `- K3.6 |`, now under `K4`, and a skill that checks the format of the file reports no format problem for it

##### Example: positions and the ideas they stand under

| Position | Created under | Stands under | Format problem |
| -------- | ------------- | ------------ | -------------- |
| `K3.6` | `K3` | `K4` | none: the prefix stays that of the idea it was created in |
| `K3.9` | `K3b` | `K3b` | none: a position of `K3b` is written `K3.<integer>` |
| `K4.2` | `K4` | `K4` | none |

### Requirement: A position that leaves the flow moves to the removed file

A position SHALL NOT be deleted. A position that leaves the flow SHALL be moved into the file `REMOVED.md` beside the flow file: its position line as written, followed by its source line as written, under a line `## removed from <idea id> in version <integer>: <reason in one sentence>`. Every position id that was in the previous version SHALL be in the flow file or in the removed file, in exactly one of them, the ids of the previous version being read through the mapping file when a renumbering lies between the two and once.

#### Scenario: A dropped position is kept

- **WHEN** a revision drops position `K3.5` because its content is said by `K2.1`
- **THEN** the position line and the source line of `K3.5` are in `REMOVED.md` under a heading that names `K3`, the version and the reason, and neither `FLOW.md` nor `SOURCES.md` holds a line for `K3.5`

##### Example: where an id is after a revision

| Id in version 3 | What version 4 did | `FLOW.md` | `SOURCES.md` | `REMOVED.md` |
| --------------- | ------------------ | --------- | ------------ | ------------ |
| `K3.4` | reworded | one line | one line | none |
| `K3.5` | dropped | none | none | position line and source line |
| `K3.6` | moved to idea `K4` | one line, under `K4` | one line | none |

## ADDED Requirements

### Requirement: A renumbering is a version in which only position ids differ

`plugins/flow/docs/FLOW.md` SHALL have a section "Renumbering the positions" that says all of this. A flow is renumbered only when the author asks for it and it stands as approved. Renumbering version N makes version N+1, whose `FLOW.md` differs from that of version N in position ids only; idea ids do not change. The directory then holds `RENUMBER_v<N+1>.tsv`, one line for each position with its earlier id, a tab and its new id, which is not changed afterwards.

A record, that is, an entry of `DECISIONS.md`, a heading of `REMOVED.md` with its lines, a report in `readers/`, a tag of a source line or an entry of `APPROVALS.md`, names positions by the ids of its version and SHALL NOT be rewritten. An id in a record of version v SHALL be read through every mapping file of a version greater than v, in their order. Every other text, `FLOW.md`, the section notes and sources of `SOURCES.md`, `WRITING.md` outside the author's words, and the markers of a manuscript, names positions by their present ids; but the author's words in the entry of the renumbering, and those in `WRITING.md` dated before it, use the earlier ones, and an id in a point or in the content of a position is listed for the author and not changed.

The renumbering SHALL have one entry in `DECISIONS.md`, written last; while the directory holds the mapping file of the current version and no entry of that version names it, the renumbering is unfinished, and no skill but `flow:flow-renumber` SHALL change the flow, approve it, write from it or compare a manuscript with it. That entry is headed version N+1, that names the mapping file, the number of ids changed and the result of the check that puts the ids back, and that repeats under `To do in version <N+2>:`, with the new ids, every item recorded as to do in version N+1. For the four conditions of a version made so: the mapping file shows the renumbering and no position has a tag for it; the items to do that earlier entries recorded for it are items of the next version; the sequential readings of version N count when the entry says that the check found `FLOW.md` as approved in version N; a change to `FLOW.md` made in it after the renumbering carries `Read again in:`, although `readers/` holds no report of version N+1; and the approval SHALL be stated again.

#### Scenario: A record of an earlier version names a position

- **WHEN** the author asks about a finding at `K3.2` in `v2-read-main-1.md` and the flow was renumbered into version 4, whose mapping file holds `K3.2`, a tab and `K4.1`
- **THEN** the finding is about the position that is now `K4.1`, and not about the position that is now `K3.2`

##### Example: which position a record names

| Record | Id in it | `RENUMBER_v4.tsv` holds | The position now |
| ------ | -------- | ----------------------- | ---------------- |
| an entry headed version 3 | `K3.9` | `K3.9` and `K3.2` | `K3.2` |
| an entry headed version 4 | `K3.2` | not read | `K3.2` |
| `REMOVED.md`, removed in version 3 | `K3.5` | no line that begins with it | none |
