// Jitter buffer for the live preview. Frames come over the network at
// irregular intervals (WLAN, a Raspberry Pi), but each carries the daemon's
// show clock `t`. Instead of showing a frame the moment it arrives - which
// turns network jitter into visible jumps - each frame is shown at its own
// show time plus a small delay, so the preview moves as evenly as the lasers.
//
// The delay adapts to the network: it is the p95 of how late frames arrived
// recently (plus a margin) - a few ms on a cable, ~100 ms on a jittery WLAN.
//
//   push(frame, serverNow)  a frame arrived; serverNow = the show clock now
//   take(serverNow)         the newest frame due by now (older ones are skipped), or null
//   delay                   current playout delay in seconds
export function createPlayout({ margin = 0.01, maxDelay = 0.4, samples = 90 } = {}) {
  let queue = []
  let late = []
  let delay = 0
  let lastT = -Infinity
  let shownT = -Infinity   // show time of the frame last handed out

  function updateDelay() {
    const sorted = [...late].sort((a, b) => a - b)
    const p95 = sorted[Math.min(sorted.length - 1, Math.floor(0.95 * sorted.length))] || 0
    const target = Math.min(maxDelay, Math.max(0, p95 + margin))
    // Grow at once (stutter otherwise), shrink slowly (no jumps back in time).
    delay = target > delay ? target : delay + (target - delay) * 0.05
  }

  return {
    push(frame, serverNow) {
      if (!Number.isFinite(frame?.t)) { queue = [frame]; return }
      // Daemon restarted (clock went back) or a long gap: start over.
      if (frame.t < lastT - 0.5 || frame.t > lastT + 5) { queue = []; late = []; delay = 0; shownT = -Infinity }
      lastT = frame.t
      late.push(Math.max(0, serverNow - frame.t))
      if (late.length > samples) late.shift()
      updateDelay()
      if (frame.t <= shownT) return            // older than what is on screen: never go back in time
      let i = queue.length                     // keep the queue in show-time order
      while (i > 0 && Number.isFinite(queue[i - 1].t) && queue[i - 1].t > frame.t) i--
      queue.splice(i, 0, frame)
      if (queue.length > 60) queue.splice(0, queue.length - 60)
    },
    take(serverNow) {
      let due = null
      while (queue.length && (!Number.isFinite(queue[0].t) || queue[0].t <= serverNow - delay)) due = queue.shift()
      if (due && Number.isFinite(due.t)) shownT = due.t
      return due
    },
    get delay() { return delay },
    get pending() { return queue.length },
  }
}
