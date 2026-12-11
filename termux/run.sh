#!/data/data/com.termux/files/usr/bin/bash
# Start Freebuff with AndroidTUI in native Termux user space.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
START_DIR="$PWD"
PREFIX_EXPECTED="/data/data/com.termux/files/usr"
fail() { printf '[Freebuff/Termux] ERROR: %s\n' "$*" >&2; exit 1; }

[ "${PREFIX:-}" = "$PREFIX_EXPECTED" ] || fail "Run this from Termux, not an Android shell or PRoot."
[ "$(uname -m)" = "aarch64" ] || fail "This port currently supports ARM64 only."
command -v bun >/dev/null 2>&1 || fail "Install the pinned Bionic Bun runtime first."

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

printf '[Freebuff/Termux] Applying AndroidTUI configuration...\n'
node "$ROOT/termux/apply-androidtui-config.mjs" "$ROOT" 0.5.14
node "$ROOT/termux/apply-android-patches.mjs" "$ROOT"

printf '[Freebuff/Termux] Installing dependencies if needed...\n'
bun install --ignore-scripts

CORE="$ROOT/node_modules/@opentui/core/package.json"
REACT="$ROOT/node_modules/@opentui/react/package.json"
NATIVE="$ROOT/node_modules/@opentui/core-android-arm64/libopentui.so"
[ -f "$CORE" ] || fail "@androidtui/core is missing after bun install."
[ -f "$REACT" ] || fail "@androidtui/react is missing after bun install."
[ -s "$NATIVE" ] || fail "AndroidTUI ARM64 native renderer is missing."

CORE_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$CORE")"
REACT_VERSION="$(bun -e 'console.log(JSON.parse(await Bun.file(process.argv[1]).text()).version)' "$REACT")"
[ "$CORE_VERSION" = "0.5.14" ] || fail "Expected AndroidTUI core 0.5.14, found $CORE_VERSION."
[ "$REACT_VERSION" = "0.5.14" ] || fail "Expected AndroidTUI React 0.5.14, found $REACT_VERSION."

if ! command -v rg >/dev/null 2>&1; then
  printf '[Freebuff/Termux] WARNING: install ripgrep with: pkg install ripgrep\n' >&2
else
  export CODEBUFF_RG_PATH="$(command -v rg)"
fi

cd "$ROOT/cli"
printf '[Freebuff/Termux] Preparing bundled agents...\n'
bun run scripts/prebuild-agents.ts

for arg in "$@"; do
  case "$arg" in
    --cwd|--cwd=*) exec bun src/entry.ts "$@" ;;
  esac
done

printf '[Freebuff/Termux] Starting Freebuff with AndroidTUI...\n'
exec bun src/entry.ts "$@" --cwd "$START_DIR"
