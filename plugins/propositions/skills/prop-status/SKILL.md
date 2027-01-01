---
name: prop-status
description: >-
  Say how far a LaTeX manuscript has got, from its files: which of seven states it is in (no
  ledger, ledger invalid, ledger incomplete, no structure, structure invalid, no moves, ready), the
  read-out and the report once it is ready, which sections of its outline stand as approved and
  what has changed since, and which skill does the next thing. It invokes no skill and writes
  nothing to the repository; its scratch files go to the stage directory. Start here from a manuscript when the next skill is not known. Use whenever the user
  wants a paper analyzed as a whole or asks how far it has got ("分析這篇文章", "整篇分析",
  "這篇做到哪裡了", "analyze this paper", "where am I", "what is done", "status", "which sections are
  approved", "what changed in the outline since I approved it", "start here") — even if they never
  name this skill. Not for running the next step (/propositions:prop-all), one passage
  (/propositions:prop-extract), the next sentence (/propositions:prop-next), how the sentences of
  one paragraph relate (/propositions:prop-structure), one unclear passage
  (/propositions:prop-clarify), validating a ledger (/propositions:prop-validate), or outlining
  the paper or reordering it (/propositions:prop-outline-draft): those go straight to their own
  skills.
allowed-tools:
  - Read
  - Bash
  - AskUserQuestion
---

# Status — how far this manuscript has got

This skill says where a manuscript stands: the state its files are in, the read-out and the report
once it is `ready`, which sections of its outline stand as approved and what has changed since,
and which skill does the next thing. From a manuscript, when the next skill is not known, start
here.

It invokes no skill and writes nothing to the repository: not the manuscript, the ledger, the
sidecars or the outline files; its scratch files go to the stage directory. It names the next skill and does not run it; running the next
steps is `propositions:prop-all`.

How the state is determined, the read-out and the report are shared with `propositions:prop-all`,
in `${CLAUDE_PLUGIN_ROOT}/docs/skill-setup/article-state.md`: first read that file. When it cannot
be read, stop and name the file that is missing; do not rebuild its text from memory or from
another skill. In that file "the skill" is this skill.

## Resolve scripts and paths

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"
CLI=(bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}")
VOCABULARY="$PLUGIN_ROOT/catalog/vocabulary.yaml"
STATE_DIR=$(mktemp -d "${TMPDIR:-/tmp}/analyze-XXXXXX") && echo "STATE_DIR=$STATE_DIR"
```

`CLI` is the launcher of the plugin's tool, which decides every state but the first. What to do when it
prints `propositions: NOT RUN` (exit 3) is in the shared file and in
`${CLAUDE_PLUGIN_ROOT}/docs/skill-setup/scripts-and-paths.md`, "When the tool did not run".

Run this block once. Each Bash call is a new shell: begin every later call as "The lines that begin
every call" of the shared file says.

Then look at "Before there is text" of the shared file. When a row other than its last holds, do "The
outline" and "The next skill" below and nothing else. Otherwise follow "The ledger and the manuscript"
of that file: establish `LEDGER` and `MAIN`, and fingerprint the files before anything else.

## Determine the state

Follow "Determine the state" of the shared file, with "Coverage: read the runs". State the current
state and what decided it: for `ledger-invalid` and `structure-invalid`, the validator's failures;
for `ledger-incomplete`, the sections with counted runs. List the uncovered runs not counted, by
location. A command that exits with an error (exit 2), or that did not run (exit 3), decides no state:
report what it printed, and assume no state. A ledger scaffolded before version 0.10.0 has `_meta.json` but no
`main.jsonl`, and the validator exits 2: tell the user to create an empty `main.jsonl` and run this
skill again; this skill creates no file in the repository (its scratch files go to the stage
directory).

## The outline

When the manuscript has an outline, say which of its sections stand as approved and what has
changed since they were approved. The procedure is the outline's "status", in
`${CLAUDE_PLUGIN_ROOT}/docs/skill-setup/outline-actions.md`: read that file for this part. When it
cannot be read, stop and name the file that is missing; do not rebuild its text from memory or
from another skill. In that file "this skill" is this skill, and the files it calls files of this
plugin (`docs/OUTLINE.md` among them) are under `${CLAUDE_PLUGIN_ROOT}`, the root of this plugin.

Follow these sections of that file, without restating their steps here:

- "What the outline actions write" and "What this skill keeps, and what it does not";
- "How commands are run";
- "Resolve paths", with "The root is the repository of the outline directory" and "The lines
  that begin every call";
- "The plugin's tool";
- "The write check", which "status" runs first;
- "status", both of its commands;
- "Hard rules".

The shared file does its work with the plugin's command-line tool where that is
installed ("The plugin's tool"). The call of the launcher names the plugin's
data directory, which only this text receives. Put these two lines before the shared file's lines in
every Bash call that uses `CLI`:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"
CLI=(bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}")
```

The outline's commands make their own stage directory and set their own variables in each call;
their `STAGE` is not the `STATE_DIR` of this skill's lines above.

There is an outline when the listing of "Resolve paths" (the command that finds `OUTDIR`) prints an
`outline file` line. When it prints none, the manuscript has no outline: say so, and leave this
part out. When a command of the outline's procedure stops (no git repository, a tool missing, a
file that cannot be read), this part ends there: say why. The state of the ledger and the sidecars
stands as determined above.

