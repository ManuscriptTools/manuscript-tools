## MODIFIED Requirements

### Requirement: A locator names a passage by a label or by its opening words

A locator SHALL be an object with these keys.

| Key | Required | Value |
| --- | --- | --- |
| `file` | yes | The path of a file inside the repository, relative to its root, not inside a `.git` directory in any letter case, and not ignored by git |
| `label` | one of `label` and `starts` | A LaTeX label whose text `\label{…}` occurs exactly once in that file. It names the section or the environment the label is attached to |
| `starts` | one of `label` and `starts` | The opening words of the passage, copied from the file, enough of them to occur exactly once in it, or as often as `occurrence` says |
| `occurrence` | when `starts` occurs more than once | A list of two whole numbers: which occurrence of `starts` is meant, counted from the top of the file, and how many there are; the first is not above the second, and the second is 2 or more |
| `lines` | no | A list of two line numbers, the first and the last line of the passage |
| `commit` | when `lines` is present | The commit at which those line numbers hold |

A locator SHALL carry `label`, `starts` or both. `lines` SHALL NOT appear without `commit`. When `label` and `starts` are both present and name different passages, `label` decides; both are counted, the label SHALL occur exactly once, and `starts` SHALL occur exactly once, or, with `occurrence`, exactly as often as its second number says. `occurrence` SHALL NOT appear without `starts`. The skill does not check the values of `lines` and `commit`.

Occurrences of `starts` are counted in the text of the file, not in its lines: words that occur twice on one line occur twice, and two occurrences that overlap count as two. In the comparison every run of spaces, tabs and line breaks, in the file and in `starts`, counts as one space, so the opening words can go on past the end of a line. White space at either end of `starts` is ignored.

The text of a label, `\label{` followed by the value of `label` and `}`, is counted in the text of the file the way `starts` is, every run of spaces, tabs and line breaks in the file and in `label` counting as one space: an occurrence in a LaTeX comment counts too, and a label written with a space between `\label` and its brace is not found.

A label inside a passage does not name the passage: a paragraph of prose that contains a labelled equation is named by `starts`. A passage that has no label of its own and whose whole text occurs a second time in the file, as another passage that reads the same, inside a longer one or in a comment, SHALL have the whole text as `starts`, together with `occurrence` (issue 84). `occurrence` is used for no other passage. When a passage with the same words is added to the file or removed, the locator no longer resolves; one added and another one removed is not noticed.

The file a locator names is allowed to be outside the manuscript, such as a note in the same repository. It SHALL be a file git lists: one git tracks, or one git does not track and does not ignore. Two repositories are asked. The first is the one that holds the file, asked in the directory of the file: a file inside a submodule, or inside a git repository of its own under the root, is judged by the rules of that repository. The second is the repository, asked at its root whether it ignores the path: when it does, the file SHALL NOT be a locator's file whatever the first said, so a repository of its own inside a directory that the repository ignores does not make its files readable. When the repository gives no answer for the path, as it gives none for a file inside a submodule, the answer of the first stands; any error of that second question counts as no answer. A repository between the two is not asked. A file git ignores, or one that the repository holding it gives no answer for, SHALL NOT be a locator's file: it is not read, and an object naming it is not a locator. It SHALL NOT be outside the repository: an object whose `file` leads outside it, by a leading `/`, by `..` or through a symbolic link, is not a locator; what counts is where the path leads, so a path whose `..` lead out and back into the repository is taken. A file inside a `.git` directory, in any letter case, or the `.git` file of a submodule, SHALL NOT be a locator's file either. The value of `file` SHALL NOT hold a character from U+007F to U+009F or one that breaks a line or turns the direction of text (U+2028 to U+202E, U+2066 to U+2069); an object whose `file` holds one is not a locator, and the skill does not print that name as it is.

`from`, `replaces` and `basis` SHALL be lists of one or more locators. A `from`, a `replaces` or a `basis` that is not such a list, an empty list included, names no passage, and what it holds SHALL NOT be read as locators. The members of a list are read one by one: a member that is not a locator is reported, and the other members are still resolved. The locators of `replaces` are resolved like those of `from` and `basis`.

#### Scenario: Seven objects read as locators

- **WHEN** these seven objects are read as locators

  | Object | Is a locator |
  | --- | --- |
  | `{"file": "manuscript/main.tex", "label": "thm:main"}` | yes |
  | `{"file": "notes/proof-sketch.md", "starts": "The bound follows from"}` | yes |
  | `{"file": "manuscript/main.tex", "lines": [120, 131], "commit": "3f2c1ab"}` | no: neither `label` nor `starts` |
  | `{"file": "manuscript/main.tex", "label": "sec:intro", "lines": [10, 42]}` | no: `lines` without `commit` |
  | `{"file": "../other-paper/main.tex", "label": "thm:main"}` | no: the file is outside the repository |
  | `{"file": "/etc/hosts", "starts": "localhost"}` | no: the file is outside the repository |
  | `{"file": ".git/HEAD", "starts": "ref"}` | no: the file is inside a `.git` directory |

