#!/usr/bin/env node
// Apply the AndroidTUI dependency redirect to a disposable Freebuff build tree.
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const root = process.argv[2]
const version = process.argv[3] ?? '0.5.14'
if (!root || !/^\d+\.\d+\.\d+$/.test(version)) {
  console.error('usage: apply-androidtui-config.mjs <freebuff-root> [version]')
  process.exit(2)
}
function edit(file, mutate) {
  const path = join(root, file)
  const original = readFileSync(path, 'utf8')
  const data = JSON.parse(original)
  mutate(data)
  writeFileSync(path, JSON.stringify(data, null, 2) + '\n')
  console.log('[AndroidTUI] updated ' + file)
}
edit('package.json', (pkg) => {
  pkg.overrides ??= {}
  pkg.overrides['@opentui/core'] = `npm:@androidtui/core@${version}`
  pkg.overrides['@opentui/react'] = `npm:@androidtui/react@${version}`
  pkg.overrides['@opentui/core-android-arm64'] = `npm:@androidtui/core-android-arm64@${version}`
  pkg.overrides['react-reconciler'] = '^0.33.0'
  for (const name of ['canvas', 'gif-encoder-2']) delete pkg.dependencies?.[name]
})
edit('cli/package.json', (pkg) => {
  pkg.dependencies ??= {}
  pkg.dependencies['@opentui/core'] = version
  pkg.dependencies['@opentui/react'] = version
  pkg.dependencies['react-reconciler'] = '^0.33.0'
})
console.log(`[AndroidTUI] OpenTUI imports redirected to @androidtui/*@${version}`)
