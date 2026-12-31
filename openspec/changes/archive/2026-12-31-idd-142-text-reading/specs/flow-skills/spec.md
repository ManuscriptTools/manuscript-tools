## ADDED Requirements

### Requirement: The written text is read from the top by a reader who has seen neither the flow nor the text

When the author asks for it, and only then, `propositions:prop-proofread` SHALL offer the text reading of a manuscript written from a flow, done by the agent `propositions:flow-text-reader`, which has Read as its only tool, a fresh agent for every reading. The task message SHALL hold the paths of the files of the manuscript in the order they are read and the two ends of the part to report on, `from the beginning` or `from <position id>` and `to before <position id>` or `to the end`, and nothing else; the agent SHALL NOT be given `FLOW.md`, any other file of the flow, the conversation or an earlier report. The part of a range of ideas or of an appendix SHALL begin at the first marker, in the order of the text, that names one of its positions and end before the first marker with a position id after the last such marker; the main sections SHALL begin at the beginning of the text and end before the first marker that names a position of an appendix. An end SHALL be written with the first id of its marker. A part no marker names a position of SHALL NOT be read, and the author SHALL be told that no marker names it. A part that is not in one piece, one with a marker after its first and before its end that names a position outside it or a marker outside them that names a position of it, SHALL NOT be read either: the reply SHALL list those markers and name the agreement check.

The agent SHALL read the text in order without looking ahead, the text before the part as context, and SHALL report findings of the eight kinds and the three severities of the sequential reading, each with its file and line, the ids of the last marker before it, or `no marker` before the first one and after `% flow: end`, and the question a reader would ask there; at the end it SHALL list the questions still open. A comment line, a placeholder and what TeX passes over SHALL be no finding, and neither SHALL a result that the abstract states before its support or the name of a command whose definition the agent does not find. The agent SHALL NOT say whether the text follows its flow, nor suggest a rewrite. A finished report, one that ends with its line `Read:`, SHALL be saved, unchanged, under `readers/` as `v<version>-text-<scope>-<integer>.md`, with the scopes of the sequential reading; it counts for none of the four conditions of a version, and `flow:flow-approve` SHALL NOT list its findings among the unanswered findings of severity `HIGH`. A manuscript that is not LaTeX, one without markers, and a flow whose renumbering is unfinished SHALL stop the procedure as they stop the agreement check. The procedure SHALL change neither the files of the flow nor the manuscript, and the reply SHALL name where each kind of correction is made: the agreement check and then `flow:flow-write` for a sentence that does not carry its position, `flow:flow-revise` and then `flow:flow-write` for a step of the flow, `propositions:prop-clarify` for wording alone.

#### Scenario: The reader is given the text and not the flow

- **WHEN** the author asks to have the finished text of ideas `K3` to `K5` read by someone who has not seen it, `K3.1` is the first position of them that a marker names, and the marker after their last one names `K6.1`
- **THEN** one `propositions:flow-text-reader` is dispatched with the paths of the manuscript files, `from K3.1` and `to before K6.1`, and is given no path of a file of the flow

##### Example: the two ends of a part

| The part | Its ends |
| -------- | -------- |
| the main sections of a flow without an appendix | `from the beginning`, `to the end` |
| the main sections, when the first marker of an appendix names `K9.1` | `from the beginning`, `to before K9.1` |
| Appendix A, the last part of the text, whose first marker names `K9.1` | `from K9.1`, `to the end` |
| `K3` to `K5`, when the marker after their last one names `K6.1` | `from K3.1`, `to before K6.1` |
| Section 4, of which no marker names a position | not read: no marker names it |
| the main sections, when a marker of `K7.2` stands after the first marker of Appendix A | not read: not in one piece |

##### Example: lines of a text report

| Line | What it says |
| ---- | ------------ |
| `FORWARD \| HIGH \| main.tex:41 \| K4.2 \| What is the second ferry, which only Section 5 introduces?` | the sentence uses what comes later |
| `WORDING \| MEDIUM \| main.tex:58 \| K4.6, K4.7 \| Does "this" mean the withdrawal or the new timetable?` | the reference cannot be told |

#### Scenario: Nobody asked for the reading

- **WHEN** `flow:flow-write` has written the last section
- **THEN** its report names the text reading as a next step the author can ask for, and no reader has been started