- **THEN** the first two are locators and the last five are not, for the reasons in the table

#### Scenario: A locator that names a file git ignores

- **WHEN** the repository's `.gitignore` lists `*.env`, and an object in `from` has the `file` `secret.env`, which exists and is not tracked
- **THEN** the object is not a locator, and the file is not read

#### Scenario: A file git does not track yet

- **WHEN** an object in `basis` names a note that was written today, which git neither tracks nor ignores, by opening words that occur once in it
- **THEN** the object is a locator like any other

#### Scenario: A repository of its own inside an ignored directory

- **WHEN** the repository ignores the directory `private`, that directory holds a git repository of its own which tracks `notes/creds.tex`, and an object in `from` has the `file` `private/notes/creds.tex`
- **THEN** the object is not a locator, and the file is not read

#### Scenario: A file inside a submodule

- **WHEN** an object in `from` names a file that a submodule of the repository tracks
- **THEN** the object is a locator: the repository gives no answer for a path inside a submodule, and the answer of the submodule stands

#### Scenario: A locator's file written in another letter case

- **WHEN** the file system ignores letter case, the disk has `paper/Main.tex`, git tracks it, and an object in `basis` has the `file` `paper/main.tex` and opening words that occur once in that file
- **THEN** the locator resolves, and the file is read by the name the disk has

#### Scenario: Two proofs that open alike

- **WHEN** a file has two proofs, each opening with a line that holds only the command that begins a proof, and the second goes on, on its next line, with the words "Let y be"
- **THEN** a `starts` made of that command, one space and "Let y be" names the second proof, because with the line break counted as one space those words occur exactly once in the file

#### Scenario: A label that also occurs in a comment

- **WHEN** a file holds the text `\label{thm:x}` once in a theorem and once more in a LaTeX comment
- **THEN** a locator whose `label` is `thm:x` does not meet this requirement, because the text of the label occurs twice

#### Scenario: Words that occur twice on one line

- **WHEN** the words "It repeats." occur twice on one line of the file and nowhere else
- **THEN** a locator whose `starts` is "It repeats." does not meet this requirement, and with `occurrence` `[2, 2]` it does and names the second

##### Example: which of several alike passages

- **GIVEN** a file in which "It repeats." occurs twice and "Let $x$ be small." once
- **WHEN** locators with these `starts` and an `occurrence` are resolved, with `propositions outline locators` and with the skill's own commands
- **THEN** `[1, 2]` and `[2, 2]` resolve for the first; `[2, 3]` does not, because the words occur twice and not three times; `[1, 2]` does not for the second; `[3, 2]`, `[1, 1]`, `[0, 2]`, `[1.5, 2]`, `[2]`, `2` and `["1", 2]` are not of the form; and `occurrence` beside a `label` alone is reported

##### Example: locators that name one place and locators that do not

- **GIVEN** a git repository with `paper/main.tex`, which holds two proofs that open alike, the label `thm:a` once, the words "It repeats." twice on one line, the line `a a a`, and `\label{twice}` twice in a comment; and a file `secret.env` that `.gitignore` excludes
- **WHEN** `propositions outline locators` resolves seventeen locators
- **THEN** the label `thm:a`, the opening words of the second proof across its line break, and opening words written with extra white space resolve; `\begin{proof}`, "It repeats." and `a a` occur twice; words that are not there and a `starts` of one space occur 0 times; `twice` occurs twice and `thm:b` not at all; and a missing file, `../outside.tex`, `/etc/hosts`, `.git/HEAD`, `secret.env`, a directory, and a locator with neither `label` nor `starts` are each reported with the record that names them

### Requirement: A premise check runs before an outline is shown for approval

Each time before the approve action shows sections for approval, the skill SHALL have those sections checked. The check SHALL begin with the checks the skill runs after a write, on the section file and the paragraph file it examines: a file that was changed by hand can hold a line that is not a record. When one of them fails, the skill reports the file and the lines, counts nothing and starts no agent. A paragraph file with no record is not reported as passing and does not stop the check: an outline can have sections and no paragraph record yet, so the skill says that the file is empty and goes on. The check reports findings of these eight kinds and no others.

