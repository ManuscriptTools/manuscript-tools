---
name: prop-all
description: >-
  Run the next steps for a whole LaTeX manuscript: work out from its files how far it has got,
  run the next unfinished step through the existing propositions skills, determine the state again
  and go on, and end with a report of what was done, what was found and what comes next. It writes
  nothing itself: every write is confirmed inside the skill it invokes. Use whenever the user wants
  a paper taken through the process as a whole or its next step run for them ("這篇文章跑一遍",
  "go through the whole article", "run the next step", "do whatever comes next", "run it all") —
  even if they never name this skill. Also where to begin when there is only a topic, an outline or a
  half-written draft ("我要寫一篇，從哪裡開始", "start this paper"). Not for only saying how far it has got
  (/propositions:prop-status), one passage (/propositions:prop-extract), the next sentence
  (/propositions:prop-next), how the sentences of one paragraph relate
  (/propositions:prop-structure), one unclear passage (/propositions:prop-clarify), validating a
  ledger (/propositions:prop-validate), or outlining the paper or reordering it
  (/propositions:prop-outline-draft): those go straight to their own skills.
allowed-tools:
  - Read
  - Bash
  - Skill
  - AskUserQuestion
---

# All — run the next steps for the whole article

This skill is an orchestration skill. It holds the order of the other skills and what each one needs
first; they hold how each step is done. Read a step in its own skill: nothing here restates one.

It keeps no progress file. The state comes from the files on every run, so a run that was
interrupted or declined resumes by running it again.

How the state is determined, the read-out and the report are shared with
`propositions:prop-status`, in `${CLAUDE_PLUGIN_ROOT}/docs/skill-setup/article-state.md`: first
read that file. When it cannot be read, stop and name the file that is missing; do not rebuild its
text from memory or from another skill. In that file "the skill" is this skill.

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

Then go on with the next section, and after it follow "The ledger and the manuscript" of the shared file:
establish `LEDGER` and `MAIN`, and fingerprint the files before a skill that writes is invoked.

## When the text is not there yet

Follow "Before there is text" of the shared file. To learn how an outline
stands, invoke `/propositions:prop-status` once and take what it says about the outline. Then invoke
the skill of the row that holds, or stop where the section says so, and say what the author has to do. After each paragraph that `/propositions:prop-write` has written, go on with
the next one that is not written; the author confirms each inside that skill, and one that is declined
stops the run.

## Determine the state

Follow "Determine the state" of the shared file, with "Coverage: read the runs". The table there
gives the action for each state.

## Act on the state

State the current state and what you will do, then do it. Invoke the skill in the table with
`LEDGER` and `MAIN` already resolved, so that it does not ask again. For `ledger-incomplete`, give
`/propositions:prop-extract` the first section that has counted runs.

When the invoked skill finishes, determine the state again and continue, until the state is `ready`
or something below stops the run.

This skill writes nothing to the manuscript, the ledger or the sidecars. Every write happens inside
the invoked skill, under that skill's own dry-run and confirmation, and this skill never answers a
confirmation on the user's behalf.

## When to stop

Stop, say the current state, and say that running this skill again resumes from the files, when:

- the user declines a confirmation;
- an invoked skill stops or fails: pass on its reason;
- a tool exits with an error (exit 2), or did not run (exit 3): assume no state;
- the state is `ledger-invalid` or `structure-invalid`: report the failures.

Do not retry, and do not work around the failure. An invalid ledger or sidecar is not repaired here.
A ledger scaffolded before version 0.10.0 has `_meta.json` but no `main.jsonl`, and the validator
exits 2: tell the user to create an empty `main.jsonl` and run this skill again.

## Read-out

In state `ready`, give the read-out as "Read-out" of the shared file says, and compare the
fingerprints as it says at its end.

## Steps that run only on request

These run only when the user asks for them. In the report, say what each one not run would answer.

| Skill | Answers | Needs |
|---|---|---|
| `/propositions:prop-proofread` | Is each claim faithful to the text and supported by what it cites (the walk over the ledger)? Where does a reader stall (the readability sweep)? | for the walk over the ledger, a ledger that passes `/propositions:prop-validate`; the readability sweep runs in any state |
| `/propositions:prop-audit` | Do the manuscript, ledger, code and bibliography agree? | a ledger that passes `/propositions:prop-validate` |
| `/propositions:prop-clarify` | How can a passage the author points at be rewritten so that a reader can follow it? | nothing: it runs in any state |

A request for readability alone runs nothing else above: the readability sweep of
`/propositions:prop-proofread` for a request to sweep a section or the manuscript, or
`/propositions:prop-clarify` for a passage the author points at; neither needs a ledger or creates
one.

## Report

End a run that reached `ready` with the items of "Report" in the shared file, in its order.

Then invoke `/propositions:prop-status` with `LEDGER` and `MAIN` already resolved, and add to the report
what it says under "Is the article sound": the entries of the obligations table that passed, failed
and are unverified, in its words. It is the only skill that computes this. For the entries that
failed, name `/propositions:prop-fix`, and let the author say which to fix.
