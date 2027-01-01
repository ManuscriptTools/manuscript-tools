## MODIFIED Requirements

### Requirement: The binary is published only by the maintainer

The repository SHALL hold a release script, `scripts/release-signed.sh`, that runs the package's tests, builds the binaries `propositions`, `tschema-check` and `cite-check`, signs each, submits each for notarization, and tags and publishes them, all three in one release with a file of the SHA-256 of each, only when each was built, reports the version of the package and has the notarization result `Accepted`, and each Linux binary of the next paragraph was built and reported that version in Linux. The release has the one tag `propositions-cli-v<version>` and each asset the name of its binary, so the address of `propositions` stays the one installed plugins use. It is not run by a skill or by this change: publishing signed binaries is the maintainer's action. No plugin directory SHALL hold a `bin/` directory: a plugin that has one is not installed by claude.ai or Cowork, and what the directory holds is put on the Bash tool's `PATH`. How a plugin obtains its binary is stated by the requirement on the session-start hook below and the one on its copies. The release script publishes binaries and changes no plugin: a plugin keeps the version its lock file names until a plugin release changes that file.

**Linux.** The same release SHALL hold the three binaries for Linux on x86-64 and on ARM64, built from the same commit on the maintainer's Mac with the Static Linux SDK of swift.org, for the architectures `x86_64` and `aarch64`. They are linked statically, the C library included, so one file runs on every distribution and in WSL. The environment variable `LINUX_SWIFT` names the version of Swift, for which the Mac needs both the toolchain of swift.org and the SDK; the script stops without it, or when the SDK of that version is not there. The SDK is given by its full name, so one of another version is not taken. Each of the six is stripped of its debug information and then run once with `--version` in a Linux container of its architecture, before anything is signed; a binary that was not built, does not run or reports another version stops the script. The release holds each as `<binary>-linux-<architecture>.gz`, compressed with gzip, and `<binary>-linux-<architecture>.sha256`, which is the SHA-256 of the unpacked file, the value that a lock file keeps. They have no signature: Developer ID and notarization are for macOS, and whoever downloads one compares its SHA-256 with a value that came another way.

The script SHALL refuse, before it runs any other tool, a version that differs from the package's version. Signing, notarization and publishing themselves have no test: they act on the maintainer's signing identity and on a release, which no test can supply. These are tested, with stand-ins for the tools the script runs, and no other path of the script is: the refusal of a version that is not the package's, of a missing version, of a missing signing identity, of a missing version of Swift for Linux, of a version without its SDK, of a working tree that is not clean, of a tag that names another commit, of a binary that was not built, that reports another version, or whose notarization is not accepted, of a Linux binary that was not built or reports another version; and the order of the steps when all of these pass. The script builds with the dependency versions that `Package.resolved` names.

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
- **AND** each of the three binaries was signed, verified and submitted, and the release holds, for macOS, the six files `propositions`, `propositions.sha256`, `tschema-check`, `tschema-check.sha256`, `cite-check` and `cite-check.sha256`, where each binary is the one of its name and each `.sha256` holds the SHA-256 of its own binary
- **AND** each of the three was built for both Linux architectures with the version of Swift that `LINUX_SWIFT` names, ran in Linux on its own architecture before the tag was made, and is in the release as `<binary>-linux-<architecture>.gz` with a `.sha256` that holds the SHA-256 of the unpacked file

##### Example: one of the three binaries is not good

- **GIVEN** the same stand-ins, where one of the three binaries is not built, or is not built while one of an earlier build with the same version lies in the build directory, or reports `0.0.1`, or gets the notarization result `Invalid`, and the other two are good
- **WHEN** the release script runs
- **THEN** it names that binary, exits with 1, and made no tag, pushed nothing and created no release

##### Example: one of the Linux binaries is not good

- **GIVEN** the same stand-ins, where one of the three binaries is not built for one of the two Linux architectures, or reports `0.0.1` in Linux, and all others are good
- **WHEN** the release script runs
- **THEN** it names that binary and the architecture, exits with 1, and has submitted nothing for notarization, made no tag, pushed nothing and created no release

##### Example: the release script refuses a tree or a tag that is not the commit it builds

- **GIVEN** stand-ins for the tools the release script runs, with a working tree that has a change, or with the release tag already at another commit
- **WHEN** the release script runs
- **THEN** it says so, exits with 1, and has tested, built and published nothing