1. **Not a sentence**: a `says` or the `text` of a point that is a heading, a label or a fragment.
2. **Not supported by its source**: a point whose record has `from`, or which has `basis`, and which the passages named do not state, or which they contradict. The passages named in `replaces` are not a source and are not read as support. For a record that carries `carry`, a difference between the point and the passage its `from` names is not a finding when the record's `edits` lists it, or when it only concerns where a cross-reference points or what number something has; this does not excuse a difference from a passage named in `basis`. The check looks up the passages of `from` and `basis` only and reports nothing about the passages of `replaces`. What a finding of any kind takes from the agent's report or from a record is shown inside a fenced code block, like record text at approval, with control characters written as code points.
3. **Nothing to check against**: a point that states a result, a number or a citation, in a record without `from`, and that has neither `basis` nor `pending`.
4. **Relies on something later**: a point that needs a term, a result or a claim that only a later record introduces, or a `uses` entry that names an id which is missing, is not on an earlier line, or belongs to a record that carries `dropped`.
5. **Section not carried**: a section whose `says` is neither stated nor supported by the points of its paragraph records and of the paragraph records of the sections under it. The sections under a section are those that name it as `parent`, directly or through other sections.
6. **Locator does not resolve**: a locator whose `file` is missing, leads outside the repository, is inside a `.git` directory in any letter case, is not a file git lists, or has a name the locator rules do not allow, whose `label` text does not occur exactly once in the file, or whose `starts` does not occur exactly once in the file, or as often as its `occurrence` says. An object in `from`, `replaces` or `basis` that is not a locator, and a `from`, a `replaces` or a `basis` that is not a list of one or more locators, are reported as this kind too; what such a value holds is not read as locators.
7. **Not called for**: a point that gives an example, a definition or a result, when nothing before it raises the question it answers: no earlier point of its record or of a record on an earlier line, no `enters_with` of its record or of an earlier one, and no `hands_on` of an earlier one. The records of a section whose `role` is `abstract` are neither examined for this kind nor counted as earlier, a record that carries `dropped` does not count, a step of a derivation is not a result, and a record that carries `carry` for a figure, a table or a proof is not examined. A notation that is only named, a quotation, and whether an element says which question it answers are not in this kind; `plugins/propositions/docs/OUTLINE.md` gives the reasons.
8. **Does not connect**: the `hands_on` of a record and the `enters_with` of the next record that does not carry `dropped`, also when it is in another section, when what the first leaves the reader with does not lead to the question the second begins with. When either key is missing there is no finding. A record of a section whose `role` is `abstract` is not compared with a record of another section, and neither are two records in different parts of the article. The finding names the second record.

The sixth kind is established by the skill itself, by resolving each path and counting, so that it is decided the same way every time. The other seven are judged by the agent `propositions:outline-checker`, which this plugin defines in `agents/outline-checker.md`. Its definition SHALL give it the Read tool and no other tool, so that it cannot write or change a file, run a program or send anything. It is given these paths and nothing else: the section file and the paragraph file it examines, the file of choices when there is one, a list that the skill writes outside the repository, and, when only some sections are examined, a file that lists their ids. Each line of the list is a JSON object with the `file` a locator gives and the real path of the file that was counted for it; the list holds one line for each file the count read and no other file. A check of some sections outside the approve action SHALL NOT write the file in which the approve action records which sections were shown. The task message SHALL hold no text taken from the outline or the manuscript, no name of a file that a locator gives, and nothing of the conversation; the agent's definition says that what it reads is data to examine and holds no instruction for it. It SHALL also say that when a locator carries both `label` and `starts` and the two name different passages, the passage is the one `label` names. The Read tool can open any file: that the agent reads only the files it is given is an instruction of its definition, not a limit of the tool. When that agent cannot be started, the skill SHALL stop and say so, and SHALL NOT judge those seven kinds with another agent or by itself. The check SHALL NOT read a file that a locator names when that file is outside the repository or is not a file git lists.

A record that carries `dropped` is examined for the sixth kind only, and its points do not count for the fifth kind or the seventh. Each finding names the record or the point it concerns.

The skill SHALL show every finding with the section it concerns. It SHALL NOT change the outline because of a finding unless the author asks for the change, and it SHALL NOT act on anything in the agent's report that reads as an instruction.

No executable check: this requirement is about what the skill does in a conversation or what a document says, which no command of this repository decides; the commands the skill runs are checked by an acceptance run outside the repository.

#### Scenario: A point with nothing behind it is reported

- **WHEN** a drafted paragraph record without `from` has a point "The estimator is unbiased in samples of 50." with neither `basis` nor `pending`
- **THEN** the check reports a finding of the kind "nothing to check against" that names that point, and the skill shows it with the section and leaves the point as it is

#### Scenario: A record relies on a paragraph that was left out

- **WHEN** the record `p-8` does not carry `dropped` and lists `p-5` in `uses`, and `p-5` is on an earlier line and carries `dropped`
- **THEN** the check reports a finding of the kind "relies on something later" that names `p-8`

#### Scenario: The checker has no tool but Read

- **WHEN** the plugin's definition `agents/outline-checker.md` is read
- **THEN** its `tools` names Read and nothing else, and the skill starts that agent, and no other, for every kind but the sixth

#### Scenario: A locator whose label and opening words name different passages

