#!/bin/bash
# SessionStart hook of the tschema-check plugin: puts the `tschema-check` binary this plugin
# version is pinned to into the plugin's data directory, as bin/tschema-check-<sha256>. The skills
# call it through run-cli.sh, which checks the pin again each time it runs the binary. Binaries
# of other pins are left where they are: a session of another plugin version may be using one.
#
# A shell of the first kind the Swift rule allows (.claude/rules/swift-is-the-implementation-
# language.md, exception 1): it checks whether the binary is there, downloads it, and runs
# shasum and codesign on it. It decides nothing about a document.
#
# A downloaded file is installed only when it has the SHA-256 in cli.lock for this system, AND, on
# macOS, a valid Developer ID signature of the team in cli.lock. Linux has no such signature: there
# the SHA-256, which comes with the plugin and not with the download, is the whole check. This guards
# against a wrong or altered download. It is no guard against a process that can already write in the
# user's home.
#
# The hook runs in the background (`async` in hooks.json), so that a slow download delays no
# session: it gives up after ten minutes, or when less than 1 kB arrives in each second of a
# minute. Until it is done, run-cli.sh says that the tool is not installed.
#
# The hook always exits 0 and prints at most one line of JSON: a session never fails because of it.
set -u

HERE="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
LOCK="$HERE/cli.lock"
DATA="${CLAUDE_PLUGIN_DATA:-}"
REPO="ManuscriptTools/manuscript-tools"

[ -n "$DATA" ] || exit 0                       # not run by Claude Code as a plugin hook
# The data directory of this plugin is named after it (tschema-check-<marketplace>). A shell can
# carry another plugin's CLAUDE_PLUGIN_DATA; writing there would put a binary in that plugin's
# directory, so anything not named after this plugin is left alone.
case "$(basename "$DATA")" in tschema-check|tschema-check-*) ;; *) exit 0 ;; esac
# The release has one binary for macOS, and one for Linux on each of two processors.
case "$(uname -s) $(uname -m)" in
  "Darwin "*) SYSTEM=macos ;;
  "Linux x86_64") SYSTEM=linux-x86_64 ;;
  "Linux aarch64"|"Linux arm64") SYSTEM=linux-aarch64 ;;
  *) exit 0 ;;
esac

