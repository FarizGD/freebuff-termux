#!/data/data/com.termux/files/usr/bin/bash
# Build Freebuff against the published AndroidTUI renderer inside real Bionic Termux.
set -euo pipefail

WORKSPACE="${GITHUB_WORKSPACE:-/workspace}"
OUT_DIR="${OUT_DIR:-/out}"
BUILD_ROOT="$HOME/freebuff-termux-build"
BUN_VERSION="1.4.5-patched"
BUN_DEB="bun_1.4.5-patched_aarch64.deb"
BUN_SHA256="c97b4b43bae445cc6b30af5b9e0f371541639b73d491ea33e51989af4fb75f05"
BUN_URL="https://github.com/bd-loser/bun-termux/releases/download/v${BUN_VERSION}/${BUN_DEB}"
ANDROIDTUI_VERSION="0.5.14"

# Freebuff validates its client environment even for --version/--help.
# CI-only placeholders satisfy the schema without requiring production secrets.
export NEXT_PUBLIC_CB_ENVIRONMENT="${NEXT_PUBLIC_CB_ENVIRONMENT:-prod}"
export NEXT_PUBLIC_CODEBUFF_APP_URL="${NEXT_PUBLIC_CODEBUFF_APP_URL:-https://www.codebuff.com}"
export NEXT_PUBLIC_FREEBUFF_APP_URL="${NEXT_PUBLIC_FREEBUFF_APP_URL:-https://freebuff.com}"
export NEXT_PUBLIC_SUPPORT_EMAIL="${NEXT_PUBLIC_SUPPORT_EMAIL:-support@freebuff.com}"
export NEXT_PUBLIC_POSTHOG_API_KEY="${NEXT_PUBLIC_POSTHOG_API_KEY:-ci-not-a-key}"
export NEXT_PUBLIC_POSTHOG_HOST_URL="${NEXT_PUBLIC_POSTHOG_HOST_URL:-https://us.i.posthog.com}"
export NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY="${NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY:-ci-not-a-key}"
export NEXT_PUBLIC_STRIPE_CUSTOMER_PORTAL="${NEXT_PUBLIC_STRIPE_CUSTOMER_PORTAL:-https://billing.stripe.com/p/login/test}"
export NEXT_PUBLIC_WEB_PORT="${NEXT_PUBLIC_WEB_PORT:-3000}"

fail() { printf '[Freebuff build] ERROR: %s\n' "$*" >&2; exit 1; }

[ -d "$WORKSPACE/cli" ] || fail "Repository checkout is missing at $WORKSPACE"
[ -f "$WORKSPACE/termux/apply-androidtui-config.mjs" ] || fail "AndroidTUI config script is missing."
[ -w "$OUT_DIR" ] || fail "Output directory is not writable."
[ "${PREFIX:-}" = "/data/data/com.termux/files/usr" ] || fail "This build must run inside termux-docker."
[ "$(uname -m)" = "aarch64" ] || fail "Expected an AArch64 build container."

apt update -y
apt install -y curl dpkg git python binutils nodejs

rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_ROOT"
cp -a "$WORKSPACE/." "$BUILD_ROOT/"
cd "$BUILD_ROOT"

printf '[Freebuff build] Installing pinned Bionic Bun %s...\n' "$BUN_VERSION"
TMP_DEB="$(mktemp)"
trap 'rm -f "$TMP_DEB"' EXIT
curl -fsSL --retry 3 "$BUN_URL" -o "$TMP_DEB"
printf '%s  %s\n' "$BUN_SHA256" "$TMP_DEB" | sha256sum --check --status || fail "Bun package checksum mismatch."
dpkg -i "$TMP_DEB"
rm -f "$TMP_DEB"
trap - EXIT
[ "$(bun --version)" = "1.4.5" ] || fail "Unexpected Bun version: $(bun --version)"
bun -e 'if (process.platform !== "android" || process.arch !== "arm64") process.exit(1)'
printf '[Freebuff build] Bun runtime: %s (android/arm64)\n' "$(bun --version)"

printf '[Freebuff build] Applying AndroidTUI dependency redirect...\n'
node termux/apply-androidtui-config.mjs "$BUILD_ROOT" "$ANDROIDTUI_VERSION"
node termux/apply-android-patches.mjs "$BUILD_ROOT"