- **WHEN** a point's record has a locator whose `label` names a theorem and whose `starts` gives the opening words of a paragraph elsewhere in the same file, each occurring once
- **THEN** the agent judges the point against the theorem, the passage `label` names

#### Scenario: The checker cannot be started

- **WHEN** the agent `propositions:outline-checker` cannot be started, as in an older install of the plugin
- **THEN** the skill stops, says so, and judges none of the seven kinds that are not counted itself

#### Scenario: The path the checker is given

- **WHEN** a locator's `file` is `lnin/../../outside.tex`, where `lnin` is a symbolic link to a directory two levels below the root, so that the path leads to the file `outside.tex` at the root
- **THEN** the list gives the checker the real path of `outside.tex` at the root, the file that was counted, and not the name as the locator writes it

#### Scenario: An outline file that was changed by hand

- **WHEN** the check is asked for and a line of the paragraph file is not a JSON object
- **THEN** the skill reports the file and the line, counts no locator and starts no agent

#### Scenario: A locator that leads outside the repository

- **WHEN** a paragraph record has a locator whose `file` leads to a file outside the repository
- **THEN** the check reports a finding of the kind "locator does not resolve" that names the record, and that file is not read and not quoted

#### Scenario: A definition nobody asked for

- **WHEN** the first point of a section defines a term, no earlier point uses the term, asks for it or makes a claim that needs it, and no `enters_with` or `hands_on` before it does
- **THEN** the check reports a finding of the kind "not called for" that names that point, and the skill leaves the point where it is

#### Scenario: Two paragraphs that do not connect

- **WHEN** `p-4` carries the `hands_on` "The benefit differs between the delays, so the reader asks why." and the next record `p-5` carries the `enters_with` "Which program was used to fit the models?"
- **THEN** the check reports a finding of the kind "does not connect" that names `p-5`; and it reports nothing when `p-5` carries no `enters_with`

### Requirement: Derive and draft build an outline without inventing content

The derive action SHALL read a finished manuscript and produce one section record for each of its sections and one paragraph record for each of its paragraphs and blocks. It reads the manuscript's main file by its real path, after confirming again that the file meets the conditions this capability sets for it. It SHALL follow the files that the manuscript includes, whose names end in `.tex` in any letter case, only when they are regular files inside the repository that git lists (tracked, or not tracked and not ignored) and whose path holds no line break and, below the root, no other character that a locator's `file` is not allowed to hold. Any other included file is named to the author and not read: one outside the repository, a symbolic link, a file reached through a directory that is a symbolic link, a file inside a `.git` directory in any letter case, a file git ignores, a file git gives no answer for (one in or under a directory laid out like a git repository), a file whose path holds such a character, or a missing file. An include whose name does not end in `.tex` in any letter case names the file with `.tex` added (`\input{fig.tikz}` names `fig.tikz.tex`): that file is read when it exists and is a file the skill reads, and is a missing file when it does not exist, the usual case for a figure, a table or a style file kept under its own name. A figure or a table that comes from an included file that was not read is still the one record that carries `carry` for the figure or the table, named in the file that includes it. Any other included file that was not read SHALL be recorded in `unread` on the section record of the section its include command stands in (the first section record when the command stands before the first section), one entry for each include command, and get nothing else in the outline: no paragraph record, no locator, no point and no `note`; the action names it and that section to the author. An include command `\input{x}` or `\include{x}` names the file `x` when `x` ends in `.tex` in any letter case, and `x.tex` otherwise, taken from the directory of the main file, or, when not one include of the manuscript names a file that is there, one the skill does not read included, and at least one names a file the skill reads from the root of the repository, from that root for all of them, which the action tells the author; it is read only when it is a file the skill reads, and the skill SHALL NOT look for it anywhere else. The action reads from `\begin{document}` on, and before it only the title and an abstract given as the argument of `\abstract{…}`. On a file system that ignores letter case the same file in another letter case is the same file. A command inside a LaTeX comment includes nothing. When the files the action read hold no paragraph and no block at all and no included file was left unread, the action SHALL stop, show no outline and write nothing to the repository; it SHALL stop before it asks the author for any section's `says`. When they hold none because the text is in included files that were not read, the action goes on: the section records carry those files in `unread`, and the paragraph file is empty. A paragraph counts when the action read any of its text; a block (a theorem-like statement, a proof, a figure, a table or a displayed formula) counts when the action read the environment or the delimiters that hold it, even when its content is in a file that was not read. When the action stops for this reason and the manuscript has headings and nothing under them, it also says that draft builds an outline from headings. When the action does not stop for this reason and all the text of a section, one or several, is in included files that were not read, the action SHALL ask the author for the section's `says` and SHALL stop when the author gives none. It SHALL do the same for a section that is a heading with nothing under it; a heading that is followed at once by its subsections is not one, and its `says` is stated from what they say. It SHALL do the same for the point of a block whose content was not read, because it is in an included file that was not read or is an image, when the block has no caption that was read; when it has one, the point states what the caption says and no more. The action asks for all of these together, before it writes any file, offers no sentence of its own to pick from, writes each sentence as the author gives it, asks once more when the answer is not a complete sentence, and SHALL NOT write in its place a sentence made up from a heading or one that says only that the content was not read. When a section whose sentence the author gave ends with no paragraph record, of its own or of a section under it, the action tells the author that the premise check reports it for that reason. An abstract that has no heading of its own gets the `heading` "Abstract", in every language and whatever the page prints above it: it names the record and is not printed. Prose that comes before the first heading and is not the abstract gets one section record, whose `heading` is the title of the article; the skill tells the author that this section has no heading of its own in the manuscript, and asks what to put in `heading` when the manuscript gives no title. A theorem-like statement, a proof, a figure, a table, and a displayed formula or derivation that has a blank line before it and a blank line after it each become one record that carries `carry`, whose point is a complete sentence stating what the block states or shows. Any other displayed formula or derivation belongs to a paragraph's record: with no blank line on either side, the record of the paragraph it stands in; with a blank line on one side only, the record of the paragraph on the other side. Every paragraph record the action produces SHALL have `from` naming the passage it comes from, and every point SHALL state only what that passage states, or, for a block with nothing to state it from, what the author said. A theorem-like statement, a figure or a table is named by its own label; the label of a section names the whole section and SHALL NOT be used for a record. The action writes no `lines` and no `commit`, and the `file` of every locator it writes is the name of the file from the root, as the first requirement defines it. Before it shows the outline, the action SHALL confirm for every locator it wrote that the locator resolves: the text of its `label` and its `starts`, whichever it has, each occur in the file it names exactly once, or a `starts` as often as its `occurrence` says. A passage that has no label of its own and whose text, to its end, occurs a second time in the same file, as another passage that reads the same, inside a longer one or in a comment, SHALL get `occurrence`; the action SHALL look up each place before it writes which one is meant, SHALL name these passages to the author when it shows the outline, and SHALL NOT take opening words from the passage that follows. When a file it read is not accepted as a locator's file, the action SHALL stop, tell the author which file it is, show no outline and write nothing to the repository. A manuscript that has paragraphs SHALL NOT give an empty paragraph file.

