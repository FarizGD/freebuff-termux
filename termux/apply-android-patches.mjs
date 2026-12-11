#!/usr/bin/env node
// Small, asserted Freebuff-specific Android compatibility patch set.
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const root = process.argv[2]
if (!root) {
  console.error('usage: apply-android-patches.mjs <freebuff-root>')
  process.exit(2)
}
const file = 'cli/src/native/ripgrep.ts'
const path = join(root, file)
const source = readFileSync(path, 'utf8')
const marker = '  // Android/Termux: use the host ripgrep instead of the embedded glibc binary.'
if (source.includes(marker)) {
  console.log('[AndroidTUI] ripgrep compatibility patch already applied.')
} else {
  const anchor = `  if (!env.CODEBUFF_IS_BINARY) {
    return getBundledRgPath()
  }

  // Compiled mode - self-extract the embedded binary to the same directory as the current binary`
  if (!source.includes(anchor)) {
    throw new Error('ripgrep patch anchor changed; refusing to patch an unknown source layout.')
  }
  const replacement = `  if (!env.CODEBUFF_IS_BINARY) {
    return getBundledRgPath()
  }

${marker}
  if (env.CODEBUFF_RG_PATH) {
    return env.CODEBUFF_RG_PATH
  }

  // Compiled mode - self-extract the embedded binary to the same directory as the current binary`
  writeFileSync(path, source.replace(anchor, replacement))
  console.log('[AndroidTUI] patched compiled ripgrep selection.')
}