printf '[Freebuff build] Installing workspace dependencies...\n'
# Re-resolve the lockfile because AndroidTUI is installed through npm aliases.
# Install hooks are skipped: canvas is not part of the CLI runtime graph.
bun install --ignore-scripts

CORE="$BUILD_ROOT/node_modules/@opentui/core/package.json"
REACT="$BUILD_ROOT/node_modules/@opentui/react/package.json"
NATIVE="$BUILD_ROOT/node_modules/@opentui/core-android-arm64/libopentui.so"
[ -f "$CORE" ] || fail "@opentui/core alias was not installed."
[ -f "$REACT" ] || fail "@opentui/react alias was not installed."
[ -s "$NATIVE" ] || fail "AndroidTUI ARM64 native renderer was not installed."

CORE_META="$(bun -e 'const p=JSON.parse(await Bun.file(process.argv[1]).text()); console.log(p.name+"@"+p.version)' "$CORE")"
REACT_META="$(bun -e 'const p=JSON.parse(await Bun.file(process.argv[1]).text()); console.log(p.name+"@"+p.version)' "$REACT")"
[ "$CORE_META" = "@androidtui/core@${ANDROIDTUI_VERSION}" ] || fail "Unexpected core package: $CORE_META"
[ "$REACT_META" = "@androidtui/react@${ANDROIDTUI_VERSION}" ] || fail "Unexpected react package: $REACT_META"
printf '[Freebuff build] Resolved %s and %s\n' "$CORE_META" "$REACT_META"

printf '[Freebuff build] Generating bundled agent registry...\n'
cd "$BUILD_ROOT/cli"
bun run scripts/prebuild-agents.ts

printf '[Freebuff build] Compiling standalone Bionic executable...\n'
cd "$BUILD_ROOT"
mkdir -p "$OUT_DIR"
# The patched Bun running in this container is Bionic. This target deliberately
# reuses that runtime as the compile base instead of downloading glibc Bun.
bun build --compile --minify --target=bun-linux-arm64 termux/entry.android.ts --outfile "$OUT_DIR/freebuff"

[ -s "$OUT_DIR/freebuff" ] || fail "Compiler did not produce the executable."
chmod 0755 "$OUT_DIR/freebuff"

printf '[Freebuff build] Verifying Bionic ELF...\n'
python - "$OUT_DIR/freebuff" <<'PY'
import struct, sys
p = sys.argv[1]
with open(p, "rb") as f:
    h = f.read(64)
assert h[:4] == b"\x7fELF", "output is not an ELF executable"
assert h[4] == 2, "output is not ELF64"
assert h[5] == 1, "output is not little-endian"
assert struct.unpack_from("<H", h, 18)[0] == 183, "output is not AArch64"
print("ELF64 / AArch64 verified")
PY
INTERP="$(readelf -lW "$OUT_DIR/freebuff" | awk '/Requesting program interpreter/{gsub(/[][]/, "", $NF); print $NF}')"
case "$INTERP" in
  /system/bin/linker64|/system/bin/linker) printf '[OK] Bionic interpreter: %s\n' "$INTERP" ;;
  *) fail "Expected Android Bionic interpreter, got: ${INTERP:-none}" ;;
esac

WASM="$(find "$BUILD_ROOT/node_modules" -path '*/web-tree-sitter/tree-sitter.wasm' -type f -print -quit)"
[ -n "$WASM" ] || fail "web-tree-sitter/tree-sitter.wasm was not found."
cp "$WASM" "$OUT_DIR/tree-sitter.wasm"
[ -s "$OUT_DIR/tree-sitter.wasm" ] || fail "Failed to stage tree-sitter.wasm beside the binary."

"$OUT_DIR/freebuff" --version
"$OUT_DIR/freebuff" --help >/dev/null
(cd "$OUT_DIR" && sha256sum freebuff tree-sitter.wasm > SHA256SUMS)
printf '[Freebuff build] Build passed.\n'
ls -lh "$OUT_DIR/freebuff" "$OUT_DIR/tree-sitter.wasm" "$OUT_DIR/SHA256SUMS"
