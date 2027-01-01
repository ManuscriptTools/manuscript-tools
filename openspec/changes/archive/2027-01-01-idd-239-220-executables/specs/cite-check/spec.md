## ADDED Requirements

### Requirement: The skill runs the command of its own plugin

The skill `cite-check:cite-check` SHALL run the command `cite-check` through `hooks/run-cli.sh` of its plugin and in no other way; a `cite-check` on the `PATH` is not used. When the first call prints a line that begins `cite-check: NOT RUN`, or exits with a code other than 0, 1 and 2, the command is not installed. The skill SHALL then tell the author so, make the same checks by reading, and say in its report that no command made the list or checked the records. It SHALL NOT install the command itself.

#### Scenario: A system without the command

- **WHEN** the skill lists a manuscript and the launcher prints a line that begins `cite-check: NOT RUN`
- **THEN** the skill reads the manuscript, writes the records by hand, and its report says that no command checked them