Changing the outline is `propositions:prop-outline-revise`, and approving it is
`propositions:prop-approve`; this skill does neither.

## The read-out and the report

In state `ready`, give the read-out and the report as "Read-out" and "Report" of the shared file
say. This skill runs no step and writes no file to the repository: item 1 gives the state reached and no steps run,
and item 8 names no file. For item 9, name the three steps that `propositions:prop-all` runs only
on request, `propositions:prop-proofread`, `propositions:prop-audit` and `propositions:prop-clarify`:
none of them has run here.

## Is the article sound

In state `ready`, or when the author asks whether the article is sound, say what the obligations table
(`docs/OBLIGATIONS.md`) gives. Read "Computing the outcomes" of
`${CLAUDE_PLUGIN_ROOT}/docs/OBLIGATIONS.md` first; when it cannot be read, leave this part out and say
so. It needs the plugin's tool: after exit 3 (`NOT RUN`) say that this was not computed, and why.

Run each check with `--report` into the stage directory, then the command, all from the root of the
repository, with `LEDGER` and `MAIN` as they are written from there:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"
CLI=(bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}")
REPORTS="$STATE_DIR/reports"; mkdir -p "$REPORTS"
"${CLI[@]}" validate ledger --jsonl="$LEDGER/main.jsonl" --meta="$LEDGER/_meta.json" --tex="$MAIN" --report="$REPORTS/ledger.json" > "$REPORTS/ledger.txt"
```

The others are those of "The runs that are needed" there: `validate structure` with
`--vocabulary="$PLUGIN_ROOT/catalog/vocabulary.yaml"`, `validate verification` when
`verification.jsonl` is there, `validate coverage` for each file, `ledger-order`, `cite-order`,
`symbol-order`, `placement`, `placeholders`, `audit symbols`, `audit citations`, `audit code`, `audit works`
when `cite-check.jsonl` is there, and `revise check`. Without `cite-check.jsonl` the four entries on the
cited works stay unverified: say so, and name `/cite-check:cite-check`, which makes these records. A check that exits 1 has a
finding, and its report counts all the same. For `--code-root` and `--manuscript-root` take the
directories that `/propositions:prop-audit` would take, and ask only when they are not clear; when the
article has no analysis code, make an empty directory `$STATE_DIR/no-code` and give that to both commands. Then:

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"
CLI=(bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}")
REPORTS="$STATE_DIR/reports"
CODE='<directory of the analysis code>'
MANUSCRIPT='<directory of the manuscript>'
"${CLI[@]}" obligations --jsonl="$LEDGER/main.jsonl" --tex="$MAIN" --code-root="$CODE" --manuscript-root="$MANUSCRIPT" \
  --table="$PLUGIN_ROOT/catalog/obligations.yaml" --report "$REPORTS"/*.json > "$REPORTS/outcomes.txt"; echo "obligations exited $?"
tail -3 "$REPORTS/outcomes.txt"
```

Read the whole of `outcomes.txt` for the report; the last lines are its summary. Report whether the article is sound, the number of outcomes of each kind, every entry that **failed**
with its units, the reports that did not count with the reason, and the entries that are **unverified**
in four groups: no check exists yet (with the issue the entry names), a reading or a record is missing,
a warning that nobody has judged, and every other reason, as the command prints it. Do not call an article sound in other words than the command does,
and say that no article is sound yet while the table has entries without a check. For the entries that
failed, name `/propositions:prop-fix`, which takes the ones the author names. Exit 2 means that
nothing was computed: show what was printed.

## The next skill

When a row of "Before there is text" of the shared file other than its last holds, the next step is the
one of that row, with what the author has to do first when the section says that a skill stops there. Leave
out the read-out, the report and the fingerprints.

Otherwise, for the current state, say in one sentence which skill does the next thing: the one the Action
column of the shared file's table gives for that state (in state `ready`, item 10 of the report).
Do not invoke it. The user runs it, or asks `propositions:prop-all` to run the next steps.

## Compare the fingerprints

Whatever the state, end with the comparison of the fingerprints that closes "Read-out" of the
shared file (in state `ready` the read-out has already run it). This skill writes nothing to the
repository, so the diff must be empty; if it is not, say so before anything else.
