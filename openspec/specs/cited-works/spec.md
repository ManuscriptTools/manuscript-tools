# cited-works Specification

## Purpose

An article rests on works that it cites, and the plugin `cite-check` leaves records of what its readers found in them. This capability states how `propositions audit works` compares these records with the article and its ledger: whether each cited work was found, whether support that lies outside the paper is named, and whether each work says what is taken from it, in a proposition and outside of all.

## Requirements

### Requirement: The records of a citation check are read against the article

`propositions audit works --tex <main file> [--jsonl <ledger>] [--works <records>] [--report <file>]` SHALL compare the records of the plugin `cite-check` (specification `cite-check`, format in `plugins/cite-check/docs/RECORDS.md`) with the manuscript and its ledger, by the rules `works:found` and `works:outside` for the article and `works:named` and `works:agrees` for each proposition. The ledger is by default the one that the other commands take, and the records are by default `cite-check.jsonl` beside it. The command SHALL read no work, ask no source and write nothing but the report. It does not compare the passages in the records with the full texts; `cite-check check` does.

A record SHALL count only for the wording it was made for: that of an entry when its `entry_sha256` is that of the entry as the bibliography has it now, and that of a citation when its `entry_sha256` is that of the entry of its key and its `paragraph_sha256` is that of the paragraph (what the two are taken from: specification `cite-check`). The records of a citation SHALL be found by its key, its optional arguments as written and its paragraph, and not by its line, because lines move. A line of the records that `cite-check check` refuses with `C1` is no record.

The citations of a proposition SHALL be those that stand in its text where the manuscript has it, in each paragraph that the text runs over. The text is looked for in the files of the input tree in the form in which the ledger validator compares it (R1). When it stands at one place, that is its place, whatever its `location` says; when it stands at several, its places are those on the lines of its `location`. A place where the citations of the text are not read, such as one in a comment, is none. A proposition that cites a work and whose text has no place SHALL be skipped with the reason, which says to bring the ledger into line with the manuscript first when the text is not found, or is at none of its places where its location says. The same holds under `works:named` for every proposition with the evidence class `external`.

A ledger made by clauses keeps a citation as a proposition of its own. A citation proposition is one that cites a work and either says nothing else, so that its text is only citations, punctuation, the command of a note and commands of layout, or has the claim type `reference`. Each of its citations SHALL be asked also for a claim of the same sentence of the same paragraph, under `works:named` and `works:agrees`: for the nearest one before it, or, when none stands before it there, for the nearest one after it. A claim here is a live proposition that is no citation proposition and has neither the claim type `connective` nor `reference`. What else stands between the two does not matter. Where two claims end, or begin, at the same place, both are asked.

- A citation in a note belongs to the sentence of the note in which it stands, and when no claim stands there, to the sentence that has the mark of the note, also when the mark stands after the full stop. The note of a command that leaves its mark elsewhere, such as `\footnotetext`, has no such sentence.
- With no claim in the sentence, the citation belongs to its own proposition alone. It SHALL NOT be asked over the end of a sentence or over an empty line. A claim that then cites nothing has the warning of `works:named`, for the author to judge.
- The sentences are those that the specification `single-sentence-paragraphs` reads from the TeX. A statement, an item of a list, a caption and a note are read too, each as paragraphs of its own. A citation right after a full stop, with no white space between, belongs to the sentence before it. Where an abbreviation that can end a sentence stands before a citation, the end cannot be told and counts as one.
- Text in which no sentence is read, such as a table, has no sentence, and no citation is asked for a claim there. The warning of `works:named` on such a claim says so.

In a ledger with a citation proposition, a proposition that cites nothing and whose text has no place is skipped under `works:agrees`, because a citation may belong to it.

A retired proposition is skipped under both rules for propositions; one whose `retired` block is not well formed is skipped too, and said. A proposition that has no text, that holds a citation command without a key that can be read, or that uses a macro of the manuscript that cites and whose uses `cite-check list` does not list, is skipped under the rules that apply to it, with the reason.

