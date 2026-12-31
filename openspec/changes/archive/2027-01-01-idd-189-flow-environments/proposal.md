# Proposal: a command that compares the environments of a manuscript with those of its flow

## Why

`flow:flow-write` lists every theorem-like environment, proof, algorithm, figure and table of a manuscript beside what
the flow holds of it, and compares the bodies byte for byte by reading. On one long article 35 of 43 bodies had
changed when the text was written, and a reader found seven of the changes; a comparison by a command finds each (#189).

## What Changes

- `propositions flow environments <directory> --tex <main file> [--before <main file>]` pairs the environments of the
  two sides, compares their bodies and prints one line for each. It writes nothing.

## Choices

- A pair is made by a label, by the statement a proof is of, by a title or by an equal body, and by nothing else. An
  environment that is left is listed as standing on one side only: a pair that is guessed would show two unlike bodies
  as a change the author made.
- The title and the label are not part of the body: a position gives them in its bracket.
- Bodies that differ in white space only have a line of their own, since the format asks for the body byte for byte
  and such a difference changes nothing that is printed, but for an empty line.
- The command does not say what is done with an environment (kept, moved, reworded): that is the author's decision.
- `--before` compares the definitions of macros, since a body that has not changed can state something else.

## Impact

- New specification `flow-environments`. Affected code: `FlowEnvironments.swift`, `CLI.swift`, `TheoremEnvironments.swift`.
- No skill calls the command yet: it comes with the next binary, and `flow:flow-write` uses it after that.
