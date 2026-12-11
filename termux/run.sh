#!/data/data/com.termux/files/usr/bin/bash
# Start the original Freebuff CLI with the Android-native OpenTUI renderer.
# This launcher only operates inside the checkout and Termux user space.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
START_DIR="$PWD"
PREFIX_EXPECTED="/data/data/com.termux/files/usr"

fail() {
  printf '[Freebuff/Termux] ERROR: %s\n' "$*" >&2
  exit 1
}

[ "${PREFIX:-}" = "$PREFIX_EXPECTED" ] || fail "Run this from Termux, not an Android shell or PRoot."
[ "$(uname -m)" = "aarch64" ] || fail "This port currently supports ARM64 only."
command -v bun >/dev/null 2>&1 || fail "Bun for Termux is missing. Install the pinned runtime first."

bun -e '
if (process.platform !== "android" || process.arch !== "arm64") {
  console.error("Expected Bun platform android/arm64, got", process.platform + "/" + process.arch)
  process.exit(1)
}
const ffi = require("bun:ffi")
if (typeof ffi.dlopen !== "function") {
  console.error("This Bun build does not expose bun:ffi dlopen")
  process.exit(1)
}
' || fail "The active Bun runtime is not the verified Android/Bionic build."

NODE_MODULES="$ROOT/node_modules"
if [ ! -f "$NODE_MODULES/@opentui/core/package.json" ] && [ -f "$ROOT/cli/node_modules/@opentui/core/package.json" ]; then
  NODE_MODULES="$ROOT/cli/node_modules"
fi
CORE="$NODE_MODULES/@opentui/core"
REACT="$NODE_MODULES/@opentui/react"
NATIVE="$NODE_MODULES/@opentui/core-android-arm64/libopentui.so"

[ -f "$CORE/package.json" ] || fail "CLI dependencies are missing. Install the repository's @codebuff/cli workspace dependencies first."
[ -f "$REACT/package.json" ] || fail "@opentui/react is missing. Install CLI workspace dependencies first."
[ -f "$NATIVE" ] || fail "Android renderer is missing. Install the opentui-0.3.4-android-arm64 Actions artifact with termux/install-renderer.sh."

CORE_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$CORE/package.json")"
REACT_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$REACT/package.json")"
[ "$CORE_VERSION" = "0.3.4" ] || fail "Expected @opentui/core 0.3.4, found $CORE_VERSION."
[ "$REACT_VERSION" = "0.3.4" ] || fail "Expected @opentui/react 0.3.4, found $REACT_VERSION."

bun "$ROOT/termux/patch-opentui-android.ts"

cd "$ROOT/cli"
printf '[Freebuff/Termux] Preparing bundled agents...\n'
bun run scripts/prebuild-agents.ts

# Keep the caller's project directory unless --cwd was explicitly supplied.
HAS_CWD=0
for arg in "$@"; do
  case "$arg" in
    --cwd|--cwd=*) HAS_CWD=1 ;;
  esac
done

printf '[Freebuff/Termux] Starting Freebuff on Android ARM64...\n'
if [ "$HAS_CWD" -eq 1 ]; then
  exec bun src/entry.ts "$@"
else
  exec bun src/entry.ts "$@" --cwd "$START_DIR"
fi