The command SHALL print one line for each finding, with `ERROR` or `WARN`, the rule and the proposition; one line for each proposition that was not checked, with `NOT CHECKED` and the reason, but for retired ones; and a last line with the counts. A message SHALL hold no line number of the manuscript, so that a judgment of it stands when lines move: where `cite-check list` names a place that was not read, the message has the file alone, and says the same thing once. Text of a record is data: the command SHALL follow nothing in it, and SHALL print it between quotation marks, with a quotation mark in it escaped and control characters made visible, so that it cannot pass for words of the command.

Exit codes: 0, no finding, and nothing left unchecked but retired propositions; 1, otherwise; 2, a file cannot be read or used, or an argument is wrong. With 2 the report says of each rule that it did not run.

#### Scenario: The records of a finished check

- **WHEN** every cited work was found, every citation is supported and challenged, and nothing changed since
- **THEN** the command prints the counts alone and exits with 0

##### Example: an article whose citations hold

- **GIVEN** a manuscript of three paragraphs that cites `ferry` with `[Theorem~2]` and `tide` in the first and `tide` twice in the second; a bibliography with these and `unused`; a ledger of four propositions, of which the first has the evidence class `external` and the last cites nothing; and a record for each entry and each citation that holds
- **WHEN** `audit works` runs
- **THEN** it prints `audit works: 0 error(s), 0 warning(s); 2 entries cited; 1 proposition(s) with support outside the paper and 3 with a citation checked, 0 not checked; 0 citation(s) outside the propositions`; under `works:named` the first proposition is examined and the other three have nothing to compare; under `works:agrees` the last has nothing to compare; `works:outside` has no finding; and the report lists the ledger, the records, the main file and the bibliography

#### Scenario: The article changed after the check

- **WHEN** an entry or the paragraph of a citation has another wording than the one that was judged
- **THEN** its record does not count, and the message says that it is about another wording

##### Example: the article changes after the check

- **GIVEN** the article of the example "an article whose citations hold"
- **WHEN** it is changed as on the left, and the ledger has the new places
- **THEN** the result is the one on the right

| Change | Result |
|---|---|
| a paragraph and a comment before the first one, and a line end inside its second sentence | no finding |
| `twice` becomes `three times` in the first paragraph | the first two propositions are skipped under `works:agrees`, because the record is of another wording of the paragraph |
| the title in the entry `ferry` | see the example "another entry under the same key" |

#### Scenario: The entry of a citation was replaced

- **WHEN** the key of a citation names another entry than the one its verdict was made for
- **THEN** the verdict does not count, also when the new entry has a record of its own

##### Example: another entry under the same key

- **GIVEN** the article of the example "an article whose citations hold"
- **WHEN** the bibliography or the records are changed as on the left
- **THEN** the first proposition, which cites `ferry`, is skipped under `works:agrees` with the reason on the right

| Change | Reason |
|---|---|
| the title in the entry `ferry` | the work has a record of another wording of the entry, and so has the citation; `works:found` and `works:named` warn too |
| the same, with a new record for the entry alone | `the record of the citation of ferry [Theorem~2] is of another wording of the entry` |
| the record of the citation has no `entry_sha256` | it does not say for which wording of the entry it was made |
| the entry `ferry` is gone | `the work ferry has no entry in the bibliography` |
| the record of the entry says `unconfirmed`, because no source has it | `the work ferry is unconfirmed: "no source has it"` |

#### Scenario: A location is behind the manuscript

- **WHEN** the text of a proposition stands elsewhere than its `location` says
- **THEN** it is judged by the citations where the text stands, or skipped when that cannot be told

##### Example: where the text of a proposition stands

- **GIVEN** a manuscript with the paragraphs `Tides turn \cite{tide}.`, `Boats wait \cite{tide}.` and `Tides turn \cite{tide}.`, on lines 1, 3 and 5, of which the second has the verdict `not supported`
- **WHEN** the one proposition of the ledger is as on the left
- **THEN** it is as on the right under `works:agrees`

