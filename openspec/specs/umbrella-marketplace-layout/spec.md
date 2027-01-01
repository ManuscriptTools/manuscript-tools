# umbrella-marketplace-layout Specification

## Purpose

TBD - created by archiving change 'umbrella-marketplace-migration'. Update Purpose after archive.

## Requirements

### Requirement: Plugins monorepo layout with a single tool implementation

The repository SHALL host all plugin content under `plugins/<name>/` directories, with `plugins/propositions/` as the core plugin (the domain-general manuscript-QA skills, with their documents and data files). `plugins/flow/` holds the skills, documents and templates for laying out, revising and approving the flow of an article and for reporting its state; it holds no tool script and depends on the core plugin, and judging a flow stays with the core plugin. `plugins/cite-check/` holds the skill, the agents and the record format for checking the citations of a manuscript against the cited works; it holds no tool script except the two hook scripts that fetch and run its command, and depends on no other plugin, because it needs no ledger. Each tool SHALL have exactly one implementation, written in Swift, in the one Swift package at the repository root (`Package.swift`, `Sources/`, `tests/PropositionsKitTests/`), outside every plugin directory. No plugin SHALL hold a Python file. The Python versions that the tools are ports of were deleted on 2027-01-01 (issue 328); what they answered to the cases of the tests is kept under `tests/fixtures/retired-python/`, with a record for each tool of calls that succeed and of calls that find something, in every format, and the tests compare the commands with it and need no Python. Where a specification says that two versions run on one case, or that both print something, the second version is the record. Which file a name written in a `location` means is stated in the citation-order specification. The `\input` tree is read by `ReadingOrder`, by the rules that `multifile-manuscript-support` states, and its test reads the cases of `tests/fixtures/input-tree-cases.json`. The hook scripts that fetch and run a binary are copied into each plugin that has a command, because an installed plugin cannot read another; tests compare the copies (specifications `citation-order` and `flow-skills`). No other logic is written twice. The repository SHALL NOT ship a plugin directory that contains no skills and no scripts.


#### Scenario: Core plugin owns the toolchain

- **WHEN** a maintainer edits a validator or an audit
- **THEN** the edit occurs in the Swift package at the root
- **AND** no second implementation of it exists in the repository, in any language

#### Scenario: Domain-general content stays in the core plugin

- **WHEN** a new skill, rule, or script is proposed for this repository
- **THEN** it is placed in `plugins/propositions/` unless it depends on a domain-specific toolchain (e.g. sympy substitution checking, Lean bridging), or belongs to an object that the maintainer has given a plugin of its own
- **AND** a separate `plugins/<domain>/` directory is created only at the moment such domain-specific content actually lands, never as an empty placeholder

#### Scenario: Checking citations against the works

- **WHEN** a skill is proposed whose request is to check the citations of a manuscript against the cited works
- **THEN** it is placed in `plugins/cite-check/`, which declares no dependency
- **AND** comparing the keys and labels of citations with the bibliography, without reading the works, stays with `propositions:prop-audit`, and the descriptions of both skills say which does what

#### Scenario: An object with a plugin of its own

- **WHEN** a skill is proposed whose request is to lay out, revise or approve the flow of an article, or to report its state
- **THEN** it is placed in `plugins/flow/`, its name begins with `flow-`, and `plugins/flow/` declares its dependency on `propositions`
- **AND** a request to have a flow judged is answered by `propositions:prop-proofread`, not by a skill of `plugins/flow/`
- **AND** the objects that have a plugin of their own are named here one by one: `flow`, and the citations of a manuscript, in `cite-check`. Another is added by changing this requirement, not by analogy

##### Example: the Swift package is at the root and nowhere else

- **GIVEN** the repository
- **WHEN** it is searched for Swift files
- **THEN** `Package.swift` is at the root, and no directory under `plugins/` holds a Swift file

##### Example: a location is read alike in both languages

- **GIVEN** a list of location strings, some written as the schema writes them and some not, and what `parse_location_v16` of the deleted Python validator gave for each
- **WHEN** each is given to the Swift package
- **THEN** it refuses the same strings and gives the same line numbers and file for the others

##### Example: lines are counted alike in both languages

- **GIVEN** texts that hold line feeds, carriage returns, the two together, a form feed and a line separator
- **WHEN** the Swift package splits each into lines
- **THEN** the lines are those that the deleted `refresh-prop-locations.py` made of it

##### Example: a retired block is judged alike in both languages

- **GIVEN** `retired` values that are well formed and values that are not
- **WHEN** each is given to the Swift package
- **THEN** it takes the values for a block that retires its proposition that `retired_problem` of the deleted Python validator took


<!-- @trace
source: idd-239-220-executables
updated: 2027-01-01
code:
  - plugins/cite-check/hooks/cli.lock
  - plugins/cite-check/hooks/fetch-cli.sh
  - plugins/cite-check/hooks/hooks.json
  - plugins/cite-check/hooks/run-cli.sh
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/tschema-check/hooks/cli.lock
  - plugins/tschema-check/hooks/fetch-cli.sh
  - plugins/tschema-check/hooks/hooks.json
  - plugins/tschema-check/hooks/run-cli.sh
  - plugins/tschema-check/skills/tschema-check/SKILL.md
  - scripts/release-signed.sh
  - tests/PropositionsKitTests/CiteCheckPluginTests.swift
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - tests/PropositionsKitTests/ReleaseScriptTests.swift
  - tests/PropositionsKitTests/TschemaCheckTests.swift
