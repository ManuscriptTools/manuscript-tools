# tschema-check

Source-fidelity review for a document written from source material — meeting minutes against a transcript, interview notes against a recording, a draft against the emails and statutes it cites. Migrated from `PsychQuant/truth-conditions` (#4).

- **Skill** (`skills/tschema-check/`): the method — the principle "stay semantically close to the original", three layers in fixed order (sentence truth conditions → relations → logic), the distortion taxonomies, and the reviewer's own invariant.
- **Validator** (the command `tschema-check`, and `scripts/validate-tschema.py`): checks a `tschema.jsonl` record file — statements really are in the checked document (T2/T3), quoted evidence really is in the external source file (T4), plus shape, vocabulary, cross-references and verification-failure phrases. Judging support stays with the reviewer.
- **Format** (`docs/SCHEMA.md`): record fields, vocabularies, T1–T7.

The validator is there twice, and both print the same, with the differences that the specification `tschema-check` lists (`openspec/specs/tschema-check/spec.md` in the repository; the list is closed). On macOS the plugin fetches the command `tschema-check` in the background when a session starts (`hooks/fetch-cli.sh`): it downloads the release that `hooks/cli.lock` names into the plugin's data directory and installs it only when it has the SHA-256 and the signing team in the lock. The skill runs it through `hooks/run-cli.sh`. Where the command is not there (on Linux and Windows, or while the download is not done), the skill runs the Python version, which needs Python 3.10 or later, and says so in its report. The command is in no release yet: until it is, `hooks/cli.lock` says `version=unreleased`, the hook downloads nothing and says so in one line, and the Python version runs everywhere.

It is the propositions core's R1 generalized: R1 checks that a ledger's text is in the manuscript it indexes; T4 checks that evidence is in a source outside the document. The validator is self-contained (installed plugins cannot import each other) and matches CJK text with NFKC and all whitespace removed.

## Install

Install, in one step on Claude Code 2.1.275 or later:

```
/plugin install tschema-check --marketplace ManuscriptTools/manuscript-tools
```
