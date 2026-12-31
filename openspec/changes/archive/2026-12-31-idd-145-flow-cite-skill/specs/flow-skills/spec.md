## ADDED Requirements

### Requirement: The citations of a flow are checked by two readers and a command

`flow:flow-cite` SHALL check the citations of a flow in this order, and SHALL change neither `FLOW.md` nor `SOURCES.md` before the sixth step:

1. it runs `flow check`, splits the flow with `flow cite-split`, and matches the full texts with `flow cite-works`; what has no match is shown to the author before a reader is started;
2. the agent `flow:citation-reader`, a fresh one for each section, is given the path of the section's file, the path of the table of the works, the directory of the full texts and that of their plain text, and nothing else, and answers for every position in the form of the capability `flow-citations`;
3. `flow cite-quotes` looks for each quotation, and a dry run of `flow cite-apply` with every content whose quotations are found shows which contents it refuses. What the two report for a section is given to one more fresh reader of that section, once; what is reported or refused after that stays so, and that position is not addable;
4. the agent `flow:citation-second-reader`, a fresh one for each section, is given the path of one file that holds the statements with their places and passages, and nothing else. The file SHALL hold no verdict, no note and no word about the first reader. It answers `supports`, `supports in part`, `does not support` or `cannot tell` for each passage;
5. the author is shown the positions that say more than their source, the positions without a source, the works that were not read in full, each passage for which the second reader gave anything but `supports`, or no answer, with both readings, the positions left without a source as common knowledge, and the positions whose citations can be added, with each passage and what the second reader said of it. The author decides for each position, since the command adds its whole content. General words cover a position only when every passage of it got `supports`. A position the author does not speak of is left, with the reason that the author has not decided;
6. it begins the entry of `DECISIONS.md` with the author's words and runs `flow cite-apply` with `--write` and the heading of that entry, then completes the entry, with its lines `Read again in:` when the version has had a sequential reading or was made by renumbering, and runs `flow check` again.

The entry SHALL name the directory of the check, also when nothing is added; a check that no entry with its line `Applied:` names is unfinished and can be gone on with while the flow is the same. Under `To do in version <integer>:` the entry SHALL hold only what the author's words ask for; what the author has not settled stands under `Left for the author:`.

An answer SHALL be saved after its agent has returned and SHALL NOT be changed by hand, and neither SHALL a quotation, a page or a place. Both agents SHALL be shipped by the `flow` plugin and can only read: the first has the tools `Read` and `Grep`, the second `Read` alone. The nine verdicts in the text of the first SHALL be those of the command, word for word. The report SHALL say that a command found the quotations and that readers judged whether a passage supports its position; it SHALL NOT say that a citation is right.

When the tool or `pdftotext` is not there, the skill SHALL start no reader and change nothing.

#### Scenario: The two readers differ

- **WHEN** the first reader gave `needs a place` for `K3.2` and the second `supports in part` for its passage
- **THEN** the author sees both answers beside the passage, the skill does not decide between them, and nothing is added to `K3.2` unless the author names it

#### Scenario: A quotation is not found twice

- **WHEN** the quotation of the second fresh reader of a section is not found either
- **THEN** it is reported as not found, and its citation is named as one that cannot be added

##### Example: what each reader of the citations is given

| Reader | Given | Not given |
| ------ | ----- | --------- |
| `flow:citation-reader` | the section's file, the table of the works, the full texts and their plain text; for its second round the lines the command printed for that section | another reader's answer, the conversation |
| `flow:citation-second-reader` | `K3.2`, the statement `The second ferry was withdrawn in March (Harbour Office, 2025, p. 12).`, the work with `p. 12`, and the passage `The second ferry was withdrawn on 4 March` | the verdict `needs a place`, the note, the full text |


## MODIFIED Requirements

### Requirement: The flow plugin ships one skill for each request

The plugin `flow` SHALL ship exactly these eight skills, each in `plugins/flow/skills/<name>/SKILL.md` declaring that name, and no other skill:

| Skill | The request it answers | What it writes |
| --- | --- | --- |
| `flow-draft` | lay out the flow of an article, a section or one idea | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; on the author's word `CONTRIBUTIONS.md`, `DISPLAYS.md` |
| `flow-revise` | make the next version of a flow from the author's comments | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; on the author's word `CONTRIBUTIONS.md`, `DISPLAYS.md` |
| `flow-approve` | record that the author approves a flow | one entry appended to `APPROVALS.md` |
| `flow-status` | say which version a flow is at and what is missing | nothing |
| `flow-sync` | bring the flow into line with its manuscript after the text of the manuscript was edited | `FLOW.md`, `SOURCES.md`, `REMOVED.md`, `DECISIONS.md`; when it changes an environment, a line of `WRITING.md` |
| `flow-write` | write the sentences of an article from its flow | the text of the manuscript, and `WRITING.md` |
| `flow-renumber` | put the position ids of an approved flow back in reading order | the ids in `FLOW.md`, `SOURCES.md`, `WRITING.md` and the marker lines of the manuscript, the version line, `RENUMBER_v<integer>.tsv`, and one entry appended to `DECISIONS.md` |
| `flow-cite` | check the citations of a flow against the full texts of the works, and add the missing ones | the files of the check under `citations/`; on the author's word the citations in `FLOW.md` and `SOURCES.md`, and one entry appended to `DECISIONS.md` |

