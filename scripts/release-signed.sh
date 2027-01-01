#!/bin/bash
# Builds, signs, notarizes and publishes the three executables of the Swift package in one
# release: `propositions`, `tschema-check` and `cite-check` (docs/RELEASE-FLOW.md, "Releasing the
# command-line binary"), for macOS and for Linux on x86-64 and ARM64. Nothing is tagged or published
# unless every macOS one was accepted and every Linux one ran in Linux. A shell of the first kind the
# Swift rule allows: it runs swift, codesign, notarytool, container, git and gh in order. It is run by
# the maintainer only: it publishes a file under their signing identity. Needs DEVELOPER_ID
# (certificate SHA-1), NOTARY_PROFILE (keychain profile) and LINUX_SWIFT, a version of Swift for which
# this Mac has both the toolchain of swift.org and the Static Linux SDK (`swiftly list` and
# `swift sdk list` name it). The toolchain of Xcode cannot build for Linux.
set -euo pipefail

VERSION="${VERSION:?VERSION is required (for example 0.1.0)}"
DEVELOPER_ID="${DEVELOPER_ID:?DEVELOPER_ID is required (certificate SHA-1)}"
NOTARY_PROFILE="${NOTARY_PROFILE:?NOTARY_PROFILE is required (keychain profile)}"
LINUX_SWIFT="${LINUX_SWIFT:?LINUX_SWIFT is required (a version that both swiftly list and swift sdk list name, for example 6.4.1)}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BINARIES=(propositions tschema-check cite-check)
LINUX_ARCHS=(x86_64 aarch64)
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

echo "[1/6] tests, then the universal release build"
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

echo "[2/6] the Linux builds (Swift ${LINUX_SWIFT}), each run once in Linux"
# Linked statically, the C library too, so one file runs on every distribution and in WSL. A scratch
# directory of its own: the build starts from nothing, and .build keeps what the macOS build made.
# Named in full: with the SDK of two versions installed, the triple alone names both.
LINUX_SDK=$(swiftly run swift sdk list "+${LINUX_SWIFT}" | sed -n "s/^\(swift-${LINUX_SWIFT}-RELEASE_static-linux-.*\)$/\1/p")
[ -n "${LINUX_SDK}" ] || { echo "there is no Static Linux SDK of Swift ${LINUX_SWIFT} on this Mac (swift sdk list)"; exit 1; }
LINUX_SCRATCH="$(mktemp -d)"
for ARCH in "${LINUX_ARCHS[@]}"; do
  LINUX_ARGS=(-c release --swift-sdk "${LINUX_SDK}" --triple "${ARCH}-swift-linux-musl" --scratch-path "${LINUX_SCRATCH}" --only-use-versions-from-resolved-file)
  swiftly run swift build "${LINUX_ARGS[@]}" "+${LINUX_SWIFT}"
  LINUX_BUILT="$(swiftly run swift build "${LINUX_ARGS[@]}" --show-bin-path "+${LINUX_SWIFT}")"
  mkdir "${OUT}/linux-${ARCH}"
  MACHINE=arm64; [ "${ARCH}" = aarch64 ] || MACHINE=amd64
  for BINARY in "${BINARIES[@]}"; do
    [ -f "${LINUX_BUILT}/${BINARY}" ] || { echo "the build for Linux ${ARCH} did not produce ${LINUX_BUILT}/${BINARY}"; exit 1; }
    # Without the debug information: about 60 MB in the place of 160.
    swiftly run llvm-objcopy --strip-all "${LINUX_BUILT}/${BINARY}" "${OUT}/linux-${ARCH}/${BINARY}" "+${LINUX_SWIFT}"
    # Read-only: nothing in the container can change what is published.
    GOT=$(container run --rm --arch "${MACHINE}" -v "${OUT}/linux-${ARCH}:/built:ro" docker.io/library/alpine:3 "/built/${BINARY}" --version) || true
    [ "${GOT}" = "${VERSION}" ] || { echo "in Linux ${ARCH}, ${BINARY} reports ${GOT:-nothing}, not ${VERSION}"; exit 1; }
  done
  # alpine has no time zone data. With a zone named, a command that writes the time has to end by itself: here
  # with 2, because there is no outline (issue 337).
  CODE=0
  container run --rm --arch "${MACHINE}" -e TZ=Asia/Taipei -v "${OUT}/linux-${ARCH}:/built:ro" docker.io/library/alpine:3 \
    /built/propositions outline approve /nothing --stage /nothing >/dev/null 2>&1 || CODE=$?
  [ "${CODE}" = 2 ] || { echo "in Linux ${ARCH}, propositions outline approve exits with ${CODE}, not 2"; exit 1; }
done

echo "[3/6] codesign (Developer ID, hardened runtime)"
for BINARY in "${BINARIES[@]}"; do
  codesign --force --options runtime --timestamp --sign "${DEVELOPER_ID}" "${OUT}/${BINARY}"
  codesign --verify --strict "${OUT}/${BINARY}"
done

echo "[4/6] notarize"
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

echo "[5/6] checksums and tag"
ASSETS=()
for BINARY in "${BINARIES[@]}"; do
  shasum -a 256 "${OUT}/${BINARY}" | awk '{print $1}' > "${OUT}/${BINARY}.sha256"
  ASSETS+=("${OUT}/${BINARY}" "${OUT}/${BINARY}.sha256")
done
# The SHA-256 is that of the file itself, as a plugin keeps it; the download is compressed.
for ARCH in "${LINUX_ARCHS[@]}"; do
  for BINARY in "${BINARIES[@]}"; do
    ASSET="${OUT}/${BINARY}-linux-${ARCH}"
    shasum -a 256 "${OUT}/linux-${ARCH}/${BINARY}" | awk '{print $1}' > "${ASSET}.sha256"
    gzip -9 -c "${OUT}/linux-${ARCH}/${BINARY}" > "${ASSET}.gz"
    ASSETS+=("${ASSET}.gz" "${ASSET}.sha256")
  done
done
# The build takes minutes: what was built has to be what the tag will name.
[ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "${BUILD_COMMIT}" ] || {
  echo "the working tree or its commit changed during the build; nothing was tagged or published"; exit 1; }
if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
  echo "  (the tag exists and names the build commit: checked above)"
else
  git tag "${TAG}" "${BUILD_COMMIT}"
fi
git push origin "${TAG}"

echo "[6/6] GitHub release"
gh release create "${TAG}" --title "propositions CLI v${VERSION}" \
  --notes "propositions CLI v${VERSION}: signed and notarized universal binaries for macOS (arm64 and x86_64), and static binaries for Linux (x86_64 and aarch64, compressed with gzip; each .sha256 is that of the unpacked file), of propositions, tschema-check and cite-check. Pinned entry-point contract unchanged: this release adds binaries and changes no root scripts/ path, report format or exit code." \
  "${ASSETS[@]}"

echo "released ${TAG}"
for BINARY in "${BINARIES[@]}"; do
  echo "  ${BINARY} sha256=$(cat "${OUT}/${BINARY}.sha256")"
  for ARCH in "${LINUX_ARCHS[@]}"; do echo "  ${BINARY}-linux-${ARCH} sha256=$(cat "${OUT}/${BINARY}-linux-${ARCH}.sha256")"; done
done
echo "A plugin keeps the version in its hooks/cli.lock: set version, sha256, linux-x86_64 and linux-aarch64 there, in a plugin release, to move it to this one."
