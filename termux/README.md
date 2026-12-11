# Freebuff on Termux

Experimental native Android/Termux port of the Freebuff CLI.

## Target

- Android ARM64 / AArch64 with Termux
- Android Bionic libc
- AndroidTUI renderer packages (@androidtui/core and @androidtui/react)
- No root, PRoot, desktop server, or emulator
- Preserve Freebuff's agent runtime, authentication, API client, and CLI behavior

## Install or update

Install the latest stable Android ARM64 release directly in Termux:

~~~sh
pkg install curl coreutils ripgrep
curl -fsSL https://raw.githubusercontent.com/FarizGD/freebuff-termux/main/termux/install.sh | bash
~~~

The installer downloads the standalone `freebuff` executable, `tree-sitter.wasm`, and `SHA256SUMS` from the latest GitHub Release. It verifies the checksums before installing the files into `$PREFIX/bin`.

Run the same command again to update. The installer requires Android ARM64 Termux, `curl`, and `sha256sum`. It does not require root.

Start Freebuff from the project directory you want it to work in:

~~~sh
cd ~/your-project
freebuff
~~~

## Run from source

Clone the repository and enter it:

~~~sh
git clone https://github.com/FarizGD/freebuff-termux.git
cd freebuff-termux
bash termux/install-bun.sh
pkg install nodejs ripgrep
bun install --ignore-scripts
bash termux/run.sh
~~~

The launcher:
1. Verifies that Bun reports android/arm64 and exposes bun:ffi.
2. Applies the AndroidTUI package aliases at the pinned version.
3. Applies the small Termux ripgrep compatibility patch.
4. Installs the workspace dependencies and Android ARM64 native renderer.
5. Generates the bundled agent registry and starts the original CLI entry point.

Run it from a project directory to use that directory as Freebuff's working directory:

~~~sh
cd ~/your-project
bash ~/freebuff-termux/termux/run.sh
~~~

You can also pass normal Freebuff CLI arguments:

~~~sh
bash ~/freebuff-termux/termux/run.sh --help
~~~

## AndroidTUI dependency strategy

Freebuff's source imports @opentui/core and @opentui/react. The port redirects those package names through Bun/npm aliases to the Android-compatible distributions:

- @androidtui/core@0.5.14
- @androidtui/react@0.5.14
- @androidtui/core-android-arm64@0.5.14

This keeps the existing source imports intact while selecting AndroidTUI's Bionic native library. The version is pinned deliberately because Freebuff originally used OpenTUI 0.3.4; moving to 0.5.14 is an API compatibility change that must be validated with the full CLI, not inferred from a successful dependency install.

The AndroidTUI package is maintained by bd-loser: https://github.com/bd-loser/opentui

## Standalone Android binary

GitHub Actions builds the executable inside `termux/termux-docker:aarch64`, using the same Bionic Bun runtime that performs the compile. This avoids accidentally embedding a glibc Bun runtime.

Each successful non-PR build deletes the previous Android release and publishes a new **stable (non-prerelease)** GitHub Release with a unique build tag. This is intentional: the installer uses GitHub's `/releases/latest/download` endpoint, which does not select prereleases.

Release assets:

- `freebuff`: standalone AArch64/Bionic executable
- `tree-sitter.wasm`: runtime asset installed beside the executable
- `SHA256SUMS`: integrity manifest

Useful links:

- Actions: https://github.com/FarizGD/freebuff-termux/actions
- Latest release: https://github.com/FarizGD/freebuff-termux/releases/latest

## Verification status

A successful CI build verifies the package aliases, native renderer presence, AArch64 ELF output, Android Bionic interpreter, runtime asset, and basic CLI startup/help. It does not prove interactive TUI behavior.

The on-device integration test still needs to verify:

- renderer initialization and terminal drawing;
- keyboard input, paste, resize, and terminal restoration;
- sign-in and token persistence;
- ripgrep and project file access;
- a real agent request and streamed response.

No root access or Android system/partition changes are needed for this port.
