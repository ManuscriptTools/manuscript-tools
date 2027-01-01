# The command-line tool

Every check and computation of these skills is a command of the plugin's `propositions` command-line
tool (`validate`, `structure`, `cite-order`, `revise`, `write` and the others). The plugin's session-start hook
fetches it in the background on macOS, and on Linux with an x86-64 or ARM64 processor (a release, checked against the
SHA-256 pinned in `hooks/cli.lock`, and on macOS against the signing team too). A skill runs it through the launcher `hooks/run-cli.sh`, which runs that binary
only when it is the pinned one. Where there is none, it runs the file that the user built and put in
place, and says so; otherwise it prints `propositions: NOT RUN` with the reason and exits 3. The pinned binary can be missing on another system, while the first session after an
update is still fetching it, when that session started without a network, or when the plugin was loaded without its hooks; once it is
installed, none of these keeps a command from running. What the user can do is in `scripts-and-paths.md`
of this directory, section "When the tool did not run".

The line that calls the launcher is in the skill's own text, because it names the plugin's data
directory, which only the skill's text receives (`README.md` of this directory says why). Run it
as the skill writes it; do not write a call of the launcher from this file.

The tool takes a path after its option or inside it, and a step writes it one way or the other;
written inside its option, as `--jsonl="$LEDGER/main.jsonl"` and `--tex="$MAIN"`, a path is
never read as an option.

## What the exit status says

| Status | What it says |
|---|---|
| 0, 1, 2 | The command ran. What each status means is the command's own; the step that runs it says what to do |
| 3, with the line `propositions: NOT RUN (…)` | Nothing ran: the tool is not installed, or the file is not the pinned one |
| any other (126 or 127: the system could not start the file) | Nothing ran |

When nothing ran, do what the step says for that case: stop, do the step by hand, or report the
check as not checked. A check that did not run is never reported as passed.
