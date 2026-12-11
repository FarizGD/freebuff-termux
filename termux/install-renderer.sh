#!/data/data/com.termux/files/usr/bin/bash
# Install the Freebuff Android OpenTUI package into this checkout only.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="${1:-$ROOT/android-package/@opentui/core-android-arm64}"
NODE_MODULES="$ROOT/node_modules"
if [ ! -f "$NODE_MODULES/@opentui/core/package.json" ] && [ -f "$ROOT/cli/node_modules/@opentui/core/package.json" ]; then
  NODE_MODULES="$ROOT/cli/node_modules"
fi
CORE_PACKAGE="$NODE_MODULES/@opentui/core"
DEST="$NODE_MODULES/@opentui/core-android-arm64"

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

[ -d "$SOURCE" ] || fail "Package directory not found: $SOURCE"
[ -f "$SOURCE/libopentui.so" ] || fail "libopentui.so is missing from $SOURCE"
[ -f "$SOURCE/package.json" ] || fail "package.json is missing from $SOURCE"
[ -f "$SOURCE/SHA256SUMS" ] || fail "SHA256SUMS is missing from $SOURCE"
[ -f "$CORE_PACKAGE/package.json" ] || fail "Run bun install from the Freebuff repository first."
command -v bun >/dev/null 2>&1 || fail "Bun is required."

CORE_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$CORE_PACKAGE/package.json")"
[ "$CORE_VERSION" = "0.3.4" ] || fail "Expected @opentui/core 0.3.4, found $CORE_VERSION"

PACKAGE_NAME="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).name)' "$SOURCE/package.json")"
PACKAGE_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$SOURCE/package.json")"
[ "$PACKAGE_NAME" = "@opentui/core-android-arm64" ] || fail "Unexpected package: $PACKAGE_NAME"
[ "$PACKAGE_VERSION" = "0.3.4" ] || fail "Unexpected renderer version: $PACKAGE_VERSION"

(cd "$SOURCE" && sha256sum --check SHA256SUMS) || fail "Renderer SHA-256 verification failed."
if command -v readelf >/dev/null 2>&1; then
  readelf -h "$SOURCE/libopentui.so" | grep -q 'Machine:.*AArch64' || fail "Renderer is not AArch64."
fi

mkdir -p "$DEST"
cp -a "$SOURCE/." "$DEST/"
bun "$ROOT/termux/patch-opentui-android.ts"

printf '[OK] Installed Android OpenTUI 0.3.4 renderer in this Freebuff checkout.\n'
