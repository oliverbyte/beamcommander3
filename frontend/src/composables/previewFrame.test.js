// Binary preview frames (laser_daemon.cpp PreviewSnapshot::encode_binary).
import { test } from 'node:test'
import assert from 'node:assert/strict'
import zlib from 'node:zlib'
import { decodePreviewFrame, decodePreviewMessage } from './previewFrame.js'

// Builds a frame the way the daemon does.
function encode(header, blocks) {
  const json = new TextEncoder().encode(JSON.stringify({ ...header, blocks: blocks.map(([id, pts]) => [id, pts.length]) }))
  const start = (4 + json.length + 7) & ~7
  const total = blocks.reduce((n, [, pts]) => n + pts.length, 0)
  const buf = new ArrayBuffer(start + total * 8)
  const view = new DataView(buf)
  view.setUint32(0, json.length, true)
  new Uint8Array(buf, 4, json.length).set(json)
  let o = start
  for (const [, pts] of blocks) {
    for (const [x, y, r, g, b] of pts) {
      view.setInt16(o, Math.round(x * 16384), true); view.setInt16(o + 2, Math.round(y * 16384), true)
      view.setUint8(o + 4, r); view.setUint8(o + 5, g); view.setUint8(o + 6, b)
      o += 8
    }
  }
  return buf
}

test('decodes header fields and the main block', () => {
  const msg = decodePreviewFrame(encode({ t: 12.5, fl: [10, 20], fll: {} }, [['main', [[0.5, -0.25, 255, 0, 128]]]]))
  assert.equal(msg.t, 12.5)
  assert.deepEqual(msg.fl, [10, 20])
  assert.equal(msg.pts.length, 1)
  const [x, y, r, g, b] = msg.pts[0]
  assert.equal(x, 0.5); assert.equal(y, -0.25)
  assert.equal(r, 1); assert.equal(g, 0); assert.ok(Math.abs(b - 128 / 255) < 1e-9)
  assert.equal(msg.laser_pts, undefined)
})

test('decodes one block per laser, in order', () => {
  const msg = decodePreviewFrame(encode({ t: 0, fl: [0, 0], fll: { 3: [0, 0, 0] }, tp: { 7: 30 } }, [
    ['main', []],
    ['3', [[-1, 1, 10, 20, 30], [1.5, -2, 0, 0, 0]]],
    ['7', [[0, 0, 255, 255, 255]]],
  ]))
  assert.deepEqual(msg.pts, [])
  assert.deepEqual(Object.keys(msg.laser_pts), ['3', '7'])
  assert.equal(msg.laser_pts['3'].length, 2)
  assert.deepEqual(msg.laser_pts['3'][1].slice(0, 2), [1.5, -2])
  assert.deepEqual(msg.laser_pts['7'][0], [0, 0, 1, 1, 1])
  assert.deepEqual(msg.tp, { 7: 30 })
})

test('messages: B = frame as is, Z = deflated frame', async () => {
  const frame = new Uint8Array(encode({ t: 1, fl: [0, 0], fll: {} }, [['main', [[0.25, 0.5, 255, 128, 0]]]]))
  const withKind = (kind, bytes) => { const m = new Uint8Array(bytes.length + 1); m[0] = kind.charCodeAt(0); m.set(bytes, 1); return m.buffer }
  const plain = await decodePreviewMessage(withKind('B', frame))
  const inflated = await decodePreviewMessage(withKind('Z', zlib.deflateRawSync(frame, { level: 1 })))
  assert.deepEqual(inflated, plain)
  assert.deepEqual(plain.pts[0].slice(0, 2), [0.25, 0.5])
  await assert.rejects(decodePreviewMessage(withKind('X', frame)))
})
