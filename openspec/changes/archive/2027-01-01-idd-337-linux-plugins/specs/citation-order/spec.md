## MODIFIED Requirements

### Requirement: A plugin session fetches the pinned binary and verifies it

The `propositions` plugin SHALL have, in its `hooks/` directory, a SessionStart hook `fetch-cli.sh`, a launcher `run-cli.sh`, and a lock file `cli.lock`. The lock file SHALL be exactly five lines, in this order: `version=` and three numbers separated by dots (the release), `sha256=` and 64 lower-case hexadecimal digits (the SHA-256 of the macOS binary), `team=` and ten characters that are digits or upper-case letters (the signing team), `linux-x86_64=` and `linux-aarch64=`, each with 64 lower-case hexadecimal digits (the SHA-256 of that Linux binary, unpacked). A lock file of any other form is unusable: a repeated line, a line too few, a sixth line (an empty one included), a NUL byte anywhere in the file, a file that is missing or cannot be read. A missing newline after the fifth line is accepted.

**The systems.** A release has a binary for macOS, and one for Linux on each of two processors. Which one is meant follows from what `uname -s` and `uname -m` print, in the hook and in the launcher alike: `Darwin` and any processor, the line `sha256`; `Linux` and `x86_64`, the line `linux-x86_64`; `Linux` and `aarch64` or `arm64`, the line `linux-aarch64`. These are all. WSL is Linux. Below, "the hash in the lock" and "the pinned SHA-256" are those of the line for the system.

**What this guards against.** A downloaded file that is not the release the lock names, or that was altered on the way; and a skill running a binary of another pin, a session of another plugin version that starts in the meantime included. It is no guard against a process that can already write in the user's home directory: such a process can change the skill itself.

**The hook.** The hook SHALL put the binary of the pinned release at `bin/propositions-<sha256>` under the plugin's data directory, the directory Claude Code names in `CLAUDE_PLUGIN_DATA`, where `<sha256>` is the hash in the lock, and write nowhere else. It SHALL remove from `bin` the partial files of downloads that began more than an hour ago, which a hook that was killed leaves behind. Each pin so has a path of its own: the hook SHALL NOT remove or replace the binary of another pin, which a session of another plugin version may be using. Binaries of earlier pins therefore stay in the data directory until the user removes them. It downloads over HTTPS from the release `propositions-cli-v<version>` of this repository, without reading the user's curl configuration, and asks curl to give up after 600 seconds, or when less than 1,000 bytes a second arrive for 60 seconds, and for a limit of 50 MB of download (a curl older than 8.4.0 does not hold the size limit for a response of unknown length; the time limit and the hash still apply). The hook's entry in `hooks.json` SHALL have `"async": true`, so that Claude Code runs it in the background and a slow download delays no session. Until the download is done the launcher answers that the tool is not installed. On macOS it downloads the asset with the name of the binary; on Linux the asset `<binary>-linux-<architecture>.gz`, which it unpacks, 200 MB at most. It SHALL install a downloaded file only when its SHA-256, after it was unpacked, is the one in the lock, and, on macOS, `codesign` also verifies it against Apple's Developer ID requirement for the team in the lock. Linux has no signature of this kind: there the SHA-256 is the whole check. It comes with the plugin, from the marketplace, and not with the download. The SHA-256 is computed with `shasum`, or with `sha256sum` where that is missing.

When a regular file that can be executed and has the pinned SHA-256 is already there, the hook SHALL do nothing and print nothing. When anything else is at that path (a file that was cut off or altered, a file that cannot be executed), the hook SHALL remove it before it downloads, so that a failed download or a failed check leaves nothing there. When it cannot remove what is there (a directory, for one), it SHALL say so and download nothing. When `curl` or `gzip` is missing, it SHALL say which, and download nothing.

