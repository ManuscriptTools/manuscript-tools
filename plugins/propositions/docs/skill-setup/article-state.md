# The state of an article — how far a manuscript has got

This file is the procedure that `propositions:prop-status` and `propositions:prop-all` share: the
state a manuscript is in, decided from its files, and the read-out and the report of a manuscript
that is `ready`. It is not a skill: each of the two skills reads it, and in this file "the skill"
is the skill that reads it. `prop-status` reports the state and invokes no skill; `prop-all` acts
on it.

The skill that reads this file runs, in its own text, the lines that set `PLUGIN_ROOT`, `CLI`, `VOCABULARY`
and `STATE_DIR` before the commands of this file (`README.md` of this directory says why the line that
sets `PLUGIN_ROOT` is not here). `CLI` is the launcher of the plugin's tool. Every state but the first is
decided by the tool: when a call below prints a line that begins `propositions: NOT RUN` and exits 3, the
state is not known. Stop, say so with the reason on the line, and say what the user can do, as
`scripts-and-paths.md` of this directory says under "When the tool did not run".

## The lines that begin every call

A variable that one Bash call sets is gone in the next. After the skill's block has run once, begin
every call with its first three lines (`PLUGIN_ROOT`, `CLI` and `VOCABULARY`), the `STATE_DIR=` line that the block
printed, its value between single quotes, and the paths, written out (a `'` inside a value as `'\''`):

```bash
LEDGER='<ledger directory>'
MAIN='<main .tex file>'
```

Do not run the `mktemp` line again: the first fingerprints are in the directory it made.

## The ledger and the manuscript

After those lines, establish, from the request or by asking once (AskUserQuestion, all at once):

- `LEDGER` — the ledger directory (`find . -name _meta.json -not -path './.git/*'` finds an existing
  one). With no ledger yet, `propositions:prop-onboard` chooses where it goes.
- `MAIN` — the manuscript's main `.tex` file. With a ledger, `source.file` in `_meta.json` names it,
  relative to the repository root (`grep -m1 '"file"' "$LEDGER/_meta.json"`): use that, not a file
  that looks like the main one.

Fingerprint the files before anything else. `No such file or directory` about a file of
the ledger is a file that does not exist yet; about `MAIN` it is a wrong path: establish `MAIN` again.
After any other message, such as `Permission denied`, stop and say which file cannot be read. `LC_ALL=C`
keeps warnings about the language of the system out of the messages.

```bash
LC_ALL=C shasum -a 256 "$MAIN" "$LEDGER/main.jsonl" "$LEDGER/structure.json" "$LEDGER/discourse.jsonl" > "$STATE_DIR/before.sha256" 2> "$STATE_DIR/before.err"
cat "$STATE_DIR/before.err"
```

## Before there is text

An article can begin before there is text to read. Go through this section before "The ledger and the
manuscript" above: a new article has neither, and the author is not asked for files that do not exist.
The body has text when a sentence stands between `\begin{document}` and `\end{document}`, in the main
file or in a file it includes. The outline is the three `outline-*.jsonl` files. The first row that holds
decides:

| What there is | What comes next |
|---|---|
| a topic, no outline, and no body with text | `/propositions:prop-outline-draft` |
| an outline with a section that does not stand as approved, and no body with text | the author reads the outline and says that it is approved: `/propositions:prop-approve`. Only the author's own words approve, so the skill stops here |
| an approved outline derived from this manuscript, with a paragraph that is not written | the outline was changed after it was derived, and a paragraph added at the end would not follow it: `/propositions:prop-reorganize` rewrites the manuscript from it. The skill stops here and says so |
| any other outline whose sections stand as approved, with a paragraph that is not written | `/propositions:prop-write`, one paragraph of the outline at a time, after the two steps below |
| a body with text, and none of the above | the states below |

