# cite-check

Checks the citations of a LaTeX manuscript against the cited works themselves, before it is submitted or posted as a preprint. It needs no ledger, so it works on any LaTeX manuscript, and it changes nothing in the manuscript: it lists what the author has to decide.

`cite-check:cite-check` answers one request, "check the citations". It looks for five kinds of problem:

1. **An entry that differs from the work.** Authors, title, journal, volume, pages and year are compared with what the work itself prints, not with a registry.
2. **A withdrawal, a retraction or a correction.** It is looked up at the source, and the day is recorded. When a preprint was withdrawn and a journal version stands, each lemma or theorem number in the manuscript is checked against the version it was taken from.
3. **A citation the work does not bear out.** Every `\cite` is read against the full text and judged `supported`, `partly supported`, `not supported`, `wrong place` or `cannot tell`. What needs an inference is `partly supported`.
4. **A work readers cannot get**, such as an internal draft. For each citation it gives a wording that stands without the citation.
5. **Entries and citations that do not match**: listed and not cited, cited and not listed.

A work whose full text was not read whole is `unconfirmed`. It is never judged from an abstract or from memory.

## What is in the plugin

- **Skill** (`skills/cite-check/`): the procedure, one task for each step.
- **Agents** (`agents/`): two, each with Read and Grep as its only tools and dispatched only from the skill. `source-reader` judges the citations of one work against its full text. `verdict-challenger` tries to overturn each of those verdicts, in both directions.
- **Format** (`docs/RECORDS.md`): the records of a check, `cite-check.jsonl`, and what the command checks in them.
- **Hook** (`hooks/`): `fetch-cli.sh` fetches the command when a session starts, and `run-cli.sh` runs it for the skill.

## The command

The mechanical part is the executable `cite-check` of the Swift package at the root of this repository. `cite-check list` lists every entry and every citation. `cite-check pages` prints a full text with the number of each page, for the readers. `cite-check check` says whether the records cover the manuscript, whether every passage they quote is on the page they name, and what waits for the author. It ends with a line that begins `cite-check: CLEAR` or `cite-check: STOP`. A file, a citation or an entry of the manuscript that the command cannot read is named, and the result is then always `STOP`.

The plugin fetches the command itself: when a session starts, on macOS and on Linux with an x86-64 or ARM64 processor, `hooks/fetch-cli.sh` downloads the release that `hooks/cli.lock` names into the plugin's data directory, in the background, and installs it only when it has the SHA-256 in the lock and, on macOS, the signing team in the lock. The skill runs it through `hooks/run-cli.sh`, which runs that file. Where it is not there (on another system, or while the download is not done), the skill makes the same checks by reading, and says in its report that no command made them.

On another system the command can be built once, with git and a Swift toolchain of version 6.2 or later (<https://www.swift.org/install/>). The line `cite-check: NOT RUN` gives the version, and the path, which ends in `own/cite-check`:

```bash
VERSION='<the version on the line, without the v>'
OWN='<the path on the line>'
DIR=$(mktemp -d) &&
git clone --depth 1 --branch "propositions-cli-v$VERSION" https://github.com/ManuscriptTools/manuscript-tools.git "$DIR/manuscript-tools" &&
swift build --package-path "$DIR/manuscript-tools" -c release --product cite-check &&
mkdir -p "$(dirname "$OWN")" &&
cp "$DIR/manuscript-tools/.build/release/cite-check" "$OWN"
```

`run-cli.sh` runs that file only where the pinned one is not there, and only when it has the version in `hooks/cli.lock`. Its SHA-256 is not pinned, so each run says on standard error that it is your own build. On Windows, use WSL, which is Linux.

## What it uses

- **Akashic** (the plugin `akashic-mcp`) for the works and their full texts. The skill `akashic-mcp:akashic-fetch-fulltext` gets a text the library does not have. Without Akashic, the author gives the files, and `pdftotext` (poppler) turns them into text.
- **Crossref** and the pages of the preprint servers, for withdrawals, retractions and corrections.

## What it does not do

- `propositions:prop-audit` compares the keys and labels of citations with the bibliography (rule R2) and does not read the cited works. This plugin reads the works. The comparison of the keys is the same code in both.
- It finds no literature the manuscript should cite, and does not judge whether the manuscript's own results are right.
- A clear result says that each citation is borne out by the passage it names, as two readers judged it. It does not say that the cited work is right.
