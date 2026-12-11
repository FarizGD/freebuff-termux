#!/data/data/com.termux/files/usr/bin/bash
# Build a standalone Android/Bionic Freebuff executable.
# Runs inside termux/termux-docker:aarch64 on a GitHub Actions ARM64 runner.
set -euo pipefail

WORKSPACE="${GITHUB_WORKSPACE:-/workspace}"
OUT_DIR="${OUT_DIR:-/out}"
BUILD_ROOT="$HOME/freebuff-termux-build"
BUN_VERSION="1.4.5-patched"
BUN_DEB="bun_1.4.5-patched_aarch64.deb"
BUN_SHA256="c97b4b43bae445cc6b30af5b9e0f371541639b73d491ea33e51989af4fb75f05"
BUN_URL="https://github.com/bd-loser/bun-termux/releases/download/v${BUN_VERSION}/${BUN_DEB}"

fail() {
  printf '[Freebuff build] ERROR: %s\n' "$*" >&2
  exit 1
}

[ -d "$WORKSPACE/cli" ] || fail "Repository checkout is missing at $WORKSPACE"
[ -d "$WORKSPACE/android-package/@opentui/core-android-arm64" ] || fail "Android renderer artifact is missing."
[ -w "$OUT_DIR" ] || fail "Output directory is not writable."
[ "${PREFIX:-}" = "/data/data/com.termux/files/usr" ] || fail "This build must run inside termux-docker."
[ "$(uname -m)" = "aarch64" ] || fail "Expected an AArch64 build container."

apt update -y
apt install -y curl dpkg git python

rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_ROOT"
cp -a "$WORKSPACE/." "$BUILD_ROOT/"
cd "$BUILD_ROOT"

printf '[Freebuff build] Installing pinned Bionic Bun %s...\n' "$BUN_VERSION"
TMP_DEB="$(mktemp)"
trap 'rm -f "$TMP_DEB"' EXIT
curl -fsSL --retry 3 "$BUN_URL" -o "$TMP_DEB"
printf '%s  %s\n' "$BUN_SHA256" "$TMP_DEB" | sha256sum --check --status \
  || fail "Bun package checksum mismatch."
dpkg -i "$TMP_DEB"
rm -f "$TMP_DEB"
trap - EXIT

[ "$(bun --version)" = "1.4.5" ] || fail "Unexpected Bun version: $(bun --version)"
bun -e 'if (process.platform !== "android" || process.arch !== "arm64") process.exit(1)'
printf '[Freebuff build] Bun runtime: %s (%s/%s)\n' "$(bun --version)" "$(bun -e 'process.stdout.write(process.platform)')" "$(bun -e 'process.stdout.write(process.arch)')"

printf '[Freebuff build] Installing CLI workspace dependencies...\n'
# Native install hooks are not needed for the CLI bundle. In particular, the
# root workspace's canvas package invokes node-gyp, which is unavailable in
# the Android/Bionic container and is not used by the Termux CLI runtime.
bun install --frozen-lockfile --ignore-scripts

printf '[Freebuff build] Installing Android OpenTUI native package...\n'
bash termux/install-renderer.sh "$BUILD_ROOT/android-package/@opentui/core-android-arm64"

printf '[Freebuff build] Generating bundled agent registry...\n'
cd "$BUILD_ROOT/cli"
bun run scripts/prebuild-agents.ts

printf '[Freebuff build] Compiling standalone Android executable...\n'
cd "$BUILD_ROOT"
mkdir -p "$OUT_DIR"
bun build --compile --minify cli/src/entry.ts --outfile "$OUT_DIR/freebuff"

[ -s "$OUT_DIR/freebuff" ] || fail "Compiler did not produce the executable."
chmod 0755 "$OUT_DIR/freebuff"

printf '[Freebuff build] Verifying executable architecture...\n'
python - "$OUT_DIR/freebuff" <<'PY'
import struct, sys
with open(sys.argv[1], "rb") as f:
    h = f.read(64)
assert h[:4] == b"\x7fELF", "output is not an ELF executable"
assert h[4] == 2, "output is not ELF64"
assert h[5] == 1, "output is not little-endian"
machine = struct.unpack_from("<H", h, 18)[0]
assert machine == 183, f"expected AArch64, got e_machine={machine}"
print("ELF64 / AArch64 verified")
PY

"$OUT_DIR/freebuff" --help >/dev/null
sha256sum "$OUT_DIR/freebuff"
ls -lh "$OUT_DIR/freebuff"
printf '[Freebuff build] Standalone binary build passed.\n'
