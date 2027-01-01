#!/bin/bash
# Builds, signs, notarizes and publishes the three executables of the Swift package in one
# release: `propositions`, `tschema-check` and `cite-check` (docs/RELEASE-FLOW.md, "Releasing the
# command-line binary"). Nothing is tagged or published unless every one was accepted. A shell of the first kind the Swift rule allows: it
# runs swift, codesign, notarytool, git and gh in order. It is run by the maintainer only: it
# publishes a file under their signing identity. Needs DEVELOPER_ID (certificate SHA-1) and
# NOTARY_PROFILE (keychain profile).
set -euo pipefail

VERSION="${VERSION:?VERSION is required (for example 0.1.0)}"
DEVELOPER_ID="${DEVELOPER_ID:?DEVELOPER_ID is required (certificate SHA-1)}"
NOTARY_PROFILE="${NOTARY_PROFILE:?NOTARY_PROFILE is required (keychain profile)}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BINARIES=(propositions tschema-check cite-check)
TAG="propositions-cli-v${VERSION}"

cd "${REPO_ROOT}"

SWIFT_VERSION=$(sed -n 's/.*public static let current = "\(.*\)".*/\1/p' Sources/PropositionsKit/Version.swift)
[ "${SWIFT_VERSION}" = "${VERSION}" ] || {
  echo "VERSION (${VERSION}) differs from Sources/PropositionsKit/Version.swift (${SWIFT_VERSION}); make them equal first"; exit 1; }

# The release must be built from the commit the tag names.
[ -z "$(git status --porcelain)" ] || { echo "the working tree is not clean:"; git status --short; exit 1; }
BUILD_COMMIT=$(git rev-parse HEAD)
git fetch -q --tags origin
if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
  [ "$(git rev-parse "${TAG}^{commit}")" = "${BUILD_COMMIT}" ] || {
    echo "tag ${TAG} exists and names another commit; choose a new version"; exit 1; }
fi

echo "[1/5] tests, then the universal release build"
# Dependencies are the versions Package.resolved names, and the build starts from nothing.
swift test --only-use-versions-from-resolved-file
BUILD_ARGS=(-c release --arch arm64 --arch x86_64 --only-use-versions-from-resolved-file)
BUILT="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
# Still there after the build means this build made it.
for BINARY in "${BINARIES[@]}"; do rm -f "${BUILT}/${BINARY}"; done
swift build "${BUILD_ARGS[@]}"
OUT="$(mktemp -d)"
for BINARY in "${BINARIES[@]}"; do
  [ -f "${BUILT}/${BINARY}" ] || { echo "the build did not produce ${BUILT}/${BINARY}"; exit 1; }
  GOT=$("${BUILT}/${BINARY}" --version)
  [ "${GOT}" = "${VERSION}" ] || { echo "the built ${BINARY} reports ${GOT}, not ${VERSION}"; exit 1; }
  cp "${BUILT}/${BINARY}" "${OUT}/${BINARY}"
done

echo "[2/5] codesign (Developer ID, hardened runtime)"
for BINARY in "${BINARIES[@]}"; do
  codesign --force --options runtime --timestamp --sign "${DEVELOPER_ID}" "${OUT}/${BINARY}"
  codesign --verify --strict "${OUT}/${BINARY}"
done

echo "[3/5] notarize"
for BINARY in "${BINARIES[@]}"; do
  ditto -c -k "${OUT}/${BINARY}" "${OUT}/${BINARY}-notarize.zip"
  # `--wait` returning says the submission finished, not that it was accepted: read the status.
  NOTARY_JSON=$(xcrun notarytool submit "${OUT}/${BINARY}-notarize.zip" \
    --keychain-profile "${NOTARY_PROFILE}" --wait --output-format json)
  NOTARY_STATUS=$(printf '%s' "${NOTARY_JSON}" | sed -n 's/.*"status"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
  [ "${NOTARY_STATUS}" = "Accepted" ] || {
    echo "the notarization of ${BINARY} was not accepted (status: ${NOTARY_STATUS:-unknown}); nothing was tagged or published"
    printf '%s\n' "${NOTARY_JSON}"; exit 1; }
done

echo "[4/5] checksums and tag"
ASSETS=()
for BINARY in "${BINARIES[@]}"; do
  shasum -a 256 "${OUT}/${BINARY}" | awk '{print $1}' > "${OUT}/${BINARY}.sha256"
  ASSETS+=("${OUT}/${BINARY}" "${OUT}/${BINARY}.sha256")
done
if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
  echo "  (the tag exists and names the build commit: checked above)"
else
  git tag "${TAG}" "${BUILD_COMMIT}"
fi
git push origin "${TAG}"

echo "[5/5] GitHub release"
gh release create "${TAG}" --title "propositions CLI v${VERSION}" \
  --notes "propositions CLI v${VERSION}: signed and notarized universal binaries (arm64 and x86_64) of propositions, tschema-check and cite-check. Pinned entry-point contract unchanged: this release adds binaries and changes no root scripts/ path, report format or exit code." \
  "${ASSETS[@]}"

echo "released ${TAG}"
for BINARY in "${BINARIES[@]}"; do echo "  ${BINARY} sha256=$(cat "${OUT}/${BINARY}.sha256")"; done
echo "A plugin keeps the version in its hooks/cli.lock: set version and sha256 there, in a plugin release, to move it to this one."