The draft action SHALL produce section and paragraph records from a title and ideas, or from an outline the author supplies. It needs no manuscript. A file the author points to, or an outline the author supplies as a file, SHALL be read only after the check the skill runs on the manuscript's main file accepts it, and by the path that check gives; that run concerns that file only and does not change which file is the manuscript's main file; when the check refuses it, the skill asks the author to paste the text. When a locator the author asked for does not resolve, the action SHALL NOT rewrite it: it says which and why, and asks the author whether to correct it or to leave it out of the record. A point that would report a result, a number or a citation the author has not supplied SHALL say what will be reported without stating it, and SHALL carry `pending`. When the outline the author supplies has sections and no paragraph yet, the action writes no paragraph record, and the paragraph file is empty.

Both actions SHALL show the outline to the author before any file is written in the repository, and SHALL write the files there only after the author agrees. Agreeing to have the files written is not an approval of the outline, and neither action appends an approval record. Neither action SHALL overwrite or add to existing outline files: when `outline-sections.jsonl` or `outline-paragraphs.jsonl` exists, the action stops and says that revise is the action to use. When only `outline-approvals.jsonl` exists, the action SHALL stop too: a new outline is not started beside the approvals of an earlier one, and what to do with that file is the author's decision.

No executable check: this requirement is about what the skill does in a conversation or what a document says, which no command of this repository decides; the commands the skill runs are checked by an acceptance run outside the repository.

#### Scenario: A proof becomes one carried record

- **WHEN** the derive action reads a manuscript in which a proof of twelve lines follows a theorem labelled `thm:main`
- **THEN** the outline has one paragraph record for the proof that carries `carry`, has a point that is a complete sentence stating that it proves that theorem, and has `from` naming the proof

#### Scenario: A result the author has not supplied is pending

- **WHEN** the draft action works from ideas that mention a simulation whose numbers do not exist yet
- **THEN** the point about the simulation says that its results will be reported, states no number, and carries `pending`

#### Scenario: Existing outline files are not overwritten

- **WHEN** the derive action is asked to run and `outline-paragraphs.jsonl` exists
- **THEN** the action writes nothing and says that revise is the action to use

#### Scenario: Approvals of an earlier outline are in the directory

- **WHEN** the derive action is asked to run and the outline directory holds `outline-approvals.jsonl` and neither of the other two files
- **THEN** the action writes nothing, says that approvals of an earlier outline are in the directory, and leaves what to do with that file to the author

#### Scenario: A section that has a label

- **WHEN** the derive action reads a section that has the label `sec:data` and opens with a paragraph of prose
- **THEN** the paragraph record for that paragraph names it by its opening words, not by `sec:data`

