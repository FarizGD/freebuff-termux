import { cpSync, existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'

const root = resolve(import.meta.dir, '..')
const sourcePackage = resolve(process.argv[2] ?? resolve(root, 'android-package/@opentui/core-android-arm64'))
const importer = resolve(root, 'cli/src/entry.ts')
const marker = '// FREEBUFF_ANDROID_NATIVE_RENDERER: keep Android on the exact 0.3.4 FFI ABI.'

// Resolve the package exactly as the CLI does. Bun's isolated linker stores
// workspace dependencies under node_modules/.bun, not necessarily at the
// repository root or cli/node_modules.
let resolvedEntry: string
try {
  resolvedEntry = Bun.resolveSync('@opentui/core', importer)
} catch (error) {
  throw new Error(`Cannot resolve @opentui/core from the CLI entrypoint: ${String(error)}`)
}

let coreDir = dirname(resolvedEntry)
let packageJsonPath = ''
for (let current = coreDir; ; current = dirname(current)) {
  const candidate = resolve(current, 'package.json')
  if (existsSync(candidate)) {
    const metadata = JSON.parse(readFileSync(candidate, 'utf8')) as { name?: string; version?: string }
    if (metadata.name === '@opentui/core') {
      if (metadata.version !== '0.3.4') {
        throw new Error(`Expected @opentui/core 0.3.4, found ${metadata.version ?? 'unknown'}`)
      }
      coreDir = current
      packageJsonPath = candidate
      break
    }
  }
  if (current === dirname(current)) {
    throw new Error(`Resolved @opentui/core entrypoint has no matching package.json: ${resolvedEntry}`)
  }
}

// OpenTUI's public TypeScript entrypoint imports the runtime implementation as ./zig.js.\nconst zigPath = resolve(coreDir, 'src/zig.js')
if (!existsSync(zigPath)) {
  throw new Error(`@opentui/core 0.3.4 runtime file is missing: ${zigPath}`)
}

const nativePackageDir = resolve(dirname(coreDir), 'core-android-arm64')
const nativeLibrary = resolve(nativePackageDir, 'libopentui.so')
if (!existsSync(resolve(sourcePackage, 'libopentui.so')) || !existsSync(resolve(sourcePackage, 'package.json'))) {
  throw new Error(`Android renderer package is incomplete: ${sourcePackage}`)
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
  console.log('[OK] Patched the resolved OpenTUI 0.3.4 source.')
} else {
  console.log('[OK] OpenTUI Android resolver is already patched.')
}

cpSync(sourcePackage, nativePackageDir, { recursive: true, force: true })
if (!existsSync(nativeLibrary)) {
  throw new Error(`Android renderer package was not installed beside OpenTUI: ${nativePackageDir}`)
}

console.log(`[OK] OpenTUI resolved from: ${coreDir}`)
console.log(`[OK] Android native package installed at: ${nativePackageDir}`)