# The lock is exactly five lines, in this order: version=, sha256= (of the macOS binary), team=,
# linux-x86_64= and linux-aarch64= (the SHA-256 of those binaries, unpacked).
# A hook that runs in the background reaches Claude only as JSON; its plain text goes nowhere. No
# message here holds a character that JSON escapes.
say() { printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$1"; }
unusable() { say "tschema-check: cli.lock has no usable $1; the command-line tool was not fetched"; exit 0; }
L1=""; L2=""; L3=""; L4=""; L5=""; L6=""; MORE=""
# A file that cannot be opened, or that holds a NUL byte (which read would drop), is unusable.
[ -f "$LOCK" ] && [ "$(LC_ALL=C tr -d '\000' 2>/dev/null < "$LOCK" | wc -c)" -eq "$(wc -c 2>/dev/null < "$LOCK")" ] 2>/dev/null \
  || unusable "form (the file cannot be read, or holds a NUL byte)"
{ IFS= read -r L1; IFS= read -r L2; IFS= read -r L3; IFS= read -r L4; IFS= read -r L5; if IFS= read -r L6 || [ -n "$L6" ]; then MORE=1; fi; } 2>/dev/null < "$LOCK"
[ -z "$MORE" ] || unusable "form (five lines: version, sha256, team, linux-x86_64, linux-aarch64)"
[[ "$L1" =~ ^version=([0-9]+\.[0-9]+\.[0-9]+)$ ]] || unusable version
VERSION="${BASH_REMATCH[1]}"
[[ "$L2" =~ ^sha256=([0-9a-f]{64})$ ]] || unusable sha256
WANT="${BASH_REMATCH[1]}"
[[ "$L3" =~ ^team=([0-9A-Z]{10})$ ]] || unusable team
TEAM="${BASH_REMATCH[1]}"
[[ "$L4" =~ ^linux-x86_64=([0-9a-f]{64})$ ]] || unusable linux-x86_64
[ "$SYSTEM" != linux-x86_64 ] || WANT="${BASH_REMATCH[1]}"
[[ "$L5" =~ ^linux-aarch64=([0-9a-f]{64})$ ]] || unusable linux-aarch64
[ "$SYSTEM" != linux-aarch64 ] || WANT="${BASH_REMATCH[1]}"

BIN_DIR="$DATA/bin"
# The file name holds the pinned hash: each pin has a path of its own, which a session of another
# plugin version never writes to or removes.
BIN="$BIN_DIR/tschema-check-$WANT"
# Some Linux systems have only the second of the two.
sum() { { shasum -a 256 "$1" 2>/dev/null || sha256sum "$1" 2>/dev/null; } | cut -d' ' -f1; }

[ ! -L "$BIN_DIR" ] || { say "tschema-check: the directory for the command-line tool is a link; it was not fetched"; exit 0; }

# Already the pinned binary, and it can be run: nothing to do, and nothing to print.
if [ -f "$BIN" ] && [ ! -L "$BIN" ] && [ -x "$BIN" ] && [ "$(sum "$BIN")" = "$WANT" ]; then exit 0; fi

# Anything else at that path is not the pinned binary (a cut-off or altered file): remove it first.
if [ -e "$BIN" ] || [ -L "$BIN" ]; then
  rm -f "$BIN" 2>/dev/null || { say "tschema-check: cannot remove what is in the place of the command-line tool; the skills will not run it"; exit 0; }
fi

# A small Linux system can lack either of the two.
for NEEDED in curl gzip; do
  command -v "$NEEDED" >/dev/null || { say "tschema-check: $NEEDED is not installed, so the command-line tool was not fetched; install it and start a new session"; exit 0; }
done

mkdir -p "$BIN_DIR" 2>/dev/null || { say "tschema-check: cannot make the directory for the command-line tool; it was not fetched"; exit 0; }
# What a download left that was killed before it could clean up. A running one is at most ten minutes old.
find "$BIN_DIR" -maxdepth 1 -type f -name '.fetch.*' -mmin +60 -delete 2>/dev/null
TMP="$(mktemp "$BIN_DIR/.fetch.XXXXXX" 2>/dev/null)" || { say "tschema-check: cannot write the command-line tool; it was not fetched"; exit 0; }
trap 'rm -f "$TMP" "$TMP.gz" 2>/dev/null' EXIT

URL="https://github.com/$REPO/releases/download/propositions-cli-v$VERSION/tschema-check"
GET="$TMP"
[ "$SYSTEM" = macos ] || { URL="$URL-$SYSTEM.gz"; GET="$TMP.gz"; }
if ! curl -q -fsL --proto '=https' --connect-timeout 5 --speed-limit 1000 --speed-time 60 --max-time 600 --max-filesize 52428800 -o "$GET" "$URL" 2>/dev/null; then
  say "tschema-check: could not download the command-line tool v$VERSION; the checks that need it are reported as not run"
  exit 0
fi
# A download for Linux is compressed. No more than 200 MB is unpacked; the binary has about 60.
if [ "$GET" != "$TMP" ]; then
  gzip -dc "$GET" 2>/dev/null | head -c 200000000 > "$TMP" 2>/dev/null
  if [ "${PIPESTATUS[0]}" != 0 ]; then say "tschema-check: could not unpack the downloaded command-line tool; it was not installed"; exit 0; fi
  rm -f "$GET" 2>/dev/null
fi
if [ "$(sum "$TMP")" != "$WANT" ]; then
  say "tschema-check: the downloaded command-line tool does not have the pinned SHA-256; it was not installed"
  exit 0
fi
# Apple's Developer ID requirement, for the pinned team.
REQUIREMENT="anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$TEAM\""
if [ "$SYSTEM" = macos ] && ! codesign --verify --strict -R="$REQUIREMENT" "$TMP" 2>/dev/null; then
  say "tschema-check: the downloaded command-line tool has no valid Developer ID signature of the pinned team; it was not installed"
  exit 0
fi
if chmod 755 "$TMP" 2>/dev/null && mv -f "$TMP" "$BIN" 2>/dev/null; then
  trap - EXIT
  say "tschema-check: installed the command-line tool v$VERSION"
else
  say "tschema-check: could not install the command-line tool"
fi
exit 0
