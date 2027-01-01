#!/bin/bash
# Gets the `propositions` command-line tool and runs it with the arguments given. The entries of this
# directory call it; the CI of a manuscript repository calls the entries.
#
#   bash scripts/run-tool.sh <subcommand> [arguments...]
#
# A shell of the first kind the Swift rule allows (.claude/rules/swift-is-the-implementation-
# language.md, exception 1). The tool is the first of these:
#   1. the file that PROPOSITIONS_CLI names;
#   2. on macOS, the released binary that the plugin is pinned to, fetched and checked by the plugin's
#      own two scripts;
#   3. elsewhere, a build of this checkout, which needs a Swift toolchain. It takes some minutes the
#      first time; a workflow can keep `.build` in a cache.
# The exit code is that of the tool, 3 when the released binary could not be had, and 2 when nothing
# could be run.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)" || exit 2

if [ -n "${PROPOSITIONS_CLI:-}" ]; then exec "$PROPOSITIONS_CLI" "$@"; fi

if [ "$(uname -s)" = "Darwin" ]; then
  DATA="${XDG_CACHE_HOME:-$HOME/.cache}/manuscript-tools/propositions"
  mkdir -p "$DATA" || exit 2
  CLAUDE_PLUGIN_DATA="$DATA" bash "$ROOT/plugins/propositions/hooks/fetch-cli.sh" >&2
  exec bash "$ROOT/plugins/propositions/hooks/run-cli.sh" "$DATA" "$@"
fi

command -v swift >/dev/null || {
  echo "scripts/run-tool.sh: no released binary for this system and no Swift toolchain to build one: install Swift 6.2 or later (https://www.swift.org/install/), or name a built tool in PROPOSITIONS_CLI" >&2
  exit 2
}
swift build --package-path "$ROOT" -c release --product propositions >&2 || exit 2
exec "$ROOT/.build/release/propositions" "$@"
