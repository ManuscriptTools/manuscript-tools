# Proposal: a comment that ends a file without a line end is a comment

## Why

A comment in the last line of a file that has no line end counted as text. R1 of the ledger validator passed for a
proposition whose words stand in that comment only, and `propositions locations` placed it there (#342). The maintainer
decided on 2027-01-02 to correct only what a user meets, and to leave the recorded answers of the Python scripts as
they are.

## What Changes

- R1 and R13 of `propositions validate ledger`, and `propositions locations`, read such a comment as one.
- A proposition whose own text holds a comment without a line end is looked for with the comment in the file, as before.

## Impact

- Changed specifications: `ledger-validation`, `location-refresh`. The normalization, the coverage check and
  `revise relocate` do not change, and no recorded answer does. Installed plugins get it with the next release of the
  command-line tools.
