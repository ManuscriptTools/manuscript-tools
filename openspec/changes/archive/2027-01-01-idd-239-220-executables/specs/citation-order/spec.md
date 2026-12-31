## MODIFIED Requirements

### Requirement: The binary is published only by the maintainer

The repository SHALL hold a release script, `scripts/release-signed.sh`, that runs the package's tests, builds the binaries `propositions`, `tschema-check` and `cite-check`, signs each, submits each for notarization, and tags and publishes them, all three in one release with a file of the SHA-256 of each, only when each was built, reports the version of the package and has the notarization result `Accepted`. The release has the one tag `propositions-cli-v<version>` and each asset the name of its binary, so the address of `propositions` stays the one installed plugins use. It is not run by a skill or by this change: publishing signed binaries is the maintainer's action. No plugin directory SHALL hold a `bin/` directory: a plugin that has one is not installed by claude.ai or Cowork, and what the directory holds is put on the Bash tool's `PATH`. How a plugin obtains its binary is stated by the requirement on the session-start hook below and the one on its copies. The release script publishes binaries and changes no plugin: a plugin keeps the version its lock file names until a plugin release changes that file.

The script SHALL refuse, before it runs any other tool, a version that differs from the package's version. Signing, notarization and publishing themselves have no test: they act on the maintainer's signing identity and on a release, which no test can supply. These are tested, with stand-ins for the tools the script runs, and no other path of the script is: the refusal of a version that is not the package's, of a missing version, of a missing signing identity, of a working tree that is not clean, of a tag that names another commit, of a binary that was not built, that reports another version, or whose notarization is not accepted; and the order of the steps when all of these pass. The script builds with the dependency versions that `Package.resolved` names.

#### Scenario: No plugin ships an executable directory

- **WHEN** the plugin directories of the repository are listed
- **THEN** none of them holds a `bin/` directory

##### Example: no plugin ships an executable directory

- **GIVEN** the directories under `plugins/` of the repository
- **WHEN** each is looked into
- **THEN** none of them holds a `bin/` directory

##### Example: the release script refuses a version that is not the package's

- **GIVEN** the package at version `0.1.0`
- **WHEN** the release script runs with `VERSION=9.9.9`
- **THEN** it says that the version differs from `Sources/PropositionsKit/Version.swift`, exits with 1, and has run no other tool

##### Example: a notarization that is not accepted publishes nothing

- **GIVEN** stand-ins for the tools the release script runs, with a notarization that reports `Invalid`
- **WHEN** the release script runs
- **THEN** it ran the tests before the build and the build before the notarization, says that the notarization was not accepted, exits with 1, and made no tag, pushed nothing and created no release

##### Example: an accepted notarization is tagged and published

- **GIVEN** the same stand-ins, with a notarization that reports `Accepted`
- **WHEN** the release script runs
- **THEN** it runs the tests, then the notarization, then tags `propositions-cli-v<version>`, then creates the release, in that order
- **AND** each of the three binaries was signed, verified and submitted, and the release holds the six files `propositions`, `propositions.sha256`, `tschema-check`, `tschema-check.sha256`, `cite-check` and `cite-check.sha256`

##### Example: one of the three binaries is not good

- **GIVEN** the same stand-ins, where one of the three binaries is not built, or reports `0.0.1`, or gets the notarization result `Invalid`, and the other two are good
- **WHEN** the release script runs
- **THEN** it names that binary, exits with 1, and made no tag, pushed nothing and created no release

##### Example: the release script refuses a tree or a tag that is not the commit it builds

- **GIVEN** stand-ins for the tools the release script runs, with a working tree that has a change, or with the release tag already at another commit
- **WHEN** the release script runs
- **THEN** it says so, exits with 1, and has tested, built and published nothing

## ADDED Requirements

### Requirement: The other plugins with a command have copies of the hook

The plugins `tschema-check` and `cite-check` SHALL each have in `hooks/` a `hooks.json` that is byte for byte that of the `propositions` plugin, and a `fetch-cli.sh` and a `run-cli.sh` that are those of the `propositions` plugin with four things changed and nothing else: the name of the plugin; the name of the binary, installed as `bin/<binary>-<sha256>`; the name of the asset that is downloaded from the release `propositions-cli-v<version>`; and the words of the comment that say what the script decides nothing about. What the requirement on the session-start hook says of the hook and the launcher holds for these copies with those names in place. A test SHALL compare the copies. The copy in the `flow` plugin, which runs the `propositions` binary, is stated in the specification `flow-skills`.

Each of the two plugins has a `cli.lock` of its own, which holds the SHA-256 of its own asset. Until a release has that asset, the lock SHALL be the three lines `version=unreleased`, `sha256=` and `team=6W377FS7BS`. That is a form both scripts refuse: the hook makes no download and says in its one line that the lock has no usable version, and the launcher runs nothing and exits with 3. The version of the plugin SHALL NOT change while its lock is in this form.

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
- **THEN** it has the three fields of a usable lock with the team `6W377FS7BS`, or it waits for a release and the version of its plugin is still 0.1.1 for `tschema-check` and 0.0.0 for `cite-check`