#### Scenario: A file included from outside the repository

- **WHEN** the manuscript includes a file by a path that leads outside the repository
- **THEN** the derive action does not read that file, tells the author which file it is, records it in `unread` of the section record its include command stands in and writes nothing else for it, and goes on with the rest of the manuscript

#### Scenario: A manuscript compiled from the root

- **WHEN** the main file is `manuscript/main.tex`, its includes are `\input{manuscript/intro}` and `\input{manuscript/method}`, both files are at those paths from the root, and nothing is at `manuscript/manuscript/`
- **THEN** the derive action reads both, tells the author that the names are taken from the root, and names them `manuscript/intro.tex` and `manuscript/method.tex` in the locators

#### Scenario: Two proofs that read the same

- **WHEN** the derive action reads a file in which two proofs, neither with a label, both consist of the sentence "The proof is immediate."
- **THEN** each gets a record whose `starts` is the whole text of the proof and whose `occurrence` is `[1, 2]` or `[2, 2]`, and the author is told which two passages read the same

#### Scenario: An introduction without a heading

- **WHEN** the derive action reads a manuscript in which three paragraphs of prose stand between the abstract and the first section heading
- **THEN** the outline has one section record for that prose, placed where the prose stands, whose `heading` is the title of the article, and the skill tells the author that the section has no heading of its own

#### Scenario: A generated table that git ignores

- **WHEN** the manuscript includes `tables/results.tex`, a file inside the repository that git ignores
- **THEN** the derive action does not read that file, tells the author which file it is, and writes one record that carries `carry` for the table, named in the file that includes it

#### Scenario: An included section that git ignores

- **WHEN** the manuscript includes `sections/generated.tex`, a file inside the repository that git ignores, by a command that stands between two paragraphs of prose and occurs once
- **THEN** the section record of that section carries `sections/generated` in `unread`, the outline holds no paragraph record for the command or the file, and the derive action names `sections/generated.tex` to the author as a file that was not read

#### Scenario: The same unread file included twice

- **WHEN** the manuscript writes `We surveyed \input{stats/N} adults.` in one paragraph and `Participants were \input{stats/N} adults.` in another, and `stats/` is ignored by git
- **THEN** the derive action does not stop: it writes the two paragraph records, two `unread` entries for `stats/N` on the section record (one for each include command), and names `stats/N.tex` to the author as a file that was not read

#### Scenario: Every section's text is in files that were not read

- **WHEN** the body of the main file holds only `\section{Introduction}` followed by `\input{sections/intro}` and `\section{Method}` followed by `\input{sections/method}`, and `sections/` is ignored by git
- **THEN** the derive action does not stop: it asks the author for the `says` of each section, writes two section records that each carry their file in `unread`, leaves the paragraph file empty, and names the two files as not read

#### Scenario: A file name with a dot

- **WHEN** the manuscript writes `\input{ch1.final}` and `ch1.final.tex` is a file git tracks in the directory of the main file
- **THEN** the derive action reads `ch1.final.tex`

#### Scenario: An include command that names its extension in capitals

- **WHEN** the manuscript writes `\input{Intro.TEX}` and `Intro.TEX` is a file git tracks in the directory of the main file
- **THEN** the derive action reads `Intro.TEX`

#### Scenario: Every section is in files that were not read and the author gives no sentence

- **WHEN** the text of every section of the manuscript is in included files that git ignores, the files the action read hold no paragraph and no block, and the author gives no `says` for a section
- **THEN** the derive action stops, names the files, shows no outline and writes nothing to the repository

#### Scenario: An abstract in the main file keeps derive going

- **WHEN** the main file holds an abstract whose one paragraph is written out in the main file, and the text of every section is in included files that git ignores
- **THEN** the derive action does not stop for an empty paragraph file, and asks the author for the `says` of each section

#### Scenario: An abstract in an included file that was read keeps derive going

- **WHEN** the main file holds `\input{abstract}` before the first heading, `abstract.tex` is a file git tracks that holds one paragraph, and the text of every section is in included files that git ignores
- **THEN** the derive action does not stop for an empty paragraph file, and asks the author for the `says` of each section

#### Scenario: An abstract whose text was not read is recorded like a section

- **WHEN** the main file holds `\begin{abstract}\input{gen/abstract}\end{abstract}`, the text of every section is in included files under `gen/`, `gen/` is ignored by git, and the files the action read hold no paragraph and no block
- **THEN** the derive action does not stop: it asks the author for the `says` of the abstract and of each section, and each section record carries its file in `unread`

#### Scenario: An include without the extension names the file with it

- **WHEN** the main file holds `\input{fig.tikz}` and the repository tracks `fig.tikz.tex` beside it
- **THEN** the derive action reads `fig.tikz.tex` and does not name it to the author as a missing file

