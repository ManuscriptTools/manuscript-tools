# cite-check.jsonl

The records of one check, one JSON object on a line. There is one record of the kind `entry` for each entry of the bibliography, and at least one of the kind `citation` for each key at each citation command. `cite-check list --tex <main file> --records` prints them with everything the manuscript gives filled in and the judgments empty. It leaves out the keys that are needed only with some judgments, such as `page` and `notice_on`: add them as the tables below say.

A key that is `null` counts as one that is not there. A key that is written twice in one object makes the line no record, whatever the two values are. Page numbers count the pages of the file from 1, as a PDF reader does. They are not the numbers printed on the pages.

## `entry`: one entry of the bibliography

| Key | When | What |
|---|---|---|
| `key` | always | the citation key |
| `work` | always | `same`: every field the entry gives is what the work prints. `different`: at least one is not. `unconfirmed`: the full text was not read whole, or the work does not print a field that the entry gives |
| `differences` | with `different` | a list of `{"field", "listed", "printed"}` |
| `fulltext` | unless `unconfirmed` | the text of the work, a path inside the directory of the full texts |
| `page`, `quote` | unless `unconfirmed` | the lines of the work that print its authors and title, copied from `fulltext` |
| `notice` | always | `none`, `corrected`, `retracted`, `withdrawn`, or `unconfirmed` when no source could be asked, or its answer was not read whole |
| `notice_source`, `notice_on` | unless `unconfirmed` | where it was looked up, and the day of the page or record that was read, `YYYY-MM-DD` |
| `access` | always | `available` when a reader can get the work, bought or free; `not available` for an internal draft and the like |
| `reason` | with `unconfirmed` or `not available` | why |
| `suggestion` | when the author has to see the entry | what to do about it |
| `entry_sha256` | always, from the command | what the entry prints: see below |
| `decision` | after the author has decided | see below |

## `citation`: what the manuscript says a work says, at one place

| Key | When | What |
|---|---|---|
| `key`, `file`, `line` | always | the place, as `cite-check list` prints it |
| `note` | always | the optional arguments as written, `[see][Lemma~3]`; `""` when there are none |
| `claim` | always | what the manuscript says the work says here |
| `verdict` | always | see below |
| `page`, `quote` | with `supported`, `partly supported`, `wrong place`; otherwise when a passage shows it | the deciding passage, copied from the full text, in one piece |
| `fulltext` | when it is not the text of the entry record | the text that was read, for example another version |
| `challenge` | unless `unconfirmed` | what the second reader tried against the verdict, and found |
| `reason`, `suggestion` | unless `supported` | why the verdict is not `supported`, and what to change |
| `version` | when the work was retracted or withdrawn and `note` is not empty | the version by which the place in `note` is numbered |
| `without` | when `access` of the entry is `not available` | a wording that stands without the citation |
| `entry_sha256` | always, from the command | what the entry of the cited work prints: see below |
| `paragraph_sha256` | always, from the command | the paragraph that holds the citation: see below |
| `decision` | after the author has decided | see below |

A citation that makes two claims has two records with the same place. Two citations of one work in one paragraph, with the same `note`, need two different claims between them: records whose `claim` is the same, white space apart, count once. Which of the two citations a claim belongs to is not recorded, so `cite-check check` cannot tell when one has two claims and the other none. A command with several keys, `\cite{A,B}`, has a record for each key, and its optional arguments stand in each.

| Verdict | Meaning |
|---|---|
| `supported` | the passage says it, with the same conditions and the same strength |
| `partly supported` | the passage says part of it, or it takes an inference to get there |
| `not supported` | the work was read and says something else, or nothing about it |
| `wrong place` | the work says it, but not at the lemma, theorem, section or page the citation names |
| `cannot tell` | the work was read and the question stays open |
| `unconfirmed` | the full text was not read, or only a part of it |

## What a record was made for

`entry_sha256` and `paragraph_sha256` say which wording was judged, so that a record is not taken for one about a later wording. `cite-check list --records` fills them in. They are SHA-256 digests, in small hexadecimal digits, of a text in UTF-8 with each run of white space as one space.

- `entry_sha256` is taken from what the entry prints: the entry as `cite-check list` prints it, with each name of `@string` in it replaced by what it stands for, and after it, in the same form, the entries that its `crossref` and `xdata` name, and the members of an `@set`. A change in an entry of which only one field is taken, as `xdata=<key>-<field>` does in biblatex, is not seen. For a `\bibitem` it is the label in brackets and the text. A citation has it too, because a verdict is about the work that the entry names; it is empty when the key has no entry.
- `paragraph_sha256` is taken from the paragraph of the file that holds the citation, from one blank line to the next.

A comment that `%` begins counts as the line end that it hides, and a `comment` environment as nothing. A line that moved, a comment and a new line end therefore change nothing.

