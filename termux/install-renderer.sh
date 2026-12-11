#!/data/data/com.termux/files/usr/bin/bash
# Install the Freebuff Android OpenTUI package into the exact dependency
# directory resolved by the CLI, including Bun's isolated workspace layout.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="${1:-$ROOT/android-package/@opentui/core-android-arm64}"

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

[ -d "$SOURCE" ] || fail "Package directory not found: $SOURCE"
[ -f "$SOURCE/libopentui.so" ] || fail "libopentui.so is missing from $SOURCE"
[ -f "$SOURCE/package.json" ] || fail "package.json is missing from $SOURCE"
[ -f "$SOURCE/SHA256SUMS" ] || fail "SHA256SUMS is missing from $SOURCE"
command -v bun >/dev/null 2>&1 || fail "Bun is required."

PACKAGE_NAME="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).name)' "$SOURCE/package.json")"
PACKAGE_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$SOURCE/package.json")"
[ "$PACKAGE_NAME" = "@opentui/core-android-arm64" ] || fail "Unexpected package: $PACKAGE_NAME"
[ "$PACKAGE_VERSION" = "0.3.4" ] || fail "Unexpected renderer version: $PACKAGE_VERSION"

(cd "$SOURCE" && sha256sum --check SHA256SUMS) || fail "Renderer SHA-256 verification failed."
if command -v readelf >/dev/null 2>&1; then
  readelf -h "$SOURCE/libopentui.so" | grep -q 'Machine:.*AArch64' || fail "Renderer is not AArch64."
fi

bun "$ROOT/termux/patch-opentui-android.ts" "$SOURCE"
printf '[OK] Installed Android OpenTUI 0.3.4 renderer in the CLI dependency tree.\n'
