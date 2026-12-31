## MODIFIED Requirements

### Requirement: A command writes the page an author reads before approving

`propositions outline show <directory> [--copies <directory>] [--sections <file>] [--out <file.md>]` SHALL make a Markdown page of the sections named by the JSON list of ids in `--sections`, or of every section. With `--copies` it reads `shown-sections.jsonl` and `shown-paragraphs.jsonl` there, and `shown-choices.jsonl` when it is there, and the approvals of `<directory>`; without it, the three files of `<directory>`. Whether a section stands as approved SHALL be decided as `outline status` decides it.

- A section that was never approved SHALL be shown in full: every key of its record and of each paragraph record that names it.
- A section that differs from its latest approved copy SHALL be shown by each record that was changed (as approved, and now), added, removed or put in another order, with the sentence that the rest is as approved; when the groups that name its paragraphs were changed, also by each record that is in a group now; when a record was added, also by the ids of all its records in their order now, which show where it stands.
- A section that stands as approved SHALL be one sentence.
- When every section is shown, the page SHALL begin with the order of the sections, when it does not stand as approved, beside the approved order when there is one; and with each section removed since its approval, as it was last approved. A section that is not in the last approval of the whole outline is said to be added and shown in full. When fewer are shown and the order does not stand as approved or a section was removed, the page SHALL say that this is not part of the approval.
- Paragraph records that name no section SHALL be shown first, with the sentence that no approval can be recorded while they are there.
- `edits`, `replaces` and references to another outline SHALL be labelled wherever a record is shown.
- Each group of choices that names a paragraph of a section shown SHALL be shown before the sections, and each record of a group SHALL say which option it is in and whether that option was chosen.
- A note equal to one already printed SHALL be named by the record that holds it, except in the two copies of a changed record.

Every word taken from a record SHALL stand in a fenced block whose fence is longer than any run of backticks in it, or on one line in a code span with the same property; a control character other than a line break, and U+007F to U+009F, U+2028 to U+202E and U+2066 to U+2069, SHALL be written as `U+` and its code point.

Without `--out` the page is printed. With it, the page is written and the counts are printed, with `ok outline written to <file>` last. `--out` SHALL name a `.md` file outside `<directory>`; a file that is there and was not made by this command is not replaced. The command exits with 0, or with 2 when a file cannot be read or written, a line is not a JSON object, or an argument is wrong.

Where the plugin's tool is used, the derive, draft and approve actions SHALL give the author this page, written under the stage directory, in place of the records in the reply: the reply holds the counts, the path of the page and the findings of the premise check, each with its section. Without the tool, when the command does not print its last line, or when the author asks for it, the records are shown in the reply.

#### Scenario: The author reads the page and not the reply

- **WHEN** an outline is to be approved
- **THEN** the page made from the copies holds what the approval covers, and the reply only the counts and the name of the file

##### Example: a page of an outline never approved

- **GIVEN** the copies of an outline with the sections `s-a` and `s-b`, one record each, both with the note `Ask the coauthor.`, and no approvals file
- **WHEN** `outline show o --copies stage --out stage/outline.md` runs
- **THEN** it prints `2 of 2 section(s): 2 never approved, 0 changed since the approval, 0 as approved`, and the page holds both sections in full and the note once

##### Example: a page after a change

- **GIVEN** an approved section with the records `p-1`, `p-2`, `p-3`, now holding `p-2`, `p-1` with another point, and a new `p-4`
- **WHEN** `outline show` runs
- **THEN** the page shows `p-1` as approved and now, `p-4` added, `p-3` removed and the change of order, and does not show the words of `p-2`

##### Example: the words of a record stay words

- **GIVEN** a section whose `says` holds four backticks, a line that begins with `#` and the character U+202E
- **WHEN** `outline show` runs
- **THEN** its block has a fence of five backticks, and the character is written `U+202E`
