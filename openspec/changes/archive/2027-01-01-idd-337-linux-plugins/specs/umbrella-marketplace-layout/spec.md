## MODIFIED Requirements

### Requirement: The root-level CI entry points run the command that replaced them

The CI of a manuscript repository may check out this repository and call an entry of the root-level `scripts/` directory by its path. The repository SHALL keep these nine names there: `audit-citations.py`, `audit-code-manuscript.py`, `audit-symbols.py`, `audit-theorem-boundaries.py`, `migrate-json-to-jsonl.py`, `migrate-prop-id-to-uuid.py`, `refresh-prop-locations.py`, `validate-propositions.py` and `run-audit.sh`. Each SHALL hand its arguments, unchanged and after the words of its command, to `scripts/run-tool.sh`, and SHALL do nothing else. An entry whose name ends in `.py` SHALL be valid Python, because its callers start it with `python3`.

`scripts/run-tool.sh` SHALL run the first of these, and exit with its code: the file that the variable `PROPOSITIONS_CLI` names; the tool in the data directory of the plugin that `PROPOSITIONS_PLUGIN_DATA` names, through `plugins/propositions/hooks/run-cli.sh`; a `propositions` on the path whose `--version` is the version in `plugins/propositions/hooks/cli.lock`; on macOS, and on Linux with an x86-64 or ARM64 processor, the binary that `plugins/propositions/hooks/cli.lock` pins, fetched into `$XDG_CACHE_HOME`, or `~/.cache`, by `fetch-cli.sh` and run by `run-cli.sh`, which exits with 3 when there is none; on another system, a release build of the checkout. Without a Swift toolchain there it SHALL say so on standard error and exit with 2. When `PROPOSITIONS_CLI` names no file that can be run, it SHALL say so on standard error and exit with 2. A `propositions` on the path with another version SHALL be named on standard error and passed over.

What the command prints and the options it takes are those of the command, not of the script it replaced: `migrate-json-to-jsonl.py` and `migrate-prop-id-to-uuid.py` write only with `--write`. A checkout of a tag before this change keeps the scripts as they were.

The directory also holds `release-signed.sh`, the maintainer's script for releasing the Swift binary; it is not an entry point for the CI of others.

#### Scenario: A workflow calls an entry

- **WHEN** a downstream workflow checks out this repository and runs `propositions-plugin/scripts/run-audit.sh <target>`
- **THEN** `propositions audit all <target>` runs, and the workflow gets its output and its exit code

#### Scenario: A system without a released binary and without Swift

- **WHEN** an entry is called on a system for which the release has no binary, `PROPOSITIONS_CLI` is not set and there is no `swift` on the path
- **THEN** it exits with 2, and its log says to install a Swift toolchain or to name a built tool

##### Example: each root-level entry runs its command

| Entry | The command it runs |
|---|---|
| `audit-citations.py` | `propositions audit citations` |
| `audit-code-manuscript.py` | `propositions audit code` |
| `audit-symbols.py` | `propositions audit symbols` |
| `audit-theorem-boundaries.py` | `propositions audit theorems` |
| `migrate-json-to-jsonl.py` | `propositions migrate json-to-jsonl` |
| `migrate-prop-id-to-uuid.py` | `propositions migrate ids` |
| `refresh-prop-locations.py` | `propositions locations` |
| `validate-propositions.py` | `propositions validate ledger` |
| `run-audit.sh` | `propositions audit all` |
