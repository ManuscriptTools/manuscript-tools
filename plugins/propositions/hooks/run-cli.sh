#!/bin/bash
# Runs the `propositions` binary that this plugin version is pinned to. On a system for which no release
# has one, it runs the binary that the user built and put in place, and says so each time.
#
#   bash run-cli.sh <plugin data directory> <subcommand> [arguments...]
#
# A shell of the first kind the Swift rule allows (.claude/rules/swift-is-the-implementation-
# language.md, exception 1): it checks that the binary fetch-cli.sh installed for this pin
# (bin/propositions-<sha256>, a path no other pin uses) is there and has the SHA-256 in cli.lock,
# then runs it. It decides nothing about a ledger or an outline.
#
# When the pinned binary is not there, it prints one line that starts with
# "propositions: NOT RUN" and exits 3. The subcommands use 0, 1 and 2, so 3 always means that
# the check did not run. A skill reports such a check as not run, never as passed.
#
# The user's own build is `own/propositions` in the plugin's data directory. Nothing in the plugin writes
# there: the file is the user's choice. It runs only where nothing at all is at the pinned path, so
# the pinned binary always goes first and a file with a wrong hash is still refused; and only when it
# says that it has the version in cli.lock. Its hash is not checked, so a line on standard error that
# starts with "propositions: YOUR OWN BUILD" goes before each run.
#
# One case is outside this: the pinned file is there and has the pinned hash, and the system
# still cannot start it. Then the shell's own message is printed and the status is the shell's
# (126 or 127), which is none of 0 to 3. A skill reports every status but 0 as not checked.
set -u

not_run() { echo "propositions: NOT RUN ($1)"; exit 3; }

[ "$#" -ge 2 ] || not_run "usage: run-cli.sh <plugin data directory> <subcommand> [arguments...]"
DATA="$1"; shift

HERE="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
LOCK="$HERE/cli.lock"

# The skill writes the data directory as ${CLAUDE_PLUGIN_DATA}, which Claude Code replaces when
# it loads the skill. Where it was not replaced, the shell gives nothing, or the directory of
# another plugin: neither is this plugin's.
case "$(basename "$DATA")" in
  propositions|propositions-*) ;;
  *) not_run "the plugin's data directory is not known here" ;;
esac

L1=""; L2=""; L3=""; L4=""; L5=""; L6=""; MORE=""
[ -f "$LOCK" ] && [ "$(LC_ALL=C tr -d '\000' 2>/dev/null < "$LOCK" | wc -c)" -eq "$(wc -c 2>/dev/null < "$LOCK")" ] 2>/dev/null \
  || not_run "cli.lock is unusable"
{ IFS= read -r L1; IFS= read -r L2; IFS= read -r L3; IFS= read -r L4; IFS= read -r L5; if IFS= read -r L6 || [ -n "$L6" ]; then MORE=1; fi; } 2>/dev/null < "$LOCK"
[ -z "$MORE" ] || not_run "cli.lock is unusable"
[[ "$L1" =~ ^version=([0-9]+\.[0-9]+\.[0-9]+)$ ]] || not_run "cli.lock is unusable"
VERSION="${BASH_REMATCH[1]}"
[[ "$L2" =~ ^sha256=([0-9a-f]{64})$ ]] || not_run "cli.lock is unusable"
WANT="${BASH_REMATCH[1]}"
[[ "$L3" =~ ^team=([0-9A-Z]{10})$ ]] || not_run "cli.lock is unusable"
[[ "$L4" =~ ^linux-x86_64=([0-9a-f]{64})$ ]] || not_run "cli.lock is unusable"
X86_64="${BASH_REMATCH[1]}"
[[ "$L5" =~ ^linux-aarch64=([0-9a-f]{64})$ ]] || not_run "cli.lock is unusable"
# On a system without a released binary the name is one that no SHA-256 has, so nothing is ever there.
case "$(uname -s) $(uname -m)" in
  "Darwin "*) ;;
  "Linux x86_64") WANT="$X86_64" ;;
  "Linux aarch64"|"Linux arm64") WANT="${BASH_REMATCH[1]}" ;;
  *) WANT=of-no-release ;;
esac

BIN="$DATA/bin/propositions-$WANT"
OWN="$DATA/own/propositions"
if [ ! -L "$DATA/bin" ] && [ ! -e "$BIN" ] && [ ! -L "$BIN" ] && { [ -e "$OWN" ] || [ -L "$OWN" ]; }; then
  [ ! -L "$DATA/own" ] && [ -f "$OWN" ] && [ ! -L "$OWN" ] && [ -x "$OWN" ] \
    || not_run "$OWN is not a file of your own that can be run"
  if [ "$("$OWN" --version 2>/dev/null)" != "$VERSION" ]; then
    [ "$WANT" = of-no-release ] || not_run "the command-line tool v$VERSION is not installed yet; it is fetched in the background after a session starts; $OWN is of another version and is not used"
    not_run "$OWN is not the command-line tool v$VERSION, which this version of the plugin needs; build it again"
  fi
  echo "propositions: YOUR OWN BUILD of v$VERSION runs ($OWN); it has no pinned SHA-256" >&2
  exec "$OWN" "$@"
fi
[ ! -L "$DATA/bin" ] && [ -f "$BIN" ] && [ ! -L "$BIN" ] && [ -x "$BIN" ] \
  || not_run "the command-line tool v$VERSION is not installed; on macOS, and on Linux with an x86-64 or ARM64 processor, it is fetched in the background after a session starts; on any other system build it and put it at $OWN"
[ "$({ shasum -a 256 "$BIN" 2>/dev/null || sha256sum "$BIN" 2>/dev/null; } | cut -d' ' -f1)" = "$WANT" ] \
  || not_run "the file in the place of the command-line tool v$VERSION does not have the pinned SHA-256"

exec "$BIN" "$@"
