#!/data/data/com.termux/files/usr/bin/bash
# Install the pinned Bionic-native Bun build for Termux/aarch64.
# This changes only the Termux package prefix. It does not require root.
set -euo pipefail

RELEASE_TAG="v1.4.5-patched"
PACKAGE="bun_1.4.5-patched_aarch64.deb"
EXPECTED_SHA256="c97b4b43bae445cc6b30af5b9e0f371541639b73d491ea33e51989af4fb75f05"
URL="https://github.com/bd-loser/bun-termux/releases/download/${RELEASE_TAG}/${PACKAGE}"

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

[ -n "${PREFIX:-}" ] || fail "PREFIX is not set. Run this script inside Termux."
[ "${PREFIX}" = "/data/data/com.termux/files/usr" ] || fail "Unexpected PREFIX: ${PREFIX}"
[ "$(uname -m)" = "aarch64" ] || fail "This package is only for aarch64."
command -v curl >/dev/null 2>&1 || fail "curl is required."
command -v dpkg >/dev/null 2>&1 || fail "dpkg is required (install it with: pkg install dpkg)."
command -v sha256sum >/dev/null 2>&1 || fail "sha256sum is required."

if command -v bun >/dev/null 2>&1; then
  fail "Bun is already installed at $(command -v bun). Refusing to overwrite it."
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-$PREFIX/tmp}/freebuff-bun.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT
DEB_PATH="$TMP_DIR/$PACKAGE"

printf 'Downloading Bun %s for Termux/aarch64...\n' "$RELEASE_TAG"
curl --fail --location --silent --show-error "$URL" --output "$DEB_PATH"

printf '%s  %s\n' "$EXPECTED_SHA256" "$DEB_PATH" | sha256sum --check --status \
  || fail "SHA-256 verification failed. The package was not installed."

printf 'SHA-256 verified. Installing into the Termux prefix...\n'
dpkg -i "$DEB_PATH"

command -v bun >/dev/null 2>&1 || fail "Package installed, but bun is not on PATH."
printf 'Installed Bun: '
bun --version
