## MODIFIED Requirements

### Requirement: The code pass reports what it compared

With `--report <file>`, `propositions audit code` SHALL write the report of the specification `check-report`, with four rules. `mode` SHALL have `fyi-min-length` and `latex-source-root` when they are not the default.

| Rule | Unit | Examined | Nothing to compare | Skipped |
| ---- | ---- | -------- | ------------------ | ------- |
| `R3` | the article | a name of either side was compared, or a script or a document is not a file or has a syntax error, or a directory cannot be listed | neither side has a name to compare | (none) |
| `R3/references` | each name in backticks in a document that was read | the code defines it, or it looks like a name of code | (none) | it is not defined and is shorter than 3 characters, a common word, or has neither `_` nor a capital letter after its first |
| `R3/definitions` | each name the code defines | a document mentions it, or it is listed | (none) | no document mentions it, and it begins with `_`, is `main`, `args` or `parser`, or is shorter than `--fyi-min-length` |
| `R3/files` | each `.py`, `.md`, `.tex` and `.bib` file under the directories, each of the kinds 1 to 4 below, and each directory that cannot be listed | it was read and gave a name | it was read and gave none | its name begins with `test_`, it is of the kinds 1 to 4 below, it is a frozen record, it is not a file, it has a syntax error, or it cannot be read |

A `definite` finding has the severity `error` and an `FYI` one `info`, under the rule of its side and under `R3`. A script or a document that gave no name because it is not a file or has a syntax error, and a directory that cannot be listed, SHALL also be a `warning` of `R3`. What is there and is not read is one of these, and the list is closed:

1. a file under the directory of the code whose name does not end in `.py`, unless it stands under `.git`, is named `CHANGELOG`, `COPYING`, `LICENCE`, `LICENSE`, `NOTICE` or `README`, or ends in one of these, in capital or small letters: `.aux`, `.bbl`, `.bcf`, `.bib`, `.blg`, `.bmp`, `.bst`, `.cff`, `.cfg`, `.cls`, `.css`, `.csv`, `.csv.gz`, `.dat`, `.db`, `.doc`, `.docx`, `.ds_store`, `.dta`, `.dvi`, `.editorconfig`, `.eps`, `.fdb_latexmk`, `.feather`, `.fls`, `.gif`, `.gitattributes`, `.gitignore`, `.gitkeep`, `.h5`, `.htm`, `.html`, `.ini`, `.jpeg`, `.jpg`, `.json`, `.json.gz`, `.jsonl`, `.keep`, `.localized`, `.lock`, `.lof`, `.log`, `.lot`, `.mat`, `.md`, `.nav`, `.npy`, `.npz`, `.ods`, `.odt`, `.out`, `.parquet`, `.pdf`, `.pkl`, `.png`, `.por`, `.ppt`, `.pptx`, `.pyc`, `.python-version`, `.rdata`, `.rds`, `.rhistory`, `.ris`, `.rproj`, `.rst`, `.rtf`, `.sas7bdat`, `.sav`, `.snm`, `.sqlite`, `.sty`, `.svg`, `.synctex.gz`, `.tex`, `.tif`, `.tiff`, `.toc`, `.toml`, `.tsv`, `.tsv.gz`, `.txt`, `.vrb`, `.webp`, `.xdv`, `.xls`, `.xlsx`, `.xml`, `.yaml`, `.yml`;
2. a file under `docs` whose name ends in `.md` in other letters than small ones, or in `.markdown`, `.rmd` or `.qmd`;
3. a link to a directory in either of the two, which is not entered;
4. the path of the code, or `docs`, when it is no directory, a link to nothing included for `docs`;
5. a script whose name begins with `test_`;
6. a frozen record;
7. the fenced code blocks of a document.

The `scope` of `R3/references` and of `R3` SHALL have one phrase for each kind that is there, which begins with `not read:`, names the first one with the number of the others, and says why; and no such phrase when none is there. What the pass leaves out by rule, whether it is there or not, SHALL be named in a phrase that does not begin with `not read`: a reader of the report takes these words to mean that something is there which could hold a name. A name of one side that was compared settles the article all the same: the phrases decide only where nothing was compared.

Where the manuscript directory has no `docs`, `R3/references` SHALL have `not_run` with that reason. For a run that stops with exit code 2 each rule SHALL have `not_run` with the reason.

#### Scenario: The code pass finds nothing

- **WHEN** the code pass exits with 0 and a report was asked for
- **THEN** the report tells a pass that compared names from one that had no document, no script or no name to compare

##### Example: the report of the code pass

- **GIVEN** a script that defines `fit_model`, `_hidden`, `mse` and `unused_name`, one that is not Python, an empty one and one named `test_a.py`; a document that names `fit_model`, `no_such`, `word`, `ab` and the label `thm_one`, one without names, and one under `legacy`; and a LaTeX file with the label
- **WHEN** `propositions audit code` runs with `--report`
- **THEN** `R3/references` examined `fit_model`, `no_such` and `thm_one` and skipped `word` and `ab`; `R3/definitions` examined `fit_model` and `unused_name` and skipped `_hidden` and `mse`; `R3/files` skipped the script that is not Python, the one named `test_a.py` and the one under `legacy`, and found no name in two; and `R3` has one error, two notes and one warning

##### Example: a code pass with nothing to compare

- **GIVEN** a script that defines one name of five characters and a document without names; the same with files that hold no program (`notes.txt`, `LICENSE`, one under `.git`); and the same with one more thing: `fit.R`, `FIT.PY`, `fit.pyx`, `model.inp`, a file `fit`, `test_a.py`, a document under `docs/legacy`, a document with a fenced code block, `docs/B.MD`, a link to a directory with a script or a document, a link to nothing named `fit.R`, or a script given as the directory of the code
- **WHEN** the command runs with `--report` on each
- **THEN** `R3` has the article under `nothing_to_compare` in all of them; its `scope` has no phrase that begins with `not read` in the first two, and one that names the thing in each of the others

##### Example: a code pass with no documents, and one that stops

- **GIVEN** a manuscript directory without `docs`, and a script that defines one name of five characters; and then a second script that is not UTF-8
- **WHEN** the command runs with `--report` on the first, and again with the second
- **THEN** the first report has `not_run` for `R3/references` and the article under `nothing_to_compare` of `R3`; the second run exits with 2, and in its report each rule has `not_run` with the reason that names the file
