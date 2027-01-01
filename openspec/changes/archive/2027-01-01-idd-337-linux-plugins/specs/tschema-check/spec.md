## MODIFIED Requirements

### Requirement: The skill runs the command, and says when nothing was checked

The skill `tschema-check:tschema-check` SHALL run the command `tschema-check` through `hooks/run-cli.sh` of its plugin and in no other way. Exit codes 0 and 1 are results. Exit code 2 is a wrong argument or a file that cannot be read: nothing was checked, and the skill SHALL correct it and run again, or report that nothing was checked. When the launcher prints a line that begins `tschema-check: NOT RUN`, or the exit code is another than 0, 1 and 2, no program checked the records: the skill SHALL stop, give the reason, say what the user can do (on macOS, and on Linux with an x86-64 or ARM64 processor, a new session, which fetches the command; elsewhere a build of the user's own, specification `citation-order`), and SHALL NOT call the records checked or passed. There is no second program to fall back to; the Python validator that stood in for the command was deleted on 2027-01-01 (issue 328).

#### Scenario: A system without the command

- **WHEN** the skill checks its records on a system without a released binary and without a build of the user's own, or before the download is done
- **THEN** it says that the records were not checked, with the reason the launcher gave, and what to do

##### Example: the skill without the command

- **GIVEN** the text of the skill
- **WHEN** its command blocks are read
- **THEN** the only one that checks records is the call of `run-cli.sh` with `--records tschema.jsonl --document minutes.md`, and the plugin holds no Python file
