# When the command-line tool did not run

A call that prints a line that begins `flow: NOT RUN` and exits 3 did nothing. Tell the author the reason
on the line, and what to do:

- **On macOS, and on Linux with an x86-64 or ARM64 processor, start a new session.** The plugin fetches the tool in the background when a session starts,
  so ask again a minute later. When it cannot be fetched, a message at the start of the session says why
  (no network, for one).
- **On another system, build the tool once.** The release has no binary for it. It is built from the tag of the
  release, with git and a Swift toolchain of version 6.2 or later (<https://www.swift.org/install/>). The
  line gives the version, and the path, which ends in `own/propositions`:

  ```bash
  VERSION='<the version on the line, without the v>'
  OWN='<the path on the line>'
  DIR=$(mktemp -d) &&
  git clone --depth 1 --branch "propositions-cli-v$VERSION" https://github.com/ManuscriptTools/manuscript-tools.git "$DIR/manuscript-tools" &&
  swift build --package-path "$DIR/manuscript-tools" -c release --product propositions &&
  mkdir -p "$(dirname "$OWN")" &&
  cp "$DIR/manuscript-tools/.build/release/propositions" "$OWN"
  ```

- **On Windows, use WSL**, which is Linux, so the plugin fetches the tool there too. The package is not built on Windows itself.

Whether to build is the author's choice: run these lines only when the author asks for it. Nothing in the
plugin writes to `own/`. The launcher runs that file only where the pinned binary is not there, and only
when it has the version that the plugin needs. Its SHA-256 is not pinned, so each run prints a line that
begins `flow: YOUR OWN BUILD` on standard error: say once in the report that the results come from it.
The `propositions` plugin has a data directory of its own, so it needs its own copy of the file. After an
update that needs another version the line says so: run the same lines again. They clone the release into a
new temporary directory, never into the repository of the article.