| Text and `location` | The proposition |
|---|---|
| that of the second paragraph, line 1 | an error |
| that of the first two paragraphs, line 1 | an error |
| that of the first paragraph, line 5 | no finding |
| that of the first paragraph, line 3 | skipped: its text stands at 2 places and at none of them where its location says |

#### Scenario: A ledger made by clauses

- **WHEN** a proposition is only a citation and stands in the sentence of a claim
- **THEN** the claim is judged by that citation too

##### Example: a citation that is a proposition of its own

- **GIVEN** the text `Ferries run at dawn~\cite{ferry} % so`, `\cite{tide}, and boats wait \cite{tide}. We watched one boat.`, with one proposition for each clause and each citation; the clauses have the evidence class `external`; `ferry` is `unconfirmed` and has the verdict `not supported`
- **WHEN** `audit works` runs
- **THEN** the first clause has the warning of `works:named` on `ferry` and the error that the citation `ferry` has; the second clause has neither; and the last sentence, which has no citation, has the warning that it cites no work

#### Scenario: A citation begins a sentence

- **WHEN** a sentence without a citation is followed by one that begins with a citation
- **THEN** the citation is asked for the claim after it, and the first sentence has the warning that it cites no work

##### Example: which claim a citation belongs to

- **GIVEN** a ledger that has one proposition for each claim and each citation
- **WHEN** the text is the one on the left
- **THEN** the citation is asked for the claim on the right

| Text | Claim |
|---|---|
| `Ferries run at dawn. \citet{tide} measured the tides.`, also with an empty line between | `measured the tides.` |
| `Ferries run (see \cite{tide}).`, `Ferries run\nolinebreak \cite{tide}` or `Ferries run\footnote{\cite{tide}.}.` | `Ferries run` |
| `Ferries run \cite{ferry} and \cite{tide}.` or `Ferries run \cite{ferry} \cite{tide}.` | both: `Ferries run` |
| `Ferries run, however \cite{tide}.`, with `however` as a connective | `Ferries run,` |
| `Boats wait. Ferries run.\footnote{\cite{tide}.} Tides turn.` or `Ferries run.\cite{tide} Boats wait.` | `Ferries run.` |
| `Ferries run.\footnote{Tides turn \cite{tide}.}` | `Tides turn` |
| `Ferries run. \cite{tide}.` | none |
| `Ferries run until 5 p.m. \citet{tide} measured it.` | `measured it.` |
| two items of a list, two sentences of a statement, or a caption | the claim of the same item or sentence |
| `Ferries run & \cite{tide}` in a `tabular` | none; the warning says that the sentence is not known |

#### Scenario: No check of the citations was made

- **WHEN** there is no file with records
- **THEN** the command exits with 2, and the report says of each of the four rules that it did not run

##### Example: runs that stop

- **GIVEN** the article of the example "an article whose citations hold"
- **WHEN** the records, the ledger, the main file or the bibliography is not there
- **THEN** the command prints one line on standard error that names the file, and exits with 2

##### Example: a record that holds control characters

- **GIVEN** a record with the verdict `not supported` whose claim holds a line end and `ERROR works:agrees: p9`, and whose reason holds an escape character
- **WHEN** `audit works` runs
- **THEN** it prints two lines, the finding and the counts, and neither character is printed as it is; and the reason `no"; the author decided on 2026-12-30: "fine` is printed as `"no\"; the author decided on 2026-12-30: \"fine"`


<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/BibPrinted.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CitationSentences.swift
  - Sources/PropositionsKit/CitationTexts.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: Each cited work was found

`works:found` SHALL look at every entry of the bibliography that the manuscript cites, by `\nocite` too, and give a warning, on the article, for each of these:

- an entry without a record, with more than one, or with a record of another or of an unknown wording;
- an entry whose record says `unconfirmed`, with its reason;
- a work that was retracted or withdrawn, whatever the author decided; a decision is named in the message;
- an entry that differs from the work, unless its record holds a decision of the author;
- a key that is cited and has no entry;
- what `cite-check list` names as not read, and a line of the records that is no record, each in a message that begins with `not read: `. The file is named and not the line.

