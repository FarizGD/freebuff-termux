# Freebuff on Termux

This directory contains the Android/Termux porting work.

## Target

- Termux on Android, initially `aarch64` / `arm64-v8a`
- Android's Bionic libc, not a glibc userspace
- Native terminal rendering in Termux
- No root, PRoot, desktop server, or emulator required
- Preserve Freebuff's existing agent runtime, authentication, API client, and CLI behavior

## Runtime bootstrap

The device check confirms Android 15 / API 35, ARM64, Clang, and about 18 GB of free storage. Bun is not installed yet.

For the first runtime test, this port pins the Bionic-native Bun 1.4.5 build from [bd-loser/bun-termux](https://github.com/bd-loser/bun-termux). The installer:

- accepts only the Termux aarch64 prefix;
- downloads the exact release package;
- verifies its SHA-256 before installation;
- installs through Termux's `dpkg`;
- refuses to overwrite an existing Bun installation.

Run it from a checkout of this repository:

```sh
bash termux/install-bun.sh
```

Or run the same script directly from GitHub:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/FarizGD/freebuff-termux/main/termux/install-bun.sh)
```

This installs Bun inside Termux only. It does not use root or modify Android system partitions. The upstream build documents Android/Bionic support, FFI, `bun install`, and native OpenTUI use. We still need to verify the exact Freebuff dependency graph and renderer compatibility before claiming the app works.

## Why a native renderer build is required

The current CLI uses Bun 1.3.14 and OpenTUI 0.3.4. The OpenTUI native renderer is a shared library, and the upstream Linux build cannot be assumed to load under Android's Bionic linker. Stock Bun also cannot be assumed to run correctly under Android's app seccomp policy.

The Android build therefore needs a compatible runtime and renderer together:

1. A Bun runtime built or patched for Android/Bionic.
2. An OpenTUI native renderer built for Android ARM64, with its JavaScript package API compatible with the version used by Freebuff.
3. A Freebuff CLI build that embeds or locates that Android renderer and keeps its runtime assets available.
4. An on-device smoke test covering startup, terminal input/output, native library loading, and a real agent request.

Useful implementation references:

- [guysoft/opencode-termux](https://github.com/guysoft/opencode-termux): Android Bun and OpenTUI build pipeline.
- [bd-loser/opencode-bionic](https://github.com/bd-loser/opencode-bionic): Bionic Bun, AndroidTUI packages, and standalone packaging.
- [bd-loser/opentui](https://github.com/bd-loser/opentui): Android-compatible OpenTUI implementation.
- [bd-loser/bun-termux](https://github.com/bd-loser/bun-termux): Android-compatible Bun runtime.

## Current compatibility status

This is porting infrastructure, not a claim that the full CLI already runs on Android.

The current Freebuff dependency is `@opentui/core@0.3.4` / `@opentui/react@0.3.4`. The referenced AndroidTUI packages are from a newer OpenTUI API generation. Do not replace the dependencies with a blind npm alias. First identify a compatible AndroidTUI revision or port the required native changes onto the matching upstream OpenTUI version, then run the CLI typecheck and renderer tests.

## Environment check

Run this from Termux:

```sh
bash termux/check-env.sh
```

The check is read-only. It does not install packages, change shell configuration, modify Android settings, or require root.

## Porting sequence

1. Validate the target device and available build tools.
2. Install and verify a pinned Bun-for-Termux runtime.
3. Match the Android renderer API to Freebuff's current OpenTUI API.
4. Add an Android-specific renderer/runtime build and packaging path.
5. Add smoke tests for native loading, TTY input, rendering, and agent execution.
6. Test on a real ARM64 Termux device before calling the port usable.
