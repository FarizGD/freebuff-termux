import { resolveRenderLib } from '@opentui/core'

console.log('Freebuff Android OpenTUI renderer smoke test')
console.log('============================================')
console.log(`Platform: ${process.platform}/${process.arch}`)

if (process.platform !== 'android' || process.arch !== 'arm64') {
  throw new Error('This smoke test is intended for Android ARM64 / Termux.')
}

const renderer = resolveRenderLib()
if (!renderer) {
  throw new Error('OpenTUI returned no renderer instance.')
}

console.log('[PASS] OpenTUI resolved its Android native package.')
console.log('[PASS] Bun FFI loaded libopentui.so and resolved the renderer symbols.')
console.log('Renderer native-loader smoke test passed.')
