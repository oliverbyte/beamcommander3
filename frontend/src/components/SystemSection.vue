<template>
  <div v-if="system.supported" id="system-panel">
    <h2>Network</h2>
    <NetworkForm />

    <hr />
    <h2>Software update</h2>
    <p class="hint">Installed: <b>{{ system.installed || 'unknown' }}</b>. Updates come
      from the latest release on GitHub - the Pi needs internet (see Network
      above). Cues, lasers and all other settings are kept.</p>
    <p v-if="message" class="update-status" :class="statusClass">{{ message }}</p>
    <div class="update-buttons">
      <button :disabled="busy" @click="request('check')">Check for update</button>
      <button
        class="install-btn"
        :class="{ ready: state === 'available' }"
        :disabled="busy"
        @click="onInstall"
      >{{ state === 'available' ? `Install ${status.latest}` : 'Install latest' }}</button>
    </div>
  </div>
  <p v-else class="hint">Network and software update are only available on the
    BeamCommander3 Raspberry Pi box.</p>
</template>

<script setup>
// System page (menu item "System", Raspberry Pi box only): network
// settings and software update (see composables/useSystem.js and
// packaging/raspberry-pi/files/beamcommander3-update.sh). Hidden on desktop
// builds, where the daemon reports supported: false.
import { ref, computed } from 'vue'
import NetworkForm from './NetworkForm.vue'
import { system, systemPost, answeredSince } from '../composables/useSystem.js'

const error = ref(null)
const sentAt = ref(0)

const status = computed(() => system.update || {})
const waiting = computed(() => sentAt.value > 0 && !answeredSince(system.update, sentAt.value) && Date.now() - sentAt.value < 15 * 60000)
// A "busy" status older than 20 min is from an update that was cut off (power loss).
const stale = computed(() => status.value.state === 'busy' && Date.now() / 1000 - status.value.time > 1200)
const state = computed(() => (stale.value ? 'failed' : status.value.state))
const busy = computed(() => waiting.value || system.unreachable || state.value === 'busy')
const message = computed(() => {
  if (error.value) return error.value
  if (system.unreachable) return 'Installing - BeamCommander3 is restarting...'
  if (stale.value) return 'The last update was interrupted. Try again.'
  if (waiting.value && state.value !== 'busy') return 'Starting...'
  return status.value.message || ''
})
const statusClass = computed(() => ({
  warn: !!error.value || state.value === 'failed',
  good: !error.value && (state.value === 'done' || state.value === 'up_to_date'),
}))

async function request(action) {
  error.value = null
  try { await systemPost(`/api/update/${action}`); sentAt.value = Date.now() }
  catch (e) { error.value = String(e.message || e) }
}

function onInstall() {
  const target = state.value === 'available' ? status.value.latest : 'the latest version'
  if (window.confirm(`Install ${target}? BeamCommander3 restarts - the lasers go dark for up to a minute. Cues and settings are kept.`)) {
    request('install')
  }
}
</script>

<style scoped>
#system-panel { max-width:520px; color:#cfd3e6; font-family:-apple-system,"Segoe UI",Roboto,sans-serif; }
h2 { font-size:10px; letter-spacing:1.5px; text-transform:uppercase; margin:8px 0 4px; color:#9aa0bd; }
.hint { font-size:10px; color:#6a7090; margin:0 0 8px; line-height:1.4; }
.hint b { color:#cfd3e6; font-weight:600; }
hr { border:none; border-top:1px solid rgba(255,255,255,0.1); margin:8px 0; }
.update-status { font-size:11px; color:#ffc83c; margin:2px 0 6px; word-break:break-word; }
.update-status.warn { color:#ff8080; }
.update-status.good { color:#48e07a; }
.update-buttons { display:flex; gap:5px; }
.update-buttons button {
  flex:1 1 0; padding:6px 4px; background:rgba(255,255,255,0.07); border:1px solid rgba(255,255,255,0.18);
  color:#cfd3e6; border-radius:4px; font-size:11px; cursor:pointer;
}
.update-buttons button:hover { background:rgba(255,255,255,0.14); }
.update-buttons button:disabled { opacity:0.5; cursor:default; }
.install-btn.ready { background:rgba(72,224,122,0.18); border-color:#48e07a; color:#48e07a; }
</style>
