#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

REPO="FarizGD/freebuff-termux"
BASE="https://github.com/${REPO}/releases/latest/download"
DEST="${INSTALL_DIR:-${PREFIX:-$HOME/.local}/bin}"

fail() {
  printf '[freebuff] ERROR: %s\n' "$*" >&2
  exit 1
}

human_bytes() {
  awk -v b="$1" 'BEGIN {
    if (b >= 1073741824) printf "%.2f GB", b / 1073741824;
    else if (b >= 1048576) printf "%.1f MB", b / 1048576;
    else if (b >= 1024) printf "%.1f KB", b / 1024;
    else printf "%d B", b;
  }'
}

now_seconds() {
  local t=""
  if [ -n "${EPOCHREALTIME:-}" ]; then
    t="${EPOCHREALTIME/,/.}"
  else
    t="$(date +%s.%N 2>/dev/null || true)"
  fi
  case "$t" in
    ''|*[!0-9.]*) t="$(date +%s 2>/dev/null || printf 0)" ;;
  esac
  printf '%s\n' "$t"
}

progress_line() {
  awk -v s="$1" -v t="$2" -v st="$3" -v nw="$4" '
    function hb(b) {
      if (b >= 1073741824) return sprintf("%.2f GB", b / 1073741824)
      if (b >= 1048576) return sprintf("%.1f MB", b / 1048576)
      if (b >= 1024) return sprintf("%.1f KB", b / 1024)
      return sprintf("%d B", b)
    }
    function tm(v) {
      if (v < 0 || v != v || v > 359999) return "--:--"
      v = int(v + 0.5)
      return sprintf("%02d:%02d", int(v / 60), v % 60)
    }
    BEGIN {
      el = nw - st
      if (el < 0.25) el = 0.25
      sp = s / el
      if (t > 0) {
        pct = 100 * s / t
        if (pct > 100) pct = 100
        fill = int(pct / 5)
        bar = ""
        for (i = 0; i < 20; i++) bar = bar (i < fill ? "#" : "-")
        eta = (sp > 0) ? (t - s) / sp : -1
        printf "%3d%% [%s] %s / %s %s/s ETA %s", int(pct), bar, hb(s), hb(t), hb(sp), tm(eta)
      } else {
        printf "%s %s/s", hb(s), hb(sp)
      }
    }'
}

download() {
  local file="$1"
  local url="${BASE}/${file}"
  local dest="$tmp/${file}"
  local head total=0 start now size pid rc=0 line

  head="$(curl -fsIL --retry 3 "$url" 2>/dev/null | tr -d '\r' |
    awk 'tolower($1) == "content-length:" { v = $2 } END { print v + 0 }')" || head=0
  case "$head" in
    ''|*[!0-9]*) total=0 ;;
    *) total="$head" ;;
  esac

  printf '[freebuff] Downloading %s' "$file"
  if [ "$total" -gt 0 ]; then
    printf ' (%s)' "$(human_bytes "$total")"
  fi
  printf '\n'

  curl -fLsS --retry 3 "$url" -o "$dest" 2>"$tmp/curl.err" &
  pid=$!
  start="$(now_seconds)"

  if [ -t 1 ]; then
    while kill -0 "$pid" 2>/dev/null; do
      sleep 0.25
      size="$(stat -c %s "$dest" 2>/dev/null || printf 0)"
      now="$(now_seconds)"
      line="$(progress_line "$size" "$total" "$start" "$now")"
      printf '\r\033[K%s' "$line"
    done
  fi

  set +e
  wait "$pid"
  rc=$?
  set -e

  size="$(stat -c %s "$dest" 2>/dev/null || printf 0)"
  now="$(now_seconds)"
  line="$(progress_line "$size" "$total" "$start" "$now")"
  if [ -t 1 ]; then
    printf '\r\033[K%s\n' "$line"
  else
    printf '[freebuff] %s\n' "$line"
  fi

  if [ "$rc" -ne 0 ]; then
    cat "$tmp/curl.err" >&2 2>/dev/null || true
    fail "Could not download $file from the latest stable release."
  fi
}

[ "$(uname -m)" = aarch64 ] || fail "Android ARM64 (aarch64) is required."
[ -n "${PREFIX:-}" ] || fail "Run this installer inside Termux."
command -v curl >/dev/null 2>&1 || fail "Install curl first: pkg install curl"
command -v sha256sum >/dev/null 2>&1 || fail "Install coreutils first: pkg install coreutils"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for file in freebuff tree-sitter.wasm SHA256SUMS; do
  download "$file"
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