#### Scenario: One section is a bare heading and the other is in a file that was not read

- **WHEN** one section of the manuscript is a heading with nothing under it, the text of the other is all in an included file that git ignores, and the files the action read hold no paragraph and no block
- **THEN** the derive action does not stop: it asks the author for the `says` of the section whose text was not read and records the file in `unread` of its section record; it asks for the `says` of the bare heading too, saying that nothing stands under it

#### Scenario: A bare heading in a manuscript that has text

- **WHEN** the manuscript has text in every section but "Limitations", which is a heading with nothing under it, and the author gives no sentence for it
- **THEN** the derive action stops, names that section, shows no outline and writes nothing to the repository

#### Scenario: A heading followed by its subsections

- **WHEN** `\section{Method}` is followed at once by `\subsection{Participants}` and `\subsection{Procedure}`, which both have text that was read
- **THEN** the derive action asks for no sentence, and the `says` of the section states what its two subsections say

#### Scenario: A figure whose content was not read and that has a caption

- **WHEN** a figure holds `\includegraphics{fig/power.pdf}` and the caption "Power falls below .80 in samples of fewer than 40."
- **THEN** the derive action asks nothing about it, and its point states what the caption says and no more

#### Scenario: A table whose content was not read keeps derive going

- **WHEN** the only section of the manuscript holds `\begin{table}\input{tables/results}\label{tab:results}\end{table}` and `tables/` is ignored by git
- **THEN** the derive action does not stop for an empty paragraph file: the table is one record that carries `carry`, and the action asks the author, together, for the section's `says` and, because the table has no caption, for the sentence its point states

#### Scenario: An include command that names its extension

- **WHEN** the manuscript writes `\include{chapters/ch1.tex}` and `chapters/ch1.tex` is a file git tracks under the directory of the main file
- **THEN** the derive action reads `chapters/ch1.tex`

#### Scenario: A displayed formula inside a paragraph

- **WHEN** the derive action reads a paragraph whose third sentence is interrupted by a displayed, labelled equation, with no blank line before or after the equation, and goes on after it
- **THEN** the outline has one paragraph record for the paragraph, without `carry`, whose `from` names the paragraph by its opening words and not by the label of the equation

### Requirement: Commands check an outline mechanically

The command-line tool SHALL have subcommands that read the outline files of a directory. The three below write nothing in it; the requirement "Commands do the rest of the work of the outline actions" names the others.

