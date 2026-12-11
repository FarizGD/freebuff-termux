#!/data/data/com.termux/files/usr/bin/bash
# Read-only diagnostics for the Freebuff Android/Termux port.
set -u

PASS=0
WARN=0
FAIL=0

ok() {
  printf '[OK]   %s\n' "$1"
  PASS=$((PASS + 1))
}

warn() {
  printf '[WARN] %s\n' "$1"
  WARN=$((WARN + 1))
}

fail() {
  printf '[FAIL] %s\n' "$1"
  FAIL=$((FAIL + 1))
}

printf 'Freebuff Termux environment check\n'
printf '%s\n' '================================='

if [ -n "${PREFIX:-}" ] && [ -d "$PREFIX" ]; then
  ok "Termux PREFIX: $PREFIX"
else
  fail 'Termux PREFIX is missing; run this script inside Termux.'
fi

ARCH="$(uname -m 2>/dev/null || printf unknown)"
if [ "$ARCH" = aarch64 ]; then
  ok "Architecture: $ARCH"
else
  fail "Architecture: $ARCH (initial Android target is aarch64)"
fi

if command -v getprop >/dev/null 2>&1; then
  API="$(getprop ro.build.version.sdk 2>/dev/null || true)"
  RELEASE="$(getprop ro.build.version.release 2>/dev/null || true)"
  [ -n "$API" ] && ok "Android API: $API (Android $RELEASE)" || warn 'Could not read Android API level.'
else
  warn 'getprop not found; Android version could not be confirmed.'
fi

for tool in pkg clang git curl tar; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool: $(command -v "$tool")"
  else
    warn "$tool is not installed."
  fi
done

if command -v bun >/dev/null 2>&1; then
  ok "Bun: $(bun --version 2>/dev/null || printf 'present, version check failed')"
else
  warn 'Bun is not installed. A Termux-compatible Bun runtime is part of the porting work.'
fi

if command -v node >/dev/null 2>&1; then
  ok "Node.js: $(node --version 2>/dev/null || printf present)"
else
  warn 'Node.js is not installed (useful for tooling and fallback diagnostics).'
fi

if [ -r /proc/meminfo ]; then
  TOTAL_KB="$(awk '/MemTotal:/ { print $2; exit }' /proc/meminfo)"
  if [ -n "$TOTAL_KB" ]; then
    TOTAL_MB=$((TOTAL_KB / 1024))
    ok "Visible memory: ${TOTAL_MB} MiB"
    [ "$TOTAL_MB" -lt 4096 ] && warn 'Less than 4 GiB visible RAM; keep builds and parallel jobs conservative.'
  fi
fi

if command -v df >/dev/null 2>&1; then
  TARGET="${HOME:-.}"
  AVAILABLE_KB="$(df -Pk "$TARGET" 2>/dev/null | awk 'NR == 2 { print $4 }')"
  if [ -n "$AVAILABLE_KB" ]; then
    AVAILABLE_MB=$((AVAILABLE_KB / 1024))
    ok "Available storage in $TARGET: ${AVAILABLE_MB} MiB"
    [ "$AVAILABLE_MB" -lt 2048 ] && warn 'Less than 2 GiB free; avoid building large native toolchains on-device.'
  else
    warn 'Could not determine available storage.'
  fi
fi

printf '\nSummary: %s passed, %s warning(s), %s failure(s).\n' "$PASS" "$WARN" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