The hook SHALL do nothing at all, whatever is at that path left as it is, in these cases, which are all of them: the system is none of those above; `CLAUDE_PLUGIN_DATA` is not set; the last component of `CLAUDE_PLUGIN_DATA` is neither `propositions` nor a name that starts with `propositions-` (a shell can carry the data directory of another plugin; this is a check of the name, which keeps the hook out of the directories it has been seen to inherit, and not a proof that the directory is this plugin's); the lock file is unusable; `bin` under the data directory is a symbolic link. In the last two cases it prints one line that says which; in the first three it prints nothing.

The hook SHALL always exit with 0 and SHALL print at most one line, a JSON object whose `hookSpecificOutput.additionalContext` is the message, because Claude Code passes on nothing else of a hook that runs in the background; the messages of the tools it runs are not shown: a session does not fail because the binary could not be fetched. It decides nothing about a ledger or an outline.

**The launcher.** `run-cli.sh <data directory> <subcommand> [arguments]` SHALL run `bin/propositions-<sha256>` under that data directory, the path of the pin in the lock, with the arguments it is given, each passed on as it came, and exit with what the binary exits with, only when all of these hold: the last component of the data directory is `propositions` or starts with `propositions-`; the lock file is usable, by the same rule as for the hook, the `team` line included; `bin` is not a symbolic link; the binary is a regular file, not a link, that can be executed; and its SHA-256 is the one in the lock. In every other case but the one of the next paragraph, a call without a subcommand included, it SHALL run nothing, print one line that starts with `propositions: NOT RUN (` and gives the reason, and exit with 3. The subcommands exit with 0, 1 or 2, so 3 means only that nothing ran. One case falls outside this: when the file is there with the pinned hash and the system still cannot start it, the shell's own message is printed and the status is the shell's, 126 or 127; the skill reports every status but 0 as not checked. The launcher compares the hash each time it is called: what a session finds at its start is not what a later call relies on.

**A build of the user's own.** The release has no binary for a system other than those above. So that the skills can work there, the launcher SHALL run `own/propositions` under the same data directory, when all of these hold: the data directory and the lock file are as above; nothing at all is at the path of the pin, a link that leads nowhere included, and neither `bin` nor `own` is a symbolic link; `own/propositions` is a regular file, not a link, that can be executed; and what it prints for `--version` is the version in the lock. Before each run it SHALL print one line on standard error that starts with `propositions: YOUR OWN BUILD of v`, names the version and the file, and says that the file has no pinned SHA-256; standard output and the exit status are those of the build. When something is at `own/propositions` and one of the last two does not hold, it SHALL run nothing and say so in the line `NOT RUN`. On a system for which the release has a binary, the line for a build of another version says that the tool is fetched after a session starts, and not that it has to be built again. The pinned binary always goes first, and a file at the path of the pin that has another hash is refused as before, whatever is under `own`: for a user who puts nothing there, nothing changes. No hook, skill or document of the plugin SHALL write under `own` by itself: `docs/skill-setup/scripts-and-paths.md` gives the lines that build the tool from this repository at the tag of the release and put it there, and the user decides to run them. A file there is not guarded against: who can write in the data directory can change the skill itself.

**The skill.** The skill for the mechanical gate (`/propositions:prop-validate`) SHALL run `propositions cite-order` after the ledger validator, through the launcher and in no other way. It names the launcher once, in a line that sets `CLI` to the launcher and the data directory, and every call of the tool begins with `"${CLI[@]}"`; the data directory is written as `${CLAUDE_PLUGIN_DATA}` in that line, which Claude Code replaces when it loads the skill (the Bash tool's environment does not hold this plugin's value). It writes the two paths as `--jsonl=` and `--tex=`, so that a path that starts with a hyphen is not read as an option. It SHALL report the citation direction as checked only when the command exits with 0, and as not checked for every other result. A warning from the command does not fail the operation. On a system or in a session in which the launcher runs nothing the citation direction is therefore not checked, and nothing else checks it. What a skill does when the launcher runs nothing, and what it tells the user to do, SHALL be written once, in `docs/skill-setup/scripts-and-paths.md` under "When the tool did not run", and every skill that calls the tool SHALL refer to it. The same skill SHALL run the format check of the outline files, `propositions outline check`, through the launcher and in no other way, with the ledger directory written after `--`, so that a directory whose name starts with a hyphen is not read as an option. It SHALL report the outline files as passing the format check only when that command exits with 0; when it exits with 1 it SHALL list the findings the command printed; for every other result it SHALL report the outline files as not checked.

Both scripts are tested under `/bin/bash` with stand-ins for `curl`, `codesign` and `uname`; nothing is downloaded in a test. The stand-in for `codesign` checks the arguments it is handed, the requirement character for character, and not a signature: that Apple's tool accepts the requirement and a release passes it is checked by hand when the lock is changed. No test starts two sessions at once: that sessions of two pins do not disturb each other rests on each pin having its own path. The lock file of the repository is tested for its form only: that it names a release that exists, and that release's hash, is checked by the maintainer when the lock is changed (`docs/RELEASE-FLOW.md`). Of the skill, a test checks that its text holds the line that names the launcher and each call through it once, and no path to the binary; what a model does with that text has no test.

#### Scenario: A session on macOS gets the pinned binary

- **WHEN** a session starts with the plugin enabled, on macOS, and no binary is in the plugin's data directory
- **THEN** the hook downloads the release the lock names and installs it only if its SHA-256 and its Developer ID signature are the ones the lock asks for

#### Scenario: A slow download delays no session

- **WHEN** a session starts and the download takes several minutes
- **THEN** the session goes on without waiting, a skill that calls the launcher before the end is told that the tool is not installed, and a download that fails is reported to Claude

#### Scenario: A binary of another version is never run

- **WHEN** no binary is at the path of the pin in the lock, or the file there has another hash, and a skill calls the launcher
- **THEN** the launcher runs nothing and exits with 3, and the skill reports the check as not run

#### Scenario: A session on Linux gets the pinned binary

- **WHEN** a session starts with the plugin enabled, on Linux with an x86-64 or ARM64 processor, WSL included, and no binary is in the plugin's data directory
- **THEN** the hook downloads the release the lock names for that processor, unpacks it, and installs it only if its SHA-256 is the one the lock has for it

#### Scenario: A system without a released binary

- **WHEN** a user of a system that the release has no binary for has built the tool at the tag of the release, has put it at `own/propositions` in the plugin's data directory, and a skill calls the launcher
- **THEN** the launcher runs the build, and its output begins with the line that says so

##### Example: when a build of the user's own runs

- **GIVEN** a lock file with version `9.9.9` and a data directory with the files of the row, where a build is a program that prints `9.9.9` for `--version`
- **WHEN** the launcher is called with a subcommand
- **THEN** this happens:

| At the path of the pin | At `own/propositions` | The launcher |
| --- | --- | --- |
| nothing | a build | runs the build, with the line `YOUR OWN BUILD` on standard error |
| the pinned binary | a build | runs the pinned binary, without the line |
| a file with another hash | a build | `NOT RUN`, exit 3 |
| a link that leads nowhere | a build | `NOT RUN`, exit 3 |
| nothing | a program that prints `9.9.8` | `NOT RUN`, exit 3, and the line names version 9.9.9 |
| nothing | a build that cannot be executed | `NOT RUN`, exit 3 |
| nothing | a link to a build | `NOT RUN`, exit 3 |
| nothing | a build, and `own` is a link to another directory | `NOT RUN`, exit 3 |

##### Example: the hook says what it needs

- **GIVEN** a system without `curl`, or without `gzip`
- **WHEN** the hook runs
- **THEN** it prints one line that names the missing program, and downloads and writes nothing

##### Example: the hook installs the binary that has the pinned hash and team

- **GIVEN** a lock file with version `9.9.9`, the SHA-256 of a stand-in file and a team, and stand-ins that serve that file and accept that team
- **WHEN** the hook runs with a data directory named `propositions-test`
- **THEN** it runs one download, from the release `propositions-cli-v9.9.9`, with the options named above, redirects followed and no other option, hands `codesign` the file it downloaded and the requirement for the team in the lock, the file is at `bin/propositions-<sha256>` under the data directory and can be executed, the hook prints the one line that it installed version 9.9.9, exits with 0, and leaves no other file in the data directory

##### Example: each system gets its own binary

- **GIVEN** a lock file whose line in the second column has the SHA-256 of the stand-in file, while the other lines have other hashes
- **WHEN** the hook runs on a system for which `uname` prints the words of the first column
- **THEN** it downloads the asset `propositions` with the ending of the third column, installs the stand-in file, hands it to `codesign` on macOS only, and the launcher runs it there; with the hash in another line instead, the hook installs nothing and names the pinned SHA-256

| `uname -s` and `uname -m` | The line of the lock | The ending of the asset |
| --- | --- | --- |
| `Darwin` `arm64` | `sha256` | (none) |
| `Darwin` `x86_64` | `sha256` | (none) |
| `Linux` `x86_64` | `linux-x86_64` | `-linux-x86_64.gz` |
| `Linux` `aarch64` | `linux-aarch64` | `-linux-aarch64.gz` |
| `Linux` `arm64` | `linux-aarch64` | `-linux-aarch64.gz` |

##### Example: a Linux download that is not good

- **GIVEN** the same lock file, a system that is Linux on x86-64, and a cut-off file at the pinned path
- **WHEN** the hook runs and the download is not compressed, or holds another file, or fails
- **THEN** nothing is at the pinned path, no other file is left in the data directory, and the one line says that the download could not be unpacked, does not have the pinned SHA-256, or could not be had

##### Example: the hook is silent when the pinned binary is already there

- **GIVEN** the same lock file, and the stand-in file already at the pinned path, executable
- **WHEN** the hook runs
- **THEN** it prints nothing, runs no download, and exits with 0

##### Example: the hook replaces what is not the pinned binary

- **GIVEN** the same lock file, and at the pinned path either a file with other content, or the stand-in file without permission to execute
- **WHEN** the hook runs
- **THEN** it downloads, and the stand-in file is at the pinned path and can be executed

##### Example: the hook leaves the binary of another pin alone

- **GIVEN** a lock file with another hash, a file at the path of the first pin, and a download that fails
- **WHEN** the hook runs
- **THEN** the file at the path of the first pin is as it was

##### Example: a failed check leaves no binary

- **GIVEN** the same lock file and a cut-off file at the pinned path
- **WHEN** the hook runs and one of these holds:

| What fails | The hook's line names |
| ---------- | --------------------- |
| the downloaded file has another SHA-256 | the pinned SHA-256 |
| the downloaded file is empty | the pinned SHA-256 |
| the signature is of another team | the Developer ID signature of the pinned team |
| `codesign` does not verify the signature | the Developer ID signature of the pinned team |
| the download fails | the download |

- **THEN** nothing is at the pinned path, no other file is left in the data directory, the hook prints one line, and exits with 0

##### Example: the hook does nothing outside its own data directory

- **GIVEN** the same lock file, and a cut-off file at the pinned path
- **WHEN** the hook runs on a system whose `uname` prints `FreeBSD` and `amd64`, or `Linux` and `riscv64`, or with a data directory called `codex-openai-codex` or `my-propositions`
- **THEN** it prints nothing, runs no download, leaves that file as it is, writes nothing, and exits with 0

##### Example: the hook writes through no link and into no directory

- **GIVEN** the same lock file, and `bin` under the data directory a symbolic link to another directory
- **WHEN** the hook runs
- **THEN** it says that the directory is a link, runs no download, and nothing is written in the directory the link names

##### Example: an unusable lock file fetches nothing

- **GIVEN** a lock file in which one thing is wrong:

| What is wrong | The hook's line names |
| ------------- | --------------------- |
| `version=1.0;rm` | `version` |
| `version=1.0` | `version` |
| `version=1..0` | `version` |
| `version=1.0.0.0` | `version` |
| `sha256=abc` | `sha256` |
| `sha256=` and 64 hexadecimal digits in upper case | `sha256` |
| no line after `team=` | `linux-x86_64` |
| `linux-x86_64=` and nothing after that line | `linux-aarch64` |
| the two Linux lines in the other order | `linux-x86_64` |
| `linux-x86_64=abc` | `linux-x86_64` |
| `linux-aarch64=` and 64 hexadecimal digits in upper case | `linux-aarch64` |
| `team=` and nothing | `team` |
| `team=short` | `team` |
| two `version=` lines | the form |
| a sixth line | the form |
| an empty sixth line | the form |
| a NUL byte after the fifth line | the form |
| a NUL byte inside the first line | the form |
| the `sha256=` line first | `version` |
| an empty file | `version` |
| no file | the form |
| a file that cannot be read (not tried when the tests run as root) | the form |

- **WHEN** the hook runs
- **THEN** it prints one line that says the lock has no usable part of that name, runs no download, installs nothing, and exits with 0

##### Example: the repository's lock file has the five fields

- **GIVEN** `plugins/propositions/hooks/cli.lock` of the repository
- **WHEN** it is read
- **THEN** it has exactly five lines, with or without a newline after the fifth: `version=` with three numbers, `sha256=` with 64 lower-case hexadecimal digits, `team=6W377FS7BS`, and `linux-x86_64=` and `linux-aarch64=` with 64 such digits each, and the three hashes differ

##### Example: the launcher runs the pinned binary with the arguments it is given

- **GIVEN** the lock file of the examples above and the stand-in file at the pinned path, executable, set to exit with 0, 1 or 2
- **WHEN** the launcher is called with the data directory and `cite-order --tex "a b.tex"`
- **THEN** the stand-in file gets exactly three arguments, the third `a b.tex`, and the launcher exits with what the file exits with

##### Example: the launcher runs nothing but the pinned binary

- **GIVEN** the same lock file
- **WHEN** the launcher is called with `cite-order` and the pinned path is one of these:

| At the pinned path | The launcher's line says |
| ------------------ | ------------------------ |
| nothing | the tool is not installed |
| an executable file with other content | the file does not have the pinned SHA-256 |
| the stand-in file without permission to execute | the tool is not installed |
| a directory | the tool is not installed |
| a link to the stand-in file, executable | the tool is not installed |
| the stand-in file, executable, in a `bin` that is a link | the tool is not installed |

- **THEN** the file at the pinned path is not started, the launcher prints one line that starts with `propositions: NOT RUN (`, and exits with 3

##### Example: the skill calls the binary only through the launcher

- **GIVEN** the text of the skill `/propositions:prop-validate`
- **WHEN** it is read
- **THEN** it holds, inside code fences (of backticks or tildes, indented or not), the line that sets `CLI` to `bash "$PLUGIN_ROOT/hooks/run-cli.sh" "${CLAUDE_PLUGIN_DATA}"` exactly once, and exactly once each of the nine calls of the requirement "One skill runs every validator" of the specification `skill-division`, the line `"${CLI[@]}" cite-order --jsonl="$JSONL" --tex="$TEX"` and the line `"${CLI[@]}" outline check -- "$LEDGER"` among them; no other line inside a code fence that names the launcher, `CLI`, `cite-order`, `propositions outline`, `CLAUDE_PLUGIN_DATA` or `bin/propositions` or that starts with `propositions`, and nowhere `.claude/plugins/data`; a text with a second call of any, with other spacing or by another path, is found by the same check

##### Example: the launcher runs nothing with an unusable lock

- **GIVEN** the stand-in file at the pinned path, executable, and a lock file that is unusable while its `sha256` line, where it has one, still names that file: each row of the table of unusable lock files above except the two with another `sha256` value
- **WHEN** the launcher is called with `cite-order`
- **THEN** nothing runs, the launcher prints one line that starts with `propositions: NOT RUN (` and names `cli.lock`, and exits with 3

##### Example: partial files of earlier downloads

- **GIVEN** in `bin` the partial file `.fetch.old123` of a download that began two hours ago, `.fetch.new123` of one that began five minutes ago, and the binary of another pin
- **WHEN** the hook runs
- **THEN** `.fetch.old123` is gone and the other two are as they were

### Requirement: The other plugins with a command have copies of the hook

The plugins `tschema-check` and `cite-check` SHALL each have in `hooks/` a `hooks.json` that is byte for byte that of the `propositions` plugin, and a `fetch-cli.sh` and a `run-cli.sh` that are those of the `propositions` plugin with four things changed and nothing else: the name of the plugin; the name of the binary, installed as `bin/<binary>-<sha256>`; the name of the asset that is downloaded from the release `propositions-cli-v<version>`; and the words of the comment that say what the script decides nothing about. What the requirement on the session-start hook says of the hook and the launcher holds for these copies with those names in place. A test SHALL compare the copies. The copy in the `flow` plugin, which runs the `propositions` binary, is stated in the specification `flow-skills`.

Each of the two plugins has a `cli.lock` of its own, which holds the SHA-256 of its own asset for each system. The lock of a plugin whose asset is in no release yet SHALL be the three lines `version=unreleased`, `sha256=` and `team=6W377FS7BS`. That is a form both scripts refuse: the hook makes no download and says in its one line that the lock has no usable version, and the launcher runs nothing and exits with 3. The version of the plugin SHALL NOT change while its lock is in this form.

#### Scenario: A session before the first release of the command

- **WHEN** a session starts with one of the two plugins enabled, and its lock waits for a release
- **THEN** nothing is downloaded, and the skill reports that the command is not installed and works without it

##### Example: the copies of the hook

- **GIVEN** `fetch-cli.sh` and `run-cli.sh` of the `propositions` plugin, with `propositions` replaced by `cite-check` everywhere but in `propositions-cli-v`, and `a ledger or an outline` by `a manuscript`
- **WHEN** they are compared with the scripts in `plugins/cite-check/hooks/`
- **THEN** they are the same, and the same holds for `tschema-check` with `a document`

##### Example: the copies fetch and run their own command

- **GIVEN** a lock that names version 9.9.9, and stand-ins for `curl` and `codesign`
- **WHEN** the hook of `cite-check` runs, and then its launcher with `--version`, each with the data directory `cite-check-test`
- **THEN** the hook downloads an address that ends in `/releases/download/propositions-cli-v9.9.9/cite-check`, installs it and says `cite-check: installed the command-line tool v9.9.9`; the launcher runs it with `--version`; and with the data directory `propositions-test` the launcher prints a line that begins `cite-check: NOT RUN (` and exits with 3

##### Example: a lock that waits for a release

- **GIVEN** the lock `version=unreleased`, `sha256=`, `team=6W377FS7BS`
- **WHEN** the hook of `tschema-check` runs, and then its launcher
- **THEN** the hook starts no download and says `tschema-check: cli.lock has no usable version; the command-line tool was not fetched`, and the launcher prints `tschema-check: NOT RUN (cli.lock is unusable)` and exits with 3

##### Example: the locks of the repository

- **GIVEN** `plugins/tschema-check/hooks/cli.lock` and `plugins/cite-check/hooks/cli.lock` of the repository
- **WHEN** each is read
- **THEN** it has the five fields of a usable lock with the team `6W377FS7BS`