An outline is derived from this manuscript when the `from` of a record names a file of the manuscript.
A paragraph of the outline is not written when no record of `outline-trace.jsonl` names it, its record has
no such `from` and does not carry `dropped`, and it is not in an option of `outline-choices.jsonl` that was
not chosen; `/propositions:prop-write` settles which one is next. When the only ones left wait for a
choice, stop and name the group: the choice is made with `/propositions:prop-outline-revise`. Which sections
stand as approved is what the outline's "status" says, in `outline-actions.md` of this directory.

Before the first paragraph is written:

1. The article needs a main file. When there is none, stop and ask the author to make one with the class
   of the venue and nothing between `\begin{document}` and `\end{document}`: no skill makes it.
2. It needs a ledger: without `$LEDGER/_meta.json`, `/propositions:prop-onboard`.

When the ledger or a sidecar is invalid, the fourth row does not hold: the states below come first. The
empty pair of sidecars beside a ledger without a proposition, which `/propositions:prop-write` leaves when
the first paragraph was declined, does not count as invalid. When the
last row holds and there is an outline, say which of its sections do not stand as approved, and, when it was
derived from this manuscript, that a change of the order, a merge or a drop made since then is carried over
with `/propositions:prop-reorganize`: no file shows whether there was one. Then go on with the states.

## Determine the state

Check in this order. The first state that holds is the current one: each state assumes the ones
before it are settled.

| State | Holds when | Action |
|---|---|---|
| `no-ledger` | `$LEDGER/_meta.json` is missing | `/propositions:prop-onboard` |
| `ledger-invalid` | `validate ledger` exits with 1 | Stop and report; point to `/propositions:prop-validate` |
| `ledger-incomplete` | the coverage check leaves uncovered sentences of the body | `/propositions:prop-extract`, one section at a time |
| `no-structure` | `structure.json` or `discourse.jsonl` is missing | `/propositions:prop-annotate`, which annotates 100 propositions or more, or a ledger not in reading order, in batches, and a shorter ledger in reading order in one pass; the 100 counts only the propositions that are not retired |
| `structure-invalid` | `validate structure --partial` exits with 1 | Stop and report; point to `/propositions:prop-annotate` |
| `no-moves` | `structure metrics` has no `moves` field, or its `proposition_share` or `paragraph_share` is below 1 | `/propositions:prop-annotate`, which takes its moves-only path at any length when the tree is in place and only moves and types are missing, and otherwise does one full annotation |
| `ready` | none of the above | The read-out and the report |

```bash
"${CLI[@]}" validate ledger --jsonl="$LEDGER/main.jsonl" --meta="$LEDGER/_meta.json" --tex="$MAIN"
```

Exit 0 means that the ledger is valid, and exit 1 that it is not. Exit 2, here or from `validate structure`,
means that a file could not be read or an argument is wrong, and exit 3 that the tool did not run: neither
decides a state. Stop there, report what was printed, and assume no state. After exit 0:

```bash
grep -n 'begin{document}\|end{document}' "$MAIN"
```

Then, with the two line numbers it printed:

```bash
A='<line of \begin{document}>'; B='<line of \end{document}>'
"${CLI[@]}" validate coverage --tex="$MAIN" --lines="$A-$B" --jsonl="$LEDGER/main.jsonl" --main="$MAIN" --format=json
grep -c '"id"' "$LEDGER/main.jsonl"
"${CLI[@]}" structure metrics --jsonl="$LEDGER/main.jsonl" --format=json
"${CLI[@]}" validate structure --jsonl="$LEDGER/main.jsonl" --vocabulary="$VOCABULARY" --partial
```

The states depend on exit codes, so run these without a pipe: `| tail` reports the exit code of
`tail`. The call has the exit code of its last line, which is the one that decides `structure-invalid`. An empty `main.jsonl` passes the validator, so a freshly scaffolded ledger is
`ledger-incomplete`, not `ledger-invalid`. The `grep -c` counts every line with an id, retired
propositions included, so it is an upper bound of the number of propositions: under 100, the
ledger holds fewer than 100. When it is 100 or more, count the propositions that are not retired
(records without a `"retired"` key) before choosing the batched path, so that the threshold of 100
is exact. This prints the number of propositions that are not retired; the batched path applies
when it is 100 or more:

