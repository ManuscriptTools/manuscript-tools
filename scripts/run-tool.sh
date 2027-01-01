#!/bin/bash
# Gets the `propositions` command-line tool and runs it with the arguments given. The entries of this
# directory call it; the CI of a manuscript repository calls the entries.
#
#   bash scripts/run-tool.sh <subcommand> [arguments...]
#
# A shell of the first kind the Swift rule allows (.claude/rules/swift-is-the-implementation-
# language.md, exception 1). The tool is the first of these:
#   1. the file that PROPOSITIONS_CLI names;
#   2. the tool in the plugin's data directory that PROPOSITIONS_PLUGIN_DATA names, which the plugin's
#      launcher checks and runs;
#   3. a `propositions` on the PATH, when it has the version the plugin is pinned to;
#   4. on macOS, and on Linux with an x86-64 or ARM64 processor, the released binary that the plugin is
#      pinned to, fetched and checked by the plugin's own two scripts; nothing is built there;
#   5. elsewhere, a build of this checkout, which needs a Swift toolchain. It takes some minutes the
#      first time; a workflow can keep `.build` in a cache.
# The exit code is that of the tool, 3 when the released binary could not be had, and 2 when nothing
# could be run.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)" || exit 2

if [ -n "${PROPOSITIONS_CLI:-}" ]; then
  [ -f "$PROPOSITIONS_CLI" ] && [ -x "$PROPOSITIONS_CLI" ] || {
    echo "scripts/run-tool.sh: PROPOSITIONS_CLI names no file that can be run: $PROPOSITIONS_CLI" >&2
    exit 2
  }
  exec "$PROPOSITIONS_CLI" "$@"
fi

if [ -n "${PROPOSITIONS_PLUGIN_DATA:-}" ]; then
  exec bash "$ROOT/plugins/propositions/hooks/run-cli.sh" "$PROPOSITIONS_PLUGIN_DATA" "$@"
fi

if FOUND="$(command -v propositions)"; then
  VERSION="$("$FOUND" --version 2>/dev/null)"
  if grep -qxF "version=$VERSION" "$ROOT/plugins/propositions/hooks/cli.lock"; then exec "$FOUND" "$@"; fi
  echo "scripts/run-tool.sh: $FOUND is not the version that plugins/propositions/hooks/cli.lock names, and is not used" >&2
fi

case "$(uname -s) $(uname -m)" in "Darwin "*|"Linux x86_64"|"Linux aarch64"|"Linux arm64") RELEASED=1 ;; *) RELEASED="" ;; esac
if [ -n "$RELEASED" ]; then
  CACHE="${XDG_CACHE_HOME:-${HOME:+$HOME/.cache}}"
  [ -n "$CACHE" ] || { echo "scripts/run-tool.sh: neither HOME nor XDG_CACHE_HOME is set, so there is no place for the tool; set one, or name the tool in PROPOSITIONS_CLI" >&2; exit 2; }
  DATA="$CACHE/manuscript-tools/propositions"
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
