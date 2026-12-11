import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const root = resolve(import.meta.dir, '..')
const rootNodeModules = resolve(root, 'node_modules')
const cliNodeModules = resolve(root, 'cli/node_modules')
const nodeModules = existsSync(resolve(rootNodeModules, '@opentui/core/package.json'))
  ? rootNodeModules
  : cliNodeModules
const coreDir = resolve(nodeModules, '@opentui/core')
const packageJsonPath = resolve(coreDir, 'package.json')
const zigPath = resolve(coreDir, 'src/zig.ts')
const marker = '// FREEBUFF_ANDROID_NATIVE_RENDERER: keep Android on the exact 0.3.4 FFI ABI.'

if (!existsSync(packageJsonPath) || !existsSync(zigPath)) {
  throw new Error('OpenTUI is not installed. Run bun install from the Freebuff repository first.')
}

const packageJson = JSON.parse(readFileSync(packageJsonPath, 'utf8')) as { version?: string }
if (packageJson.version !== '0.3.4') {
  throw new Error(`Expected @opentui/core 0.3.4, found ${packageJson.version ?? 'unknown'}`)
}

const source = readFileSync(zigPath, 'utf8')
if (!source.includes(marker)) {
  const anchor = 'async function resolveNativePackage() {'
  if (!source.includes(anchor)) {
    throw new Error('OpenTUI 0.3.4 resolver anchor was not found; refusing to patch an unknown source layout.')
  }
  const addition = `${anchor}
  ${marker}
  if (process.platform === "android") {
    // @ts-ignore Android package is supplied by the Freebuff Termux build.
    if (process.arch === "arm64") return await import("@opentui/core-android-arm64")
  }
`
  writeFileSync(zigPath, source.replace(anchor, addition))
  console.log('[OK] Patched OpenTUI 0.3.4 to resolve the Android ARM64 renderer.')
} else {
  console.log('[OK] OpenTUI Android native-package resolver is already patched.')
}

const nativeLibrary = resolve(nodeModules, '@opentui/core-android-arm64/libopentui.so')
if (!existsSync(nativeLibrary)) {
  throw new Error('Android renderer package is missing libopentui.so. Install the renderer artifact first.')
}
console.log('[OK] Android native package is present.')
