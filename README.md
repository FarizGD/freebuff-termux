# Freebuff for Termux (Android ARM64)

Unofficial native Termux port of [Freebuff CLI](https://freebuff.com), using AndroidTUI for terminal rendering.

- Android ARM64 (aarch64) only.
- Runs directly in Termux, without root, PRoot, a desktop server, or an emulator.
- Releases include the standalone executable and Tree-sitter WASM runtime.

## Install or update

Run in Termux:

```bash
pkg install curl coreutils ripgrep
curl -fsSL https://raw.githubusercontent.com/FarizGD/freebuff-termux/main/termux/install.sh | bash
```

The installer downloads the latest stable GitHub release, verifies its SHA256 checksums, and installs `freebuff` plus `tree-sitter.wasm` into `$PREFIX/bin`. Run the same command again any time to update.

Requirements: Termux on Android ARM64, `curl`, `sha256sum`, and `ripgrep`.

Start Freebuff from the project directory you want it to work in:

```bash
cd ~/your-project
freebuff
```

If `freebuff` is not found after installation, reopen Termux or ensure `$PREFIX/bin` is on your PATH.

## Login/API host

The upstream Freebuff CLI deliberately uses two different production hosts:

- `https://freebuff.com` for the browser device-login flow (`NEXT_PUBLIC_FREEBUFF_APP_URL`).
- `https://www.codebuff.com` for authenticated SDK/API requests (`NEXT_PUBLIC_CODEBUFF_APP_URL`, which defaults through the SDK `WEBSITE_URL`). Use the `www` host: the apex `codebuff.com` redirects with a 301, which can drop the `Authorization` header on the cross-origin redirect and make a fresh sign-in fail with an invalid API key error.

The Android entry point preserves this split. The API base must **not** be changed to `freebuff.com`: the browser login page and authenticated API are served from different origins.

If the browser says login succeeded but the CLI still reports an invalid API key:

1. Re-run the installer to update to the latest build.
2. Start `freebuff` and complete a fresh login from the URL it opens.
3. Check that `https://freebuff.com` is reachable without captive portal interception, HTTPS filtering, or a VPN proxy.
4. If it persists, share the CLI error/log with bearer tokens, fingerprint hashes, and credentials files removed. Never share `~/.config/manicode/credentials.json`.

The installer never reads or uploads your credentials.

## Manual installation

Latest stable release: https://github.com/FarizGD/freebuff-termux/releases/latest

Download `freebuff`, `tree-sitter.wasm`, and `SHA256SUMS` into one directory, then:

```bash
sha256sum -c SHA256SUMS
install -Dm755 freebuff "$PREFIX/bin/freebuff"
install -Dm644 tree-sitter.wasm "$PREFIX/bin/tree-sitter.wasm"
```

## Build and releases

GitHub Actions builds the Android ARM64 binary inside the Bionic `termux/termux-docker:aarch64` environment. A release is published only after the build and smoke tests pass. Each successful non-PR build replaces the previous Android release and publishes a stable, non-prerelease release so the installer's `/releases/latest/download` URLs resolve correctly.

- [GitHub Actions](https://github.com/FarizGD/freebuff-termux/actions)
- [Latest release](https://github.com/FarizGD/freebuff-termux/releases/latest)

## Unofficial port

This is a community port, not an official Freebuff Android release. Freebuff is maintained by [CodebuffAI](https://github.com/CodebuffAI/freebuff).
