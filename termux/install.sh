#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

REPO="FarizGD/freebuff-termux"
BASE="https://github.com/${REPO}/releases/latest/download"
DEST="${INSTALL_DIR:-${PREFIX:-$HOME/.local}/bin}"

fail() {
  printf '[freebuff] ERROR: %s\n' "$*" >&2
  exit 1
}

[ "$(uname -m)" = aarch64 ] || fail "Android ARM64 (aarch64) is required."
[ -n "${PREFIX:-}" ] || fail "Run this installer inside Termux."
command -v curl >/dev/null 2>&1 || fail "Install curl first: pkg install curl"
command -v sha256sum >/dev/null 2>&1 || fail "Install coreutils first: pkg install coreutils"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for file in freebuff tree-sitter.wasm SHA256SUMS; do
  printf '[freebuff] Downloading %s...\n' "$file"
  curl -fLsS --retry 3 "${BASE}/${file}" -o "$tmp/$file" ||
    fail "Could not download $file from the latest stable release."
done

(cd "$tmp" && sha256sum --check SHA256SUMS) ||
  fail "Checksum verification failed. Nothing was installed."

mkdir -p "$DEST"
[ -w "$DEST" ] || fail "Cannot write to $DEST"

install -m 0755 "$tmp/freebuff" "$DEST/freebuff"
install -m 0644 "$tmp/tree-sitter.wasm" "$DEST/tree-sitter.wasm"

printf '[freebuff] Installed in %s\n' "$DEST"
case ":$PATH:" in
  *":$DEST:"*) ;;
  *) printf 'Add to PATH: export PATH="%s:$PATH"\n' "$DEST" ;;
esac

"$DEST/freebuff" --version
printf '[freebuff] Done. Run: freebuff\n'
