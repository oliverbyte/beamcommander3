// Jitter buffer of the live preview (playout.js).
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { createPlayout } from './playout.js'

const frame = (t) => ({ t })

test('on a steady link the delay stays tiny and every frame is shown', () => {
  const p = createPlayout()
  const shown = []
  for (let i = 0; i < 60; i++) {
    const t = i / 30
    p.push(frame(t), t + 0.002)                 // arrives 2 ms after its show time
    const due = p.take(t + 0.002 + 0.016)        // next display refresh
    if (due) shown.push(due.t)
  }
  assert.ok(p.delay < 0.02, `delay ${p.delay}`)
  assert.equal(shown.length, 60)
})

test('jitter: frames are shown at even show times, not when they arrive', () => {
  const p = createPlayout()
  // Show-time frames every 33 ms; every 5th is held up 120 ms, the others 5 ms.
  // Delivery is in order (TCP): a held-up frame delays the ones behind it too.
  const arrivals = []
  let prevAt = 0
  for (let i = 0; i < 300; i++) {
    const t = i / 30
    prevAt = Math.max(prevAt, t + (i % 5 === 0 ? 0.12 : 0.005))
    arrivals.push({ t, at: prevAt })
  }
  const shownAt = []
  let k = 0
  for (let now = 0; now < 10.5; now += 1 / 120) {          // 120 Hz display
    while (k < arrivals.length && arrivals[k].at <= now) p.push(frame(arrivals[k].t), now), k++
    const due = p.take(now)
    if (due) shownAt.push({ t: due.t, now })
  }
  const steady = shownAt.filter((s) => s.t > 4)            // after the delay has adapted
  const lag = steady.map((s) => s.now - s.t)
  // Every frame is shown at its show time + the delay (within one display refresh),
  // so the spacing between shown frames is even.
  assert.ok(Math.max(...lag) - Math.min(...lag) < 1 / 120 + 1e-9, `lag spread ${Math.max(...lag) - Math.min(...lag)}`)
  assert.ok(p.delay > 0.1 && p.delay < 0.2, `delay ${p.delay}`)
  assert.ok(steady.length > 160, `${steady.length} frames shown`)
})

test('a late frame never jumps back in time', () => {
  const p = createPlayout()
  for (let i = 0; i < 30; i++) p.push(frame(i / 30), i / 30)
  assert.equal(p.take(1).t, 29 / 30)
  p.push(frame(0.5), 1)            // stale frame arriving after newer ones were shown
  const due = p.take(1.1)
  assert.ok(!due || due.t >= 29 / 30)
})

test('daemon restart (show clock back to 0) starts over', () => {
  const p = createPlayout()
  for (let i = 0; i < 30; i++) p.push(frame(100 + i / 30), 100 + i / 30 + 0.2)
  assert.ok(p.delay > 0.15)
  p.push(frame(0.1), 0.1)
  assert.ok(p.delay < 0.02, `delay ${p.delay}`)
  assert.equal(p.take(0.12).t, 0.1)
})

test('frames without a show time are shown at once', () => {
  const p = createPlayout()
  p.push({ pts: [] }, 5)
  assert.deepEqual(p.take(5), { pts: [] })
})

test('frames out of order are still shown in show-time order', () => {
  const p = createPlayout()
  for (const t of [0, 0.1, 0.0333, 0.0667]) p.push(frame(t), 0.1)
  const order = []
  for (let now = 0.1; now < 0.4; now += 0.005) { const d = p.take(now); if (d) order.push(d.t) }
  assert.deepEqual(order, [...order].sort((a, b) => a - b))
})