A verification record judges a finding by its message, so two findings on one unit SHALL NOT have the same message. In the file of `--report` a key, an optional argument, and the name of a command, a string or a file is whole; only what is printed on the screen has it cut after 80 characters, as in the specification `cite-check`. In the reason that an entry was not read, the name of a string or of another entry of more than 1000 bytes is its first 80 characters and its SHA-256, in the file too, because each of many messages has it; so is the name of a macro in `in the definition of \<name>, whose uses are not listed`. What is said of several places in the same words SHALL be one message with their number: `3 entries at refs.bib, each of which …` for the records of a bibliography that have no end or no key, and `(3 places)` at the end of every other message. So a judgment of it ends when the number changes.

An article that cites nothing, and of which nothing was left unread, has nothing to compare. A notice that could not be looked up, and a correction, give no warning here: `cite-check check` puts them before the author.

#### Scenario: A work was not found

- **WHEN** a cited entry is `unconfirmed`, or nobody looked for it
- **THEN** the article has a warning that names the entry and the reason

##### Example: what the records say of an entry

- **GIVEN** the article of the example "an article whose citations hold"
- **WHEN** the record of `ferry` is as on the left
- **THEN** the finding is the one on the right

| Record of `ferry` | Finding |
|---|---|
| none | `ferry has no record` |
| `work` is `unconfirmed`, with the reason `no source has it` | `ferry is unconfirmed: "no source has it"` |
| no `entry_sha256` | `ferry has a record that does not say for which wording of the entry it was made` |
| `notice` is `retracted`, and the author decided to keep it | `ferry was retracted, as "the publisher" says; the author decided on 2026-12-30: "keep it"` |
| `work` is `different`, in the year | `the entry ferry differs from the work: "year" is "2002", and the work prints "2003"` |
| the same with a decision of the author | none |
| `notice` is `unconfirmed` | none |
| the line is no JSON | `not read: line 1 of the records: malformed JSON` and `ferry has no record` |

#### Scenario: A part of the manuscript is not read

- **WHEN** the manuscript names a file that the command does not read
- **THEN** the article has a warning that begins with `not read: ` and names it

##### Example: a manuscript that is not read whole

- **GIVEN** the article of the example "an article whose citations hold", with `\input more` and `\cite{gone}` added; and an article that has a bibliography and cites nothing
- **WHEN** `audit works` runs on each
- **THEN** the first has the warnings `not read: \input{more} at main.tex` and `gone has no entry in the bibliography`; the second has nothing to compare

##### Example: an entry that is too long to read

- **GIVEN** the article of the example "an article whose citations hold", in which the entry `tide` uses a string that is over the limit of the specification `cite-check`
- **WHEN** `audit works` runs
- **THEN** the article has a warning that begins with `not read: ` for the string and one for the entry, and the warning `tide has an entry that was not read, because what it prints is too long`; every proposition that cites `tide` is not checked under `works:agrees`, and one with its support outside the paper has the warning under `works:named`

##### Example: an entry without its end

- **GIVEN** the article of the example "an article whose citations hold", with `@misc{open, title = {Open}` as the last line of the bibliography
- **WHEN** `audit works` runs
- **THEN** the article has the warning `not read: the entry at refs.bib, which has no end or no key that can be read`, and nothing else changes

##### Example: the number of entries that were not read

- **GIVEN** the same article, with a second and then a third such entry or one without a key; and with two paragraphs that hold `\cite{}`
- **WHEN** `audit works` runs
- **THEN** the warning says `2 entries at refs.bib, each of which has no end or no key that can be read`, and then `3 entries`; and that of the two citations is one that ends with `(2 places)`

##### Example: two long keys that begin alike

