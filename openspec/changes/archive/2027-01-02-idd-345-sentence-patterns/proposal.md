# Proposal: a table decides the claim type of recurring sentence patterns

## Why

Six extractors who each took a part of one manuscript were unsure of 43 of 481 sentences, nearly all of a few patterns,
and sorted the same pattern differently (#345). What is done with a sentence later follows from its `claim_type`.

## What Changes

- `EXTRACTION-PROMPT.md` has a closed table of nine patterns with `claim_type`, `evidence_class`, `cites` and the reason.
- `prop-extract` uses it, and fills in the citations of results in other parts after the merge.
- The second reading of `prop-sync` and the walk of `prop-proofread` judge by the same table.
- The reading for `proofread:motivation` takes a `definition` inside a proof that the reader calls a step as supported.

## Impact

- Changed specifications: `proposition-extraction`, `obligation-readings`. No schema change and no change to ledgers that exist. The profile
  `default` has no evidence class for support outside the paper, so the table leaves the key out there.
