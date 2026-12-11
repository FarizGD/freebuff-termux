# Freebuff on Termux

This directory contains the Android/Termux porting work.

## Target

- Termux on Android, initially `aarch64` / `arm64-v8a`
- Android's Bionic libc, not a glibc userspace
- Native terminal rendering in Termux
- No root, PRoot, desktop server, or emulator required
- Preserve Freebuff's existing agent runtime, authentication, API client, and CLI behavior

## Runtime bootstrap

The device check confirms Android 15 / API 35, ARM64, Clang, and about 18 GB of free storage. Bun is installed using the pinned Bionic-native Bun 1.4.5 build from [bd-loser/bun-termux](https://github.com/bd-loser/bun-termux).

Install from a checkout:

```sh
bash termux/install-bun.sh
```

Or install directly from GitHub:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/FarizGD/freebuff-termux/main/termux/install-bun.sh)
```

The installer accepts only the Termux aarch64 prefix, downloads an exact release package, verifies its SHA-256, and refuses to overwrite an existing Bun installation. It installs only inside Termux and does not require root.

## Runtime smoke test

After installing Bun, run:

```sh
bun termux/smoke-runtime.ts
```

The test checks:
- loading Bionic `libc.so` with `bun:ffi` and calling `getpid()`;
- compiling a tiny C function with TinyCC and calling it through FFI;
- spawning a child process;
- optional HTTPS/DNS access to the npm registry.

The test creates and removes a temporary directory under Termux's temporary directory. It does not install packages or change system settings. HTTPS/DNS failure is reported as a warning because some Android networks need the Bun DNS workaround.

## Android native renderer build (GitHub Actions)

The experimental workflow is `.github/workflows/android-termux.yml`. It checks out the exact OpenTUI `v0.3.4` source used by Freebuff, installs Zig `0.15.2` and Android NDK `27.2.12479018`, supplies the NDK Bionic sysroot, and applies the Android-specific linker patch in `patches/opentui-0.3.4-android-bionic.patch`.

Run it from **Actions → Android Termux Native Renderer → Run workflow**, or let a change under `termux/` trigger it. On success, the workflow verifies an AArch64 ELF with Bionic dependencies and uploads it as `opentui-0.3.4-android-arm64` for 14 days.

This workflow packages the verified library as the matching `@opentui/core-android-arm64` module, including Bun's file-asset entry point and a SHA-256 manifest. The Termux installer places it in this checkout and patches the exact OpenTUI 0.3.4 resolver. The native loader smoke test has now passed on the target Android ARM64 device, confirming that Bun FFI can load the Bionic renderer.

## Run Freebuff on Termux

After installing the repository dependencies and the Android renderer artifact, launch the existing CLI from any project directory:

```sh
bash /path/to/freebuff-termux/termux/run.sh
```

Or, from the repository root:

```sh
bash termux/run.sh
```

The launcher verifies Termux ARM64, the Android Bun runtime, the OpenTUI 0.3.4 packages, and the installed native renderer. It applies the idempotent Android resolver patch, builds the bundled agent registry, then starts the original Freebuff CLI entry point while preserving the directory you launched it from. It does not use root or change Android system settings.

The renderer smoke test proves native loading only. The first full CLI launch is still the integration test for startup dependencies, authentication, and interactive input.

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

The current Freebuff dependency is `@opentui/core@0.3.4` / `@opentui/react@0.3.4`. The referenced AndroidTUI packages are from a newer OpenTUI API generation. Do not replace the dependencies with a blind npm alias. First identify a compatible AndroidTUI revision or port the required native changes onto the matching upstream OpenTUI version, then run the CLI typecheck and renderer tests.

## Porting sequence

1. Validate the target device and available build tools.
2. Install and verify a pinned Bun-for-Termux runtime.
3. Keep the renderer API pinned to Freebuff's OpenTUI 0.3.4 and add the Android native-package resolution branch.
4. Package the Bionic renderer as `@opentui/core-android-arm64` and install it into the project without touching Android system files.
5. Launch the original CLI through `termux/run.sh` and fix any Android-specific startup incompatibilities.
6. Verify TTY input, terminal restoration, authentication, and a real agent request on the ARM64 Termux device.

## Standalone Android binary (GitHub Actions)

The same workflow now builds the full Freebuff CLI as one standalone Android/Bionic ARM64 executable. It builds OpenTUI first, then uses the pinned Bionic Bun runtime inside `termux/termux-docker:aarch64` to compile the existing CLI with `bun build --compile`. The native renderer is included as a Bun file asset and extracted by the existing renderer loader when needed.

To build it, open **Actions → Android Termux Native Renderer → Run workflow**. After both jobs succeed, download the `freebuff-android-arm64` artifact. It contains the single executable named `freebuff`.

On the Nubia A56, copy the executable into Termux and run:

```sh
chmod +x freebuff
./freebuff --help
./freebuff
```

No separate Bun installation, repository checkout, npm install, or renderer package is needed on the target device. Freebuff still writes its normal user configuration and extracts the native renderer to its writable cache when first launched. The binary is Android ARM64/Bionic only; it is not a Linux ARM64/glibc executable.

The workflow validates the ELF architecture and runs the compiled CLI's help command in the Android build container. Interactive rendering and a real agent request still require final validation on a physical Termux device.
