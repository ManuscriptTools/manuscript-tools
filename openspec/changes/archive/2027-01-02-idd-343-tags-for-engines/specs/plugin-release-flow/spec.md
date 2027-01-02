## MODIFIED Requirements

### Requirement: Documented release procedure

The repository SHALL contain a release-flow document (docs/RELEASE-FLOW.md) describing the ordered procedure: version bump, manifest sync, the section of `CHANGELOG.md`, verification, tag, push, and the `claude plugin marketplace update` verification step for installed users. The same document SHALL describe the release of the command-line binaries, all in one release, as a separate procedure: the script that performs it, the version it is checked against, its own family of tags (`propositions-cli-v<X.Y.Z>`), the contract statement its release notes carry, and that it is run by the maintainer only.


The rules for the section of `CHANGELOG.md`, with the statement it carries, SHALL stand before the verification step that asks for the section and before the step that makes the tag. A release has one section, whatever number of plugins it changes. The document SHALL have the maintainer ask the remote for the tag after the push, and SHALL say what to do when a release was left without its contract statement (it is added in a new commit, and the tag goes there) or without its tag (it goes on the commit that changed the version), with the commands that name the commit, push the tag and ask the remote for it, and that a tag on the remote is never moved: when the statement was forgotten and the tag is already there, only the statement is added. It SHALL say when a tag of the form `<plugin>--v<X.Y.Z>` is needed: when a plugin writes a version range for its dependency, and when a plugin limits the version of Claude Code with `engines`, and that in the second case the last release before the limit needs the tag too. The manifest of every plugin SHALL name its author.

#### Scenario: Maintainer follows the documented flow

- **WHEN** a maintainer prepares a release
- **THEN** docs/RELEASE-FLOW.md provides the complete ordered checklist without requiring knowledge from outside this repository

#### Scenario: A plugin is to limit the version of Claude Code

- **WHEN** a maintainer adds `engines` to the `plugin.json` of a plugin
- **THEN** docs/RELEASE-FLOW.md says to tag the new release and the last one before it with `<plugin>--v<X.Y.Z>`

#### Scenario: Maintainer releases the binary

- **WHEN** a maintainer wants to publish the binaries `propositions`, `tschema-check` and `cite-check`
- **THEN** docs/RELEASE-FLOW.md names the script, the version file and the tag to use, and says how each plugin comes to its new binary, and what is filled in at the first release that has all three

##### Example: the release document names the binary's script, version file and tag

- **GIVEN** docs/RELEASE-FLOW.md
- **WHEN** its section on releasing the command-line binary is read
- **THEN** it names `scripts/release-signed.sh`, `Sources/PropositionsKit/Version.swift`, the tag form `propositions-cli-v<X.Y.Z>` and the statement `Pinned entry-point contract unchanged`