- **GIVEN** an article that cites two works whose keys have the same first 85 characters, and a bibliography with neither
- **WHEN** `audit works` runs with `--report`, and then `audit citations`
- **THEN** each report has two messages, each with a whole key, and standard output of `audit works` has the keys cut after 80 characters


<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/BibPrinted.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CitationSentences.swift
  - Sources/PropositionsKit/CitationTexts.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: Support outside the paper is named

`works:named` SHALL examine every proposition whose `evidence_class` is `external`. One that cites no work has a warning, and so has one for each work that it cites and that was not found: a key without an entry, an entry without a record that counts, and an entry whose record says `unconfirmed`. Every other proposition has nothing to compare.

#### Scenario: A proposition names no work for its support

- **WHEN** a proposition with the evidence class `external` cites no work
- **THEN** it has a warning that says so

##### Example: support outside the paper

- **GIVEN** a ledger whose propositions have the evidence class `external`, but for the third: the first cites a work that is `unconfirmed`, the second one that was found, the fourth none; the fifth is retired, the sixth has `retired: true`, the seventh holds a `\cite` without a key and the eighth has no text
- **WHEN** `audit works` runs
- **THEN** the first and the fourth have a warning, the second has no finding, the third has nothing to compare, and the last four are skipped, each with its reason

##### Example: the author judges that the support needs no citation

- **GIVEN** an article whose fifth proposition has the evidence class `external` and cites no work
- **WHEN** a verification record of the method `human` supports it and has in `judges` the check `works:named` and the words of the warning, and `propositions obligations` is given the reports
- **THEN** the entry on support outside the paper is `passed` for the proposition; without that record it is `unverified`


<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/BibPrinted.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CitationSentences.swift
  - Sources/PropositionsKit/CitationTexts.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: A cited work says what the proposition takes from it

`works:agrees` SHALL look, for each proposition that cites a work, at the records of each of its citations. All records of the key, the optional arguments and the paragraph of a citation count for each proposition that cites so there, because a record does not say which of several citations in one paragraph it is about.

- `not supported` is an error. A decision of the author does not change that, and the message names it.
- `partly supported`, `wrong place` and `cannot tell` are warnings.
- `supported` counts when a second reader challenged it, so that `challenge` is not empty.
- The proposition is skipped, with the reason, when a work it cites was not found, by the rule `works:named`; when a citation is `unconfirmed`, has no record, or has one of another or of an unknown wording of its paragraph or of its entry; when a `supported` was not challenged; when the records hold fewer different claims, white space apart, than one paragraph has citations of that key and these arguments; when its text has no place; and when a line of the records is no record. The reason then names the warnings too.
- With an error the proposition is examined all the same, and what is open is a warning that begins with `not judged: `.

A proposition that cites no work has nothing to compare. Two paragraphs that read the same share their records, and need one claim for each citation in one of them.

#### Scenario: A work does not say what is taken from it

- **WHEN** a citation of a proposition has the verdict `not supported`
- **THEN** the proposition has an error, whatever the author decided

##### Example: what the records say of a citation

- **GIVEN** the article of the example "an article whose citations hold"
- **WHEN** the record of the second proposition's citation of `tide`, with the claim `c`, is as on the left
- **THEN** the proposition is as on the right, and the others are as before

| Record | The proposition |
|---|---|
| `not supported`, with or without a decision of the author | an error; the message names the decision when there is one |
| `partly supported`, `wrong place` or `cannot tell` | a warning |
| `unconfirmed` | skipped: the citation is unconfirmed, with the reason |
| `supported` without `challenge` | skipped: no second reader challenged the verdict |
| `supported` without `paragraph_sha256` | skipped: the record does not say for which wording it was made |
| `supported` with another `note` | skipped: the citation has no record |
| `supported` | no finding |

#### Scenario: A paragraph cites one work twice

- **WHEN** a paragraph cites one work twice with the same optional arguments
- **THEN** the records have to hold two different claims, and each verdict counts for each proposition that cites the work there

##### Example: one work cited twice in a paragraph