Strings can use one another, and entries can take in one another, so what an entry prints is built only up to a limit: 100,000 bytes for one string, 1,000,000 for an entry with the entries it takes in, and 100,000,000 for the whole bibliography. For the bibliography the value of each string counts, and what each entry prints with the entries it takes in, with the keys of those, all once. No bibliography of an article comes near them. Over a limit there is no digest: `cite-check list --records` leaves `entry_sha256` empty, and the entry is named as not read (`C6`).

Nobody writes these two values by hand. Where the command is not installed, leave both keys out: `cite-check check` and `propositions audit works` then take the record for one about an unknown wording. Never copy a value from a new list into a record whose judgment was made for the old wording: judge the new wording, and then take the new record.

## `decision`: the author's own word

`{"words": "<what the author wrote>", "on": "YYYY-MM-DD"}`. It is written only after the author has seen the item and decided on it, in the author's words; words that are only white space are none. The item then no longer waits for the author. Nobody else's words are a decision, and it takes no other key out of the record.

## The full texts

A text is either the JSON file that `akashic fulltext text` writes, or plain text in UTF-8 as `pdftotext` writes it, where each page ends with a form feed. The paths are relative to the directory given with `--fulltext`, or to the directory of the records, and stay inside it. A PDF, or a scan without letters, is no text. The copy with page numbers that `cite-check pages` prints and a file of these records are refused: name the text itself.

A passage is found with compatibility forms resolved and white space left out. A hyphen is left out where a letter stands right before it and a letter comes after it, also after a line end, so that a line of the work may end inside a word; `well-known` and `wellknown` are therefore the same. Every other hyphen counts: `-0.45` is not `0.45`, `10-19` is not `1019`, and `a - b` is not `a b`. The passage may run on to the next page. Capital letters count, and so does every other character. It holds at least 10 characters. It does not begin or end inside a word or a number of the text: `0.4` is not found in `0.45`, nor `0.45` in `-0.45`, nor `significant` in `insignificant`. A word divided at a line end is one word, so a passage does not begin with its second part. White space and a hyphen inside a line end a word, and the mark of a note after a word does not count.

The full texts belong to their publishers: keep them outside every git repository.

## Where the records are kept

The author may keep `cite-check.jsonl`, without the full texts. An article with a ledger of the plugin `propositions` keeps it beside the ledger, as `cite-check.jsonl`: `propositions audit works` reads it there and says for each proposition whether the works it cites were found and say what it takes from them, and the same for the citations that stand in no proposition.

## What `cite-check check` reports

| Code | What |
|---|---|
| C1 | a line that is no record, a record of another shape, or one with a key written twice |
| C2 | a record for an entry or a citation that the manuscript does not have |
| C3 | an entry or a citation without a record; for several citations of one work in one paragraph, fewer different claims than citations |
| C4 | a judgment without a full text, with one that is none, or a passage that is not in it or not on the page named |
| C5 | a judgment without what it needs beside it, as the tables above say |
| C6 | something of the manuscript that was not read |
| C7 | a record without `entry_sha256`, the record of a citation without `paragraph_sha256`, or one with that of another wording than the manuscript has now |

A record with a `C7` still counts as the record of its entry or citation, so there is no `C3` beside it.

A `C6` is about the manuscript, and no record takes it away. It names, with the place:

- a file that the manuscript names and the command does not read: `\input` without a brace or with its brace on a later line, `\InputIfFileExists`, the commands of the packages `import` and `subfiles`, a remote bibliography, `\nobibliography`, `\defaultbibliography`, and `\bibliography<name>` of the package `multibib`;
- a citation command or a `\bibitem` whose key cannot be read;
- a citation in the definition of a macro whose uses are not listed: the macro has no `cite` in its name, or its first `{…}` does not hold the keys;
- a citation, an entry or a bibliography that stands where one reading of the file sees a comment or text printed as it is written, and another does not, such as after a `\begin{comment}` without an end;
- a second `\bibitem` with the same key;
- an entry of a bibliography file without its closing brace or parenthesis, or without a key that can be read, and an `@string`, `@comment` or `@preamble` without its closing one;
- a string, or an entry with what it takes in, that is too long to be built, an entry that uses one, or the bibliography when all of them together are (see "What a record was made for");
- the manuscript itself, when it has no entry and no citation at all.

Of the strings or the entries with one reason, 100 are named and the rest are counted in one line. A key or another name of more than 80 characters is cut in a message, with `…` after it.

After these comes a table of what waits for the author, and a last line that begins `cite-check: CLEAR` or `cite-check: STOP`. With `--all` the table has every record. Exit codes: 0, clear; 1, stop; 2, an input cannot be read or an argument is wrong.
