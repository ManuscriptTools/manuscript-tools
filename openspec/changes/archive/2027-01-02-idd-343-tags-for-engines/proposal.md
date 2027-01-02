# Proposal: the release document names the second use of the two-hyphen tags

## Why

`docs/RELEASE-FLOW.md` and its specification say that a tag `<plugin>--v<X.Y.Z>` is needed only for a version range of
another plugin. Claude Code also looks among these tags for an earlier release when `engines` shuts a user's version
out (#343).

## What Changes

- The document and the specification name both uses, and say that the last release before the limit needs the tag too.

## Impact

- Changed specification: `plugin-release-flow`. No plugin has `engines`, so no tag has to be made now.