Each description SHALL state the request, and SHALL name `propositions:prop-proofread` for the request to have a flow judged. The plugin SHALL ship no skill that judges a flow, except that `flow-cite` has two agents of the plugin judge whether the sources say what the flow says of them.

#### Scenario: The skills directory holds the eight names

- **WHEN** `plugins/flow/skills/` is listed
- **THEN** it holds the directories `flow-approve`, `flow-cite`, `flow-draft`, `flow-renumber`, `flow-revise`, `flow-status`, `flow-sync` and `flow-write` and no other, and each `SKILL.md` declares the name of its directory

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
| check the citations of the flow against the PDFs, and add the missing ones | `flow:flow-cite` |

### Requirement: What no command checks is said in the output

Each skill of the `flow` plugin that reads a flow, `flow:flow-renumber` and `flow:flow-cite` excepted, SHALL check, by reading, that both files follow the format, that ids are unique, that every position has one source line, and, in a revision, that every id of the previous version is in the flow file or the removed file. Its output SHALL say, for each of these, that no command checked it. `flow:flow-renumber` and `flow:flow-cite` have the format, the ids and the source lines checked by `propositions flow check` and SHALL say which checks a command made and which were made by reading. `propositions:prop-proofread` makes none of these checks. To route its work it SHALL read, of the files of a flow, only the version line of `SOURCES.md` and the field line after it when there is one, the section, appendix and idea lines of `FLOW.md` and the ids of its position lines, and the headings and the lines `Read again in:` and `Releases:` of `DECISIONS.md`; reading them is not a check of their format. Every reply it gives the author about a flow, also one that stops before an agent is dispatched or that saves nothing, SHALL say that no command checked the format of the flow files and that it did not check them by reading. That statement is part of its reply; a report it saves under `readers/` is what the agent returned, unchanged. A skill SHALL NOT report a flow as valid, verified or passed.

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

### Requirement: The flow plugin runs one pinned tool and no other program

The only source files under `plugins/flow/` (`.py`, `.sh`, `.swift`, or a file with a shebang) SHALL be `hooks/fetch-cli.sh` and `hooks/run-cli.sh`. They SHALL be those of `plugins/propositions/hooks/` with the name of the plugin changed and nothing else: the first fetches the binary that `hooks/cli.lock` names, in the background when a session starts, on macOS only, into the data directory of the `flow` plugin and no other; the second runs that binary only when it has the pinned SHA-256, and otherwise prints one line that begins `flow: NOT RUN` and exits with 3. `hooks/cli.lock` and `hooks/hooks.json` SHALL be byte for byte those of the `propositions` plugin.

No `SKILL.md` or document of the plugin SHALL hold a program handed to an interpreter. The only command lines in the text of the plugin SHALL be `shasum -a 256 FLOW.md SOURCES.md`, run in the directory of the flow, and in `flow-renumber` the five that call `run-cli.sh` with `flow check`, `flow renumber`, `flow renumber` with `--write`, `flow renumber-check` and `flow markers`, and in `flow-cite` those that call it with `flow check`, `flow cite-split`, `flow cite-works`, `flow cite-quotes`, `flow cite-apply` and `flow cite-report`, `mkdir -p` for the directories of the check, and the two that prepare the full texts, `shasum -a 256` of a PDF and `pdftotext -layout`.

#### Scenario: The tool is not there

- **WHEN** `flow:flow-renumber` runs `run-cli.sh` and the pinned binary is not in the data directory of the plugin
- **THEN** the line begins `flow: NOT RUN`, and the skill changes no file, says so and does not work out ids by hand

##### Example: text that is and is not allowed in the flow plugin

| Text or file in the plugin | Allowed |
| -------------------------- | ------- |
| `shasum -a 256 FLOW.md SOURCES.md` | yes |
| the line of `flow-renumber` that calls `run-cli.sh` with `flow renumber-check` | yes |
| the same line with `flow id` | no |
| `pdftotext -layout "<full text>.pdf" "<temporary directory>/<full text>.txt"` in `flow-cite` | yes |
| a fenced block beginning `python3 - <<'PY'` | no |
| `jq '.version' file.json` | no |
| a file `plugins/flow/scripts/check.sh` | no |
| `hooks/run-cli.sh` with one byte changed | no |