```bash
grep -cvE '^[[:space:]]*(//|$)|"retired"[[:space:]]*:' "$LEDGER/main.jsonl"
```

It counts the lines that are neither empty, nor a `//` comment, nor a record with a `"retired"`
key. In JSON only a key is followed by a colon, so a string that reads `retired` is not counted
as one. The schema has no other object with a `retired` key, so the line test matches the
top-level key that `structure split` tests.

### Coverage: read the runs

Set `A` and `B` to the lines of `\begin{document}` and `\end{document}`. In a multi-file manuscript
also run the check on each file in the `\input` tree, over the whole file.

Do not use the check's exit code: a finished ledger exits 1 too. Read every run in `uncovered`.
Only sentences of the body count, including one that shares a run with a command. LaTeX commands
with no sentence (a bare `\vspace{1em}`), headings, front matter, author statements
after the body (contributions, funding, competing interests), appendix instruments and the
bibliography do not.

Which runs count is a judgment that decides the state; it accepts nothing. Keep the location of
every run you did not count: the report lists them, so that the user can check them. Ask the author
once, in one question that lists them all, which of them the author accepts leaving out; only the
author accepts, and you never accept one on the author's behalf. When you kept no such run, ask
nothing and pass none. Pass these runs to
`/propositions:prop-annotate` when you invoke it, only those the author accepted, and say that the
author accepted them in this conversation: a run the author did not accept is uncovered text, and
annotation's precondition stops on it. No file records the acceptance; it holds for the
conversation in which the author gave it.

## Read-out

In state `ready`:

```bash
"${CLI[@]}" validate structure --jsonl="$LEDGER/main.jsonl" --vocabulary="$VOCABULARY"
"${CLI[@]}" structure explain --jsonl="$LEDGER/main.jsonl" --all --vocabulary="$VOCABULARY" > "$STATE_DIR/readout.txt"
grep -E '^== |^propositions: NOT RUN' "$STATE_DIR/readout.txt"
```

Then, with the id of the section to show:

```bash
SECTION='<section id>'
"${CLI[@]}" structure explain --jsonl="$LEDGER/main.jsonl" --section="$SECTION" --vocabulary="$VOCABULARY"
```

The check without `--partial` asks whether the finished article has kept what it promised. Exit 1
is a finding about the article, for example a commitment that was never discharged: it goes into
the report, and it does not stop the analysis or change the state.

The `== ` lines give each section's id, heading and role. Show the section the user named, or the
first section when none was named; the whole read-out stays in `$STATE_DIR`, outside the ledger directory.

Then compare the fingerprints:

```bash
LC_ALL=C shasum -a 256 "$MAIN" "$LEDGER/main.jsonl" "$LEDGER/structure.json" "$LEDGER/discourse.jsonl" > "$STATE_DIR/after.sha256" 2> "$STATE_DIR/after.err"
grep -v ': No such file or directory$' "$STATE_DIR/before.err" "$STATE_DIR/after.err"
diff "$STATE_DIR/before.sha256" "$STATE_DIR/after.sha256"
```

A line that `grep` prints names a file whose fingerprint could not be taken, or an error file that is
not there: then the comparison has not been made, also when `diff` prints nothing, and you say so.

The files that differ are the files written. If no write was confirmed, the diff must be empty;
if it is not, say so before anything else.

## Report

End a run that reached `ready` with these items, in this order:

1. The state reached and the steps run.
2. The validator result.
3. The uncovered runs not counted, by location, and which of them the author accepted.
4. The sections with their roles, and the paragraph count (`paragraphs` in `structure metrics`).
5. The counts of moves and paragraph types (`counts` and `type_counts` under `moves`).
6. The findings from the check without `--partial`.
7. The path of the read-out.
8. The files written.
9. The optional steps not run, and what each would answer.
10. The next step.
