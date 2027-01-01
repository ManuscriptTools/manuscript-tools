## MODIFIED Requirements

### Requirement: The flow plugin runs one pinned tool and no other program

The only source files under `plugins/flow/` (`.py`, `.sh`, `.swift`, or a file with a shebang) SHALL be `hooks/fetch-cli.sh` and `hooks/run-cli.sh`. They SHALL be those of `plugins/propositions/hooks/` with the name of the plugin changed and nothing else: the first fetches the binary that `hooks/cli.lock` names, in the background when a session starts, on macOS and on Linux with an x86-64 or ARM64 processor, into the data directory of the `flow` plugin and no other; the second runs that binary only when it has the pinned SHA-256, or, when it is not there, a build that the user put in the plugin's data directory (the capability `citation-order`), and otherwise prints one line that begins `flow: NOT RUN` and exits with 3. `hooks/cli.lock` and `hooks/hooks.json` SHALL be byte for byte those of the `propositions` plugin.

No `SKILL.md` or document of the plugin SHALL hold a program handed to an interpreter. The only command lines in the text of the plugin SHALL be `shasum -a 256 FLOW.md SOURCES.md`, run in the directory of the flow, and in `flow-renumber` the five that call `run-cli.sh` with `flow check`, `flow renumber`, `flow renumber` with `--write`, `flow renumber-check` and `flow markers`, in `flow-write` the two that call it with `flow environments`, without and with `--before`, and in `flow-cite` those that call it with `flow check`, `flow cite-split`, `flow cite-works`, `flow cite-quotes`, `flow cite-apply` and `flow cite-report`, `mkdir -p` for the directories of the check, and the two that prepare the full texts, `shasum -a 256` of a PDF and `pdftotext -layout`. `docs/COMMAND-LINE-TOOL.md` SHALL also hold the seven lines that build the tool on a system for which the release has no binary, and SHALL say that they are run only when the author asks for it.

#### Scenario: The tool is not there

- **WHEN** `flow:flow-renumber` runs `run-cli.sh` and the pinned binary is not in the data directory of the plugin
- **THEN** the line begins `flow: NOT RUN`, and the skill changes no file, says so and does not work out ids by hand

##### Example: text that is and is not allowed in the flow plugin

| Text or file in the plugin | Allowed |
| -------------------------- | ------- |
| `shasum -a 256 FLOW.md SOURCES.md` | yes |
| the line of `flow-renumber` that calls `run-cli.sh` with `flow renumber-check` | yes |
| the same line with `flow id` | no |
| the line of `flow-write` that calls `run-cli.sh` with `flow environments` | yes |
| `pdftotext -layout "<full text>.pdf" "<temporary directory>/<full text>.txt"` in `flow-cite` | yes |
| `swift build --package-path "$DIR/manuscript-tools" -c release --product propositions &&` in `docs/COMMAND-LINE-TOOL.md` | yes |
| a fenced block beginning `python3 - <<'PY'` | no |
| `jq '.version' file.json` | no |
| a file `plugins/flow/scripts/check.sh` | no |
| `hooks/run-cli.sh` with one byte changed | no |
