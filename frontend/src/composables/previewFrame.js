// Preview stream messages (WS /ws/points?v=2): first byte 'B' = a binary
// frame as below, 'Z' = that frame compressed with raw deflate (asked for
// with &z=1 where the browser can inflate it - see canInflate).
export const canInflate = (() => {
  try { return typeof DecompressionStream === 'function' && !!new DecompressionStream('deflate-raw') } catch { return false }
})()

// Returns the decoded frame (see decodePreviewFrame) of one message.
export async function decodePreviewMessage(buffer) {
  const kind = new Uint8Array(buffer, 0, 1)[0]
  const body = buffer.slice(1)
  if (kind === 0x42 /* B */) return decodePreviewFrame(body)
  if (kind === 0x5a /* Z */) {
    const stream = new Blob([body]).stream().pipeThrough(new DecompressionStream('deflate-raw'))
    return decodePreviewFrame(await new Response(stream).arrayBuffer())
  }
  throw new Error(`unknown preview message type ${kind}`)
}

// Binary preview frame (laser_daemon.cpp, PreviewSnapshot::encode_binary):
// u32 LE header length, JSON header {t, fl, fll, tp, blocks: [[id, n], ...]},
// padding to 8 bytes, then n x 8 bytes per block: i16 x, i16 y (x 16384),
// u8 r, g, b, pad. Returned in the same shape as the JSON frames: pts (block
// "main") and laser_pts {id: [[x, y, r, g, b], ...]}, colors 0..1.
export function decodePreviewFrame(buffer) {
  const view = new DataView(buffer)
  const headerLen = view.getUint32(0, true)
  const header = JSON.parse(new TextDecoder().decode(new Uint8Array(buffer, 4, headerLen)))
  let offset = (4 + headerLen + 7) & ~7
  const msg = { t: header.t, fl: header.fl, fll: header.fll, tp: header.tp, pts: [], laser_pts: {} }
  for (const [id, n] of header.blocks || []) {
    const xy = new Int16Array(buffer, offset, n * 4)
    const rgb = new Uint8Array(buffer, offset, n * 8)
    const pts = new Array(n)
    for (let i = 0; i < n; i++) {
      pts[i] = [xy[i * 4] / 16384, xy[i * 4 + 1] / 16384, rgb[i * 8 + 4] / 255, rgb[i * 8 + 5] / 255, rgb[i * 8 + 6] / 255]
    }
    if (id === 'main') msg.pts = pts
    else msg.laser_pts[id] = pts
    offset += n * 8
  }
  if (!Object.keys(msg.laser_pts).length) delete msg.laser_pts
  return msg
}
