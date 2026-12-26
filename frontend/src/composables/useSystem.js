// Raspberry Pi box: quick setup, network and software update (GET /api/system
// and friends - see the daemon and packaging/raspberry-pi/files/). On desktop
// builds the daemon reports supported: false and none of this is shown.
//
// Requests are answered by root services on the Pi a moment later, so after
// each request the state is polled until the service has answered and is no
// longer busy.
import { reactive } from 'vue'

export const system = reactive({
  loaded: false,
  supported: false,
  installed: '',
  setup_done: true,
  update: null,   // {state, message, installed, latest, time}
  network: null,  // {state, message, time, config, lan, wifi, internet, networks}
  unreachable: false, // daemon not answering (restarting during an update)
})

let timer = null
let pollUntil = 0
let pageVersion = null  // the version that served this page

export async function refreshSystem() {
  try {
    const res = await fetch('/api/system')
    const data = await res.json()
    if (!system.loaded) pageVersion = data.installed
    Object.assign(system, data, { loaded: true, unreachable: false })
    // Updated to a new version: load its frontend too.
    if (pageVersion && data.installed && data.installed !== pageVersion && data.update?.state === 'done') {
      window.location.reload()
    }
  } catch {
    if (system.supported) system.unreachable = true
  }
}

function busy() {
  return system.unreachable || system.update?.state === 'busy' || system.network?.state === 'busy'
}

async function tick() {
  await refreshSystem()
  timer = Date.now() < pollUntil || busy() ? setTimeout(tick, 1500) : null
}

// Polls for at least `ms`, and longer while something is busy.
export function pollSystem(ms = 20000) {
  pollUntil = Math.max(pollUntil, Date.now() + ms)
  if (!timer) timer = setTimeout(tick, 600)
}

export async function systemPost(path, body) {
  const res = await fetch(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  })
  const data = await res.json().catch(() => ({}))
  if (!res.ok) throw new Error(data.error || res.statusText)
  pollSystem()
  return data
}

// Whether a status file was written after a request sent at `sentAt` (ms)
// and the service is done with it.
export function answeredSince(status, sentAt) {
  return !!status && status.state !== 'busy' && status.time * 1000 >= sentAt - 2000
}

export async function finishSetup() {
  await systemPost('/api/setup/done')
  system.setup_done = true
}