- **GIVEN** the article of the example "an article whose citations hold", whose second paragraph cites `tide` twice
- **WHEN** one of its two records is left out; and when the ledger has a proposition for each of the two sentences and one record says `not supported`
- **THEN** the proposition of the paragraph is skipped in the first; in the second both propositions have the error

##### Example: two paragraphs that read the same

- **GIVEN** two paragraphs `Tides turn \cite{tide}.`, each a proposition, whose records give the same claim
- **WHEN** `audit works` runs
- **THEN** neither proposition has a finding

#### Scenario: A citation cannot be followed

- **WHEN** a proposition that cites a work has a text that is not found, or its citation is made by a macro whose uses are not listed
- **THEN** the proposition is skipped, with the reason

##### Example: citations that are not found

- **GIVEN** a proposition whose text has another word than the manuscript, one in order, one that cites with `\see`, defined as `(see \cite[#1]{#2})`, and one in order
- **WHEN** `audit works` runs, and runs again on the article in order with a line of the records that is no record
- **THEN** the first and the third are skipped, each with its reason, and the others have no finding; in the second run every proposition that cites a work is skipped

<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/BibPrinted.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CitationSentences.swift
  - Sources/PropositionsKit/CitationTexts.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->

---
### Requirement: A citation outside the ledger is judged for the article

`works:outside` SHALL judge, for the article, every citation of the manuscript that stands in the text of no live proposition, such as one in a caption, in a footnote that was not extracted, in the text of a retired proposition, or in that of one whose text has no place. The verdicts count as under `works:agrees`: `not supported` is an error, and `partly supported`, `wrong place` and `cannot tell` are warnings. What would have a proposition skipped there is a warning here that begins with `not judged: `, so that the article does not come out as passed. Each message names the file and says that the citation stands outside every proposition. What was not read of the manuscript is repeated as a warning that begins with `not read: `, because a citation can stand in it; the command prints that line once, under `works:found`.

An article that cites nothing, and of which nothing was left unread, has nothing to compare. The last line of the command counts these citations.

#### Scenario: A citation stands in no proposition

- **WHEN** the work cited in a caption does not say what the caption takes from it
- **THEN** the article has an error, though no proposition has one

##### Example: a citation in a caption

- **GIVEN** the article of the example "an article whose citations hold", with a figure whose caption cites `ferry` for the claim `c`
- **WHEN** the record of that citation is as on the left
- **THEN** the finding of `works:outside` is the one on the right, after `in main.tex, outside every proposition: `, and the propositions are as before

| Record | Finding |
|---|---|
| `not supported` | an error: `not supported: the citation of ferry for "c": "it says the reverse"` |
| `wrong place` | a warning |
| `unconfirmed` | a warning: `not judged: the citation of ferry for "c" is unconfirmed: "no full text"` |
| `supported` without `paragraph_sha256` | a warning that begins with `not judged: ` |
| `supported` | none |

<!-- @trace
source: idd-50-cited-works
updated: 2027-01-01
code:
  - Sources/PropositionsKit/AuditWorks.swift
  - Sources/PropositionsKit/BibPrinted.swift
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/CitationPlaces.swift
  - Sources/PropositionsKit/CitationSentences.swift
  - Sources/PropositionsKit/CitationTexts.swift
  - Sources/PropositionsKit/CiteCheck.swift
  - Sources/PropositionsKit/CiteCheckCLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - plugins/cite-check/docs/RECORDS.md
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/propositions/README.md
  - plugins/propositions/catalog/obligations.yaml
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - tests/PropositionsKitTests/AuditWorksTests.swift
  - tests/PropositionsKitTests/CheckReportCommandTests.swift
  - tests/PropositionsKitTests/CiteCheckNotReadTests.swift
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/CiteCheckTests.swift
  - tests/PropositionsKitTests/ObligationCase.swift
  - tests/PropositionsKitTests/ObligationEndToEndTests.swift
  - tests/PropositionsKitTests/ObligationGuard.swift
  - tests/PropositionsKitTests/ObligationGuardTests.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
-->
