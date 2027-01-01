# The tool and the paths

The opening that the skills which run the plugin's tool on a ledger share. The skill that
reads this file has already set `PLUGIN_ROOT` and `CLI`, the launcher of the tool, in its own text
(`README.md` of this directory says why those lines are not here).

## When the tool did not run

What these skills check and compute is done by the plugin's command-line tool, and there is no other
version of it. A call that prints a line that begins `propositions: NOT RUN` and exits 3 did nothing.
The step then says what follows: the skill stops, or it leaves that check out and says so. Nothing of
it is worked out by hand unless the step says how, and a check that did not run is never reported as
passed. Tell the user the reason on the line, and what to do:

- **On macOS, and on Linux with an x86-64 or ARM64 processor, start a new session.** The plugin fetches the
  tool in the background when a session starts, so ask again a minute later. When it cannot be fetched, a
  message at the start of the session says why (no network, for one; on a small Linux system `curl` or
  `gzip` can be missing). Do not build it there.
- **On another system, build the tool once.** The release has no binary for it. It is built from the tag of
  the release, with git and a Swift toolchain of version 6.2 or later (<https://www.swift.org/install/>).
  The line gives the version, and the path, which ends in `own/propositions`:

  ```bash
  VERSION='<the version on the line, without the v>'
  OWN='<the path on the line>'
  DIR=$(mktemp -d) &&
  git clone --depth 1 --branch "propositions-cli-v$VERSION" https://github.com/ManuscriptTools/manuscript-tools.git "$DIR/manuscript-tools" &&
  swift build --package-path "$DIR/manuscript-tools" -c release --product propositions &&
  mkdir -p "$(dirname "$OWN")" &&
  cp "$DIR/manuscript-tools/.build/release/propositions" "$OWN"
  ```

- **On Windows, use WSL**, which is Linux, so the plugin fetches the tool there too. The package is not built on Windows itself.

Whether to build is the user's choice: run these lines only when the user asks for it. Nothing in the
plugin writes to `own/`. The launcher runs that file only where the pinned binary is not there, and
only when it has the version that the plugin needs. Its SHA-256 is not pinned, so each run prints a
line that begins `propositions: YOUR OWN BUILD` on standard error: say once in the report that the
results come from it. After an update of the plugin that needs another version, the line `NOT RUN` says
so, and the tool is built again with the same lines: each run clones the release that the line names into a
new temporary directory, so nothing of an earlier build is used and nothing is written to the repository of
the manuscript.

## The ledger and the manuscript

Establish, from the request or by asking once (AskUserQuestion, all at once, together with
anything else the skill asks for):

- `LEDGER` — the ledger directory (holds `main.jsonl` and `_meta.json`).
- `MAIN` — the manuscript's main `.tex` file.

## The lines that begin every call

A variable that one Bash call sets is gone in the next. So every call of the skill begins, in this
order, with:

1. the paths, written out:

   ```bash
   LEDGER='<ledger directory>'
   MAIN='<main .tex file>'
   ```

2. the skill's own block that sets `PLUGIN_ROOT` and `CLI`;
3. each value that an earlier call of the skill printed as `NAME=<value>`, written
   `NAME='<value>'`, and each placeholder line of an earlier block (`ID='<paragraph id>'`), with its
   value.

Every value stands between single quotes, also one that was printed without them, and a `'` inside
it is written `'\''`. Do not run a line again to get its value back: `mktemp` would make a new, empty
directory, and a fingerprint taken again would be compared with itself.

When a skill runs steps of another skill, the calls of those steps begin with the lines of that
other skill, and what they print belongs to it.

## When there is no ledger

If `LEDGER` has no `_meta.json`, the manuscript has no ledger: stop and point to
`/propositions:prop-onboard`, which scaffolds the ledger, and then to `/propositions:prop-extract`.
A skill whose own text says what it does for a manuscript without a ledger does that instead.

## What runs without a question

The `allowed-tools` of a SKILL.md names the tools that Claude Code runs without asking the author,
from the start of the skill until the author's next message. It spares questions and restricts
nothing: a skill can use a tool that is not on the list, and then the author's permission settings
decide whether Claude Code asks.

No skill of this repository's plugins lists `Write`, `Edit` or `Agent`. Where the settings ask
before a file is written, the author is asked for each file that a skill writes with those tools,
also for a file in a stage directory, until the author allows it for the rest of the session. That
question is Claude Code's own and comes on top of the confirmation a skill asks for. In a run with
nobody to answer, such as `claude -p`, Claude Code refuses the write instead of asking: the settings
have to allow `Write` and `Edit` before the run.

This makes the list shorter and blocks no write. Most of the skills list `Bash`, because they
use it at nearly every step, and a Bash command can write files. That a skill writes only the files
it names is kept by its rules.