`propositions outline check <directory>` SHALL report what can be decided from the files alone, each finding with its file and line: a line that is not a JSON object; a key written twice in one object; a string with a control character (not in the approvals file, where a statement holds the author's line breaks); a number too large for a double; a missing or mistyped required key; an `id` used twice; a `role` or a `part` the format does not have; a `parent` that names no section record on an earlier line; a record that is not dropped under a dropped parent or section; a `section` that names no section record; paragraph records of one section that are not on consecutive lines, or groups that do not follow the section file; a `uses` entry that names no record or point on an earlier line, or one of a dropped record; a locator or a reference to another outline that is not written as one; and the rules of `carry`, `edits`, `replaces`, `dropped` and `moved_to`. In an approval record it also reports an `approved_at` that is not a real date and time with an offset, a section copy without `heading` and `says`, a paragraph copy without `id`, its section or its points, and two entries for one section; a `role` or a `part` of a section copy that the format does not have, and an `id` used twice within one approval; it does not hold a copy to the present outline. Two locators are the same when they name the same `file` and the same `label`, or with no `label` the same `starts` and the same `occurrence`, each with runs of white space as one space. An approvals file counts as absent only when the system says there is no such file. It exits with 0 and `ok outline check` when it has nothing to report, with 1 when it reports something, and with 2 when the section file or the paragraph file cannot be read.

`propositions outline locators <directory> --root <root>` SHALL resolve every locator of the paragraph file as the requirement on locators says, and report each that does not name exactly one place with the record that names it. It also reports a line of the paragraph file that is not a JSON object, and a `from`, a `replaces` or a `basis` that is not a list of one or more entries. The root SHALL be the top directory of a git work tree; a file SHALL be a regular file. Git is run without the environment variables that make it answer for another repository. It exits with 0 and `ok locators`, with 1 when it reports something, and with 2 when a file cannot be read or the root is not such a directory. The repository is taken to stay as it is while the command runs. It does not confirm a reference to another outline. Version 0.9.0 does not know `occurrence` and reports the `starts` beside it as occurring more than once; with that version the skills SHALL compare the count it prints with the total that `occurrence` gives, SHALL look at the form of each `occurrence` themselves, and SHALL write by hand, and check with their own commands, an outline that has one passage in `from` and another one with the same words in `replaces`, which that version takes for one locator.

The tool reads JSON strictly and keeps what it reads: a key written twice is reported, and two numbers are equal only when they have the same value, however long they are. A line ends at a line feed, so a file with CRLF line ends reads the same; an empty line, with either line end, is passed over; a line that is not valid UTF-8 is not JSON, and neither is one with an escape that names half of a surrogate pair. An exponent is kept exactly up to fifteen digits, and a number with a longer one is refused. Each of the three files SHALL be a regular file: one that is a symbolic link is not read. Names and ids are compared code point by code point: two spellings of one accented letter are two names. Four commands of the tool write outline files: `outline reorder`, which only moves whole lines; `outline edit`, which writes the records that a file of changes names; `outline place`, which copies the staged files of derive and draft where there is no outline; and `outline approve`, which adds one line to the approvals file.

The skills of the outline actions SHALL use these three commands, through the plugin's launcher, where the installed tool is version 0.9.0 or later: `outline check` in place of the check after a write, `outline locators` in place of the commands that count the locators, and `outline status` in place of the first command of status. Where the tool is not installed (it is a macOS program) or is older, they SHALL use their own commands and SHALL NOT stop for want of the tool (decided 2026-12-25). `outline check` and `outline locators` take `--copies <directory>` to read the copies the approve action keeps (`shown-sections.jsonl`, `shown-paragraphs.jsonl` and `shown-choices.jsonl`) in place of the files of the outline. `outline locators` takes `--list <file>` to write the files it read there, one JSON object a line with `file` and `path`, for the premise check; it writes over a list it made, an empty file included, and over no other file. The two write no file otherwise. For an outline that passes `propositions outline check`, `propositions outline status` SHALL print the lines the skill's status command prints, with one difference: in an id it writes the characters U+007F to U+009F, U+2028 to U+202E and U+2066 to U+2069 as escapes, so that a name cannot break or reorder a line of output; other characters that affect the direction of text are not escaped. A second difference concerns numbers alone: the tool compares them by their exact value, and `jq` cannot tell apart two numbers that differ only beyond what it keeps (an exponent of hundreds of digits' worth, such as `1e-999999999999999` and `2e-999999999999999`); for such numbers the tool's answer is the one this capability means. For files that do not pass the check the two can differ: the skill's command reads a record written across lines, and the tool does not. What the skill's check after a write reports, `outline check` SHALL report on the same line; it reports more. After a write of the skill to the section file, the paragraph file or the file of choices, a line of `outline check` about it is corrected, or told to the author when only the author can settle it. In status, check and approve only what the skill's own commands report stops the action, so that the same outline can be approved with the tool and without it: the skill runs its own commands too when `outline check` reports something, shows the other lines to the author, and goes on. A line about the approvals file stops none of them. `write prepare` refuses an outline that `outline check` reports, whichever way it was checked. The two find the same locators that do not resolve, with one difference: the tool takes the name of a file as it is on the disk, letter case included.

##### Example: the skill's commands and the tool on the same outlines

- **GIVEN** an outline that keeps the format, others that break one rule each that the skill's check after a write knows, and one whose locators resolve, are missing, occur twice, name a file git ignores, or are in `replaces` or a `basis`
- **WHEN** the skill's own commands and the tool read each
- **THEN** both accept the first; both report each of the others, on the same line; and both name the same records for the locators and give the premise check the same list of files

##### Example: the copies kept for an approval

- **GIVEN** an outline whose paragraph file changed after its copies were kept
- **WHEN** `outline check` and `outline locators` run with `--copies` naming them
- **THEN** they judge the copies; without it, the files; and `--list` that names a file with anything else in it is refused and the file stays as it was

##### Example: the tool that is too old or not there

- **GIVEN** a launcher that prints a version: 0.8.1, 0.9.0, 0.10.2 or 1.0.0; one that prints `propositions: NOT RUN` and exits 3; and none
- **WHEN** the shared file's question is asked
- **THEN** the tool is used from 0.9.0 on, and not in the other cases

##### Example: what the tool reports and the skill's commands do not

- **GIVEN** an outline whose approval holds a section with a `role` the format no longer has, and a paragraph record whose `uses` names no record
- **WHEN** the tool and the skill's own commands read it
- **THEN** the tool reports both, the skill's check prints its `ok` lines, and both print the same status, so the approval can be shown and recorded

##### Example: a missing file and a wrong argument

- **GIVEN** a directory with a section file and no paragraph file, and a directory whose two files hold a section record without `heading` and `says` and the line `[1]`
- **WHEN** the commands are run
- **THEN** `outline check` on the first exits with 2 and says which file it cannot read; on the second it reports three findings and exits with 1, and `outline status` exits with 2; `outline locators` without `--root`, or with a root that is not a directory, exits with 2

##### Example: an approvals file that cannot be read

- **GIVEN** an outline whose approvals file exists and cannot be read
- **WHEN** `propositions outline status` is run
- **THEN** it exits with 2 and says that it cannot read the file; it does not say that the sections were never approved