-->

---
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


<!-- @trace
source: idd-337-linux-plugins
updated: 2027-01-01
code:
  - .claude-plugin/marketplace.json
  - CHANGELOG.md
  - CLAUDE.md
  - README.md
  - docs/RELEASE-FLOW.md
  - plugins/cite-check/.claude-plugin/plugin.json
  - plugins/cite-check/README.md
  - plugins/cite-check/hooks/cli.lock
  - plugins/cite-check/hooks/fetch-cli.sh
  - plugins/cite-check/hooks/run-cli.sh
  - plugins/cite-check/skills/cite-check/SKILL.md
  - plugins/flow/.claude-plugin/plugin.json
  - plugins/flow/README.md
  - plugins/flow/docs/COMMAND-LINE-TOOL.md
  - plugins/flow/hooks/cli.lock
  - plugins/flow/hooks/fetch-cli.sh
  - plugins/flow/hooks/run-cli.sh
  - plugins/propositions/.claude-plugin/plugin.json
  - plugins/propositions/README.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/docs/skill-setup/scripts-and-paths.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/run-cli.sh
  - plugins/tschema-check/.claude-plugin/plugin.json
  - plugins/tschema-check/README.md
  - plugins/tschema-check/hooks/cli.lock
  - plugins/tschema-check/hooks/fetch-cli.sh
  - plugins/tschema-check/hooks/run-cli.sh
  - plugins/tschema-check/skills/tschema-check/SKILL.md
  - scripts/run-tool.sh
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/OwnBuildTests.swift
  - tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - tests/PropositionsKitTests/RootEntriesTests.swift
-->

---
### Requirement: Umbrella marketplace manifest

The `.claude-plugin/marketplace.json` SHALL declare the marketplace name `manuscript-tools` and SHALL list one entry per plugin directory that exists under `plugins/`, with `source` values pointing at `./plugins/<name>`. The manifest SHALL NOT retain the legacy single `"./"` entry, and SHALL NOT list an entry whose target directory contains no skills and no scripts. The install commands of the README and the commands of `docs/RELEASE-FLOW.md` SHALL use the same marketplace name as the manifest.

#### Scenario: Marketplace lists the core plugin

- **WHEN** a user registers the marketplace and lists available plugins
- **THEN** `propositions` appears and is installable from its `./plugins/propositions` source
- **AND** no entry resolves to a directory without installable content

#### Scenario: The manifest, the specification and the documents name one marketplace

- **WHEN** the manifest, this requirement, the "Install" section of the README and `docs/RELEASE-FLOW.md` are read
- **THEN** each names the marketplace `manuscript-tools`
- **AND** neither the "Install" section nor `docs/RELEASE-FLOW.md` names `propositions-projects`

---
### Requirement: Supported ledger schema range is declared, not vendored

The core plugin SHALL declare the supported propositions-ledger schema range (currently up to 1.10) in its plugin description and in a "Schema compatibility" section of its README. The repository SHALL NOT hold a copy of any manuscript's SCHEMA.md. The canonical contract is `docs/SCHEMA.md`; `plugins/propositions/docs/SCHEMA.md` SHALL be a copy of it with the same bytes, which `propositions:prop-onboard` copies into a new ledger, because an installed plugin holds nothing from outside its directory. A ledger that exists goes by its own copy.

#### Scenario: User checks schema compatibility

- **WHEN** a user reads the core plugin's README or manifest description
- **THEN** the supported schema range is stated, including version-conditional validator rules (v1.2+ / v1.4+)
- **AND** no manuscript's SCHEMA.md is in this repository

#### Scenario: A ledger is made from the installed plugin alone

- **WHEN** `propositions:prop-onboard` makes a ledger where only the plugin is installed
- **THEN** `SCHEMA.md` and `EXTRACTION-PROMPT.md` are found at the paths the skill names, inside the plugin
- **AND** the `SCHEMA.md` of the plugin has the bytes of `docs/SCHEMA.md` of the repository


