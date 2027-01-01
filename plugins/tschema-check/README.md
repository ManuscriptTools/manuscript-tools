# tschema-check

Source-fidelity review for a document written from source material — meeting minutes against a transcript, interview notes against a recording, a draft against the emails and statutes it cites. Migrated from `PsychQuant/truth-conditions` (#4).

- **Skill** (`skills/tschema-check/`): the method — the principle "stay semantically close to the original", three layers in fixed order (sentence truth conditions → relations → logic), the distortion taxonomies, and the reviewer's own invariant.
- **Validator** (the command `tschema-check`): checks a `tschema.jsonl` record file — statements really are in the checked document (T2/T3), quoted evidence really is in the external source file (T4), plus shape, vocabulary, cross-references and verification-failure phrases. Judging support stays with the reviewer.
- **Format** (`docs/SCHEMA.md`): record fields, vocabularies, T1–T7.

On macOS, and on Linux with an x86-64 or ARM64 processor, the plugin fetches the command in the background when a session starts (`hooks/fetch-cli.sh`): it downloads the release that `hooks/cli.lock` names into the plugin's data directory and installs it only when it has the SHA-256 in the lock and, on macOS, the signing team in the lock. The skill runs it through `hooks/run-cli.sh`. Where the command is not there, the records are not checked mechanically, and the skill says so in its report and says what to do: start a new session, or on another system build the command once (the skill has the lines).

It is the propositions core's R1 generalized: R1 checks that a ledger's text is in the manuscript it indexes; T4 checks that evidence is in a source outside the document. The validator is self-contained (installed plugins cannot import each other) and matches CJK text with NFKC and all whitespace removed.

## Install

Install, in one step on Claude Code 2.1.275 or later:

```
/plugin install tschema-check --marketplace ManuscriptTools/manuscript-tools
```
