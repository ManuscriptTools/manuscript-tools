## MODIFIED Requirements

### Requirement: A command computes the outcome of every entry

`propositions obligations` SHALL compute, for each entry of the obligations table and each of its units, one of the outcomes `not_applicable`, `passed`, `failed` and `unverified`, as the specification `article-obligations` defines them. It SHALL run no check and write no file. It takes:

- `--jsonl`, the ledger, and `--tex`, the main file of the manuscript;
- `--structure`, `--discourse` and `--records`, the sidecars. One that is not given is the file of the usual name beside the ledger, when it is there. `_meta.json` is the one beside the ledger. A link that leads to nothing is a file that cannot be read, not one that is missing;
- `--table`, the obligations table, which has to be given because it is a file of the plugin;
- `--report`, one or more files that checks wrote (specification `check-report`);
- `--code-root` and `--manuscript-root`, the directories that `audit code` was given;
- `--json`, to print one JSON object.

It SHALL print the reports that do not count with the reason, each entry that is `failed` or `unverified` with its units and the reasons, how many outcomes of each kind there are, and whether the article is sound. A gap is printed with the issue that owns it. While a precondition is `failed` or `unverified` the obligations are headed as not to be trusted, with their outcomes as computed. With `--json` it SHALL print every outcome of every unit, with its reasons, the findings that count for it and the records that judge them, and the digest of each file of the article that was read.

The exit code SHALL be 0 when the article is sound, 1 when it is not, and 2 when the outcomes cannot be computed: a file cannot be read, the table or a report is not in its form, or an argument is wrong. With 2 nothing is printed on standard output.

#### Scenario: An article in order is sound

- **WHEN** every entry is `passed` or `not_applicable` for every unit
- **THEN** the command says that the article is sound and exits with 0

#### Scenario: Without reports nothing passes

- **WHEN** the command is given no report and there are no verification records
- **THEN** no outcome is `passed` or `failed`, and the exit code is 1

##### Example: one entry of each outcome

- **GIVEN** an article of five propositions with an empirical ledger, reports that the commands wrote, and records of two readings by two models, where the last proposition cites an id that is not in the ledger
- **WHEN** the command runs
- **THEN** the entry on numbers is `not_applicable` for a proposition whose evidence class is `open` and `passed` for the one that is `measured`; the entry whose `check` is `ledger:R2` is `failed` for the last proposition; the entry whose `check` is `proofread:contradiction` is `passed` for the first proposition and `unverified` for the one that the last cites, whose readings are of an earlier version of the last; the entry on the works that the manuscript cites is `passed`, because the records of `cite-check` say that they were found; and the exit code is 1

### Requirement: A report counts only when it is about the article as it is

A report SHALL count when all of the following hold. Otherwise none of its rules decides anything, and the command prints the first reason.

1. Its command is one that a check of the table names, its `version` is that of the tool that reads it, because a rule of another version may have asked for less, and the run judged something.
2. Its `mode` holds nothing but these: `strict` of `validate ledger`; `lines` and `main` of `validate coverage`; `tex` of `ledger-order`; `discourse` and `structure` of `cite-order`; `latex-source-root` of `audit code`. So a run with `--partial` does not count.
3. Each file under `inputs`, found from the working directory, can be read and has the digest that the report gives.
4. These files are among them, by the place that each path leads to and not by the digest alone, because a copy with the same bytes has another bibliography and other artifacts beside it: the ledger, for every command that reads one; `_meta.json`, for `validate ledger`, when the ledger has one; the structure file and the discourse file, for `validate structure`; the structure file, for `placement`, and for `symbol-order` when the article has one, because a run without it does not know the abstract; the records, for `validate verification`; and every file of the input tree, for a command that reads the manuscript. For `audit code` the main file is enough. For `validate coverage` see the requirement on lines; a run on an included file has to name the main file with `--main`, because the locations of the ledger are taken from its directory.
5. Every other file under `inputs` is one of the article, by its place too, except for the commands that read others: `validate structure`, `validate verification`, `audit citations`, `audit works`, `audit code` and `revise check`. The other file of `validate structure` is the vocabulary, and SHALL be the one beside the table.
6. For `audit code`, `--code-root` was given, and the Python files, the Markdown documents and what the pass lists as not read are those that are there now. A new script changes no file that the report lists.

The rules of all reports that count are taken together: a unit is looked at when one of them has it under `examined`, or under `nothing_to_compare` in a rule whose `scope` has no phrase that begins with `not read`, and a finding of any of them counts. Nothing else of `scope` decides an outcome. What a rule left out of a unit that it examined is mostly a warning on that unit; a few rules name it in `scope` alone, such as a citation command that no keys follow beside one that was read, and there it changes no outcome.

#### Scenario: A file is changed after the runs

- **WHEN** the main file is changed after the checks ran
- **THEN** each report that lists it does not count, the entries that rest on them are `unverified`, and the entries that rest on reports of the ledger and its sidecars alone keep their outcome

#### Scenario: A run that was not given the metadata

- **WHEN** the ledger has `_meta.json` and `validate ledger` ran without `--meta`, so that its rules on the vocabularies did not run
- **THEN** that report does not count

##### Example: runs that asked for less or judged something else

- **GIVEN** reports of `validate structure --partial`, `ledger-order` without `--tex`, `placeholders` on an older copy of the manuscript, `audit citations` on a copy with the same bytes, `validate coverage` on an included file without `--main`, `cite-order` with the discourse file of another article, `audit code --fyi-min-length 30`, and one that another version of the tool wrote
- **WHEN** the command is given each
- **THEN** none counts, and the reason names the option, the file or the version

##### Example: nothing to compare, and something that was not read

- **GIVEN** a manuscript whose only citation command is a `\cite` that no keys follow, so that `audit citations` has the article under `nothing_to_compare` for `R2` and names the command in `scope`
- **WHEN** the command is given that report
- **THEN** the entry on leaked labels is `unverified` with that phrase as the reason; with no citation command at all it is `passed`

##### Example: an article without analysis code

- **GIVEN** an article whose directory of the code is empty and whose manuscript directory has no `docs`; and the same with `fit.R` in the directory of the code
- **WHEN** `audit code` runs on each and the command is given its report
- **THEN** the two entries on the names of the code are `passed` in the first; in the second they are `unverified`, and the reason names `fit.R` as not read