<!-- @trace
source: idd-302-cli-0-9-0
updated: 2026-12-31
code:
  - docs/SCHEMA.md
  - plugins/propositions/docs/CHECK-REPORT.md
  - plugins/propositions/docs/OBLIGATIONS.md
  - plugins/propositions/docs/OUTLINE.md
  - plugins/propositions/docs/READINGS.md
  - plugins/propositions/docs/SCHEMA.md
  - plugins/propositions/docs/STRUCTURE.md
  - plugins/propositions/docs/VERIFICATION.md
  - plugins/propositions/docs/skill-setup/article-state.md
  - plugins/propositions/docs/skill-setup/command-line-tool.md
  - plugins/propositions/docs/skill-setup/outline-actions.md
  - plugins/propositions/hooks/cli.lock
  - plugins/propositions/hooks/fetch-cli.sh
  - plugins/propositions/hooks/hooks.json
  - plugins/propositions/hooks/run-cli.sh
  - plugins/propositions/skills/prop-all/SKILL.md
  - plugins/propositions/skills/prop-annotate/SKILL.md
  - plugins/propositions/skills/prop-extract/SKILL.md
  - plugins/propositions/skills/prop-fix/SKILL.md
  - plugins/propositions/skills/prop-onboard/SKILL.md
  - plugins/propositions/skills/prop-proofread/SKILL.md
  - plugins/propositions/skills/prop-reorganize/SKILL.md
  - plugins/propositions/skills/prop-status/SKILL.md
  - plugins/propositions/skills/prop-sync/SKILL.md
  - plugins/propositions/skills/prop-validate/SKILL.md
  - plugins/propositions/templates/ledger/_meta.template.json
  - tests/PropositionsKitTests/CheckingSkillsTests.swift
  - tests/PropositionsKitTests/ComparisonGroupsTests.swift
  - tests/PropositionsKitTests/CompositionSkillsTests.swift
  - tests/PropositionsKitTests/ConstructionSkillsTests.swift
  - tests/PropositionsKitTests/FetchHookTests.swift
  - tests/PropositionsKitTests/LedgerSkillsTests.swift
  - tests/PropositionsKitTests/PropositionWalkTests.swift
  - tests/PropositionsKitTests/SchemaRangeTests.swift
  - tests/PropositionsKitTests/SkillShellTests.swift
-->

---
### Requirement: Migration notes for installed users

The repository README SHALL contain a "Migration notes" section describing how existing users move from an earlier name of the marketplace (`propositions`, then `propositions-projects`) and from the deprecated psychquant-claude-plugins math-tools plugin, including the uninstall-before-install guidance that prevents same-name skill collisions during the transition.

#### Scenario: Legacy marketplace registrant migrates

- **WHEN** a user who registered the marketplace under its legacy name reads the Migration notes
- **THEN** the notes state whether `claude plugin marketplace update` follows the rename, and if not, provide the exact remove/re-add command sequence

#### Scenario: An install from propositions-projects moves to the new name

- **WHEN** a user who installed plugins from the marketplace `propositions-projects` reads the Migration notes
- **THEN** the notes state that the install keeps working and keeps updating under its old id
- **AND** they give the commands that remove the old marketplace, add `ManuscriptTools/manuscript-tools` and install the plugins again
- **AND** they state that removing the old marketplace uninstalls its plugins and deletes their data directories

#### Scenario: math-tools user migrates without skill collisions

- **WHEN** a user with the deprecated `math-tools` plugin from the psychquant-claude-plugins marketplace installs the core propositions plugin
- **THEN** the Migration notes instruct removing the old plugin so that same-name skills do not coexist
- **AND** the notes state that `math-tools` is not re-published by this marketplace, so the skills are invoked as `propositions:<skill>` after migration

---
### Requirement: Skills find their plugin without the marketplace name

A skill that needs the root directory of its plugin in a command SHALL take it from the text `${CLAUDE_PLUGIN_ROOT}`, written without a default value, because Claude Code replaces only that exact text when it loads the skill. No SKILL.md SHALL name the plugin cache, whose path holds the name of the marketplace the plugin was installed from.

#### Scenario: An install under another marketplace name runs the skills

- **WHEN** a skill of the `propositions` plugin runs in an install whose marketplace is registered under a name other than the one in the manifest
- **THEN** its commands use the files of the copy of the plugin that is running

##### Example: lines that set the plugin root

| line in a SKILL.md | accepted |
| --- | --- |
| `PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"` | yes |
| `PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$HOME/plugin}"` | no: Claude Code does not replace the form with a default value |
| `PLUGIN_ROOT="$(ls -d "$HOME"/.claude/plugins/cache/manuscript-tools/propositions/*/ \| tail -1)"` | no: it names the cache, and the newest copy need not be the one running |

---
### Requirement: A trace note names files that implement its requirement

A trace note, the comment `<!-- @trace … -->` after a requirement of a main specification, SHALL name at least one file that is in the repository, and SHALL NOT name an editor workspace file (`*.code-workspace`). A requirement may have no trace note.

`spectra archive` fills the note from the files recorded for the tasks of the change; when none are recorded, it takes the files that `git status` lists at that moment, which are not the implementation when that is committed already. `CLAUDE.md` SHALL therefore tell contributors to mark each task done with `spectra task done --change <change> <task> --file <file>`, one `--file` for each file of the task, before the change is archived, and to leave the record of the change under `.spectra/touched/` in place until the archive has run.

#### Scenario: The specifications are checked

- **WHEN** the repository's test suite runs
- **THEN** it fails for a trace note that names no file of the repository, for one that names an editor workspace file, and when `CLAUDE.md` does not hold the instruction

<!-- @trace
source: idd-67-fix1
updated: 2026-12-24
code:
  - CLAUDE.md
  - tests/PropositionsKitTests/TraceNotesTests.swift
-->