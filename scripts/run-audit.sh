#!/bin/sh
# run-audit.sh was retired on 2027-01-01. Use `propositions audit all` instead.
cat >&2 <<'END'
run-audit.sh was retired on 2027-01-01: use the propositions command-line tool instead.
  propositions audit all <manuscript directory> [--code-root <directory>]
The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:
  https://github.com/ManuscriptTools/manuscript-tools/releases
  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool
END
exit 2
