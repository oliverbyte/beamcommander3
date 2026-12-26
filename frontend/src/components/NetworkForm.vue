<template>
  <div class="network-form">
    <p class="hint">Laser network: <b>{{ net?.lan?.base_ip || '...' }}</b> on the Ethernet port -
      always kept, so the box stays reachable for the show whatever is set below.</p>

    <label class="check">
      <input type="checkbox" v-model="lanOn" /> Additional IP address on the LAN
    </label>
    <div v-if="lanOn" class="fields">
      <label>IP address / prefix<input v-model.trim="lanIp" placeholder="192.168.1.50/24" /></label>
      <label>Gateway (optional)<input v-model.trim="lanGateway" placeholder="192.168.1.1" /></label>
      <label>DNS server (optional)<input v-model.trim="lanDns" placeholder="192.168.1.1" /></label>
    </div>

    <template v-if="net?.wifi?.available !== false">
      <label class="check">
        <input type="checkbox" v-model="wifiOn" /> Join a WLAN (internet for software updates)
      </label>
      <div v-if="wifiOn" class="fields">
        <label>WLAN name
          <span class="inline">
            <input v-model="ssid" list="bc3-wifi-networks" placeholder="SSID" />
            <button :disabled="scanning" @click="scan">{{ scanning ? 'Searching...' : 'Search' }}</button>
          </span>
        </label>
        <datalist id="bc3-wifi-networks">
          <option v-for="n in net?.networks || []" :key="n.ssid" :value="n.ssid">{{ n.signal }}%{{ n.secure ? '' : ' (open)' }}</option>
        </datalist>
        <label>Password
          <input v-model="password" type="password" autocomplete="new-password"
            :placeholder="keepsPassword ? 'unchanged' : '8-63 characters, empty for an open WLAN'" />
        </label>
        <label>Country<input v-model.trim="country" maxlength="2" class="short" /></label>
      </div>
    </template>

    <button class="apply-btn" :disabled="applying" @click="apply">{{ applying ? 'Applying...' : 'Apply network settings' }}</button>
    <p v-if="message" class="net-status" :class="messageClass">{{ message }}</p>
    <p v-if="net" class="live">
      LAN: {{ (net.lan?.addresses || []).join(', ') || 'no cable' }}<br />
      <template v-if="net.wifi?.available">WLAN: {{ net.wifi.ip || 'not connected' }}<br /></template>
      Internet: <span :class="net.internet ? 'ok' : 'no'">{{ net.internet ? 'yes' : 'no' }}</span>
    </p>
  </div>
</template>

<script setup>
// Network settings of the Raspberry Pi box (quick setup and Lasers panel >
// Network): a second static address on eth0 (+ gateway, DNS) and/or a WLAN
// as a DHCP client - typically for internet access for software updates,
// while the show runs on the isolated laser network. Applied as root by
// packaging/raspberry-pi/files/beamcommander3-network.sh.
import { ref, computed, watch, onMounted } from 'vue'
import { system, systemPost, answeredSince } from '../composables/useSystem.js'

const emit = defineEmits(['applied'])
const net = computed(() => system.network)

const lanOn = ref(false), lanIp = ref(''), lanGateway = ref(''), lanDns = ref('')
const wifiOn = ref(false), ssid = ref(''), password = ref(''), country = ref('DE')
const error = ref(null)
const applySentAt = ref(0), scanSentAt = ref(0)

// Fill the form once from the applied settings.
let filled = false
watch(() => net.value?.config, (c) => {
  if (!c || filled) return
  filled = true
  lanOn.value = !!c.lan_extra_ip
  lanIp.value = c.lan_extra_ip; lanGateway.value = c.lan_gateway; lanDns.value = c.lan_dns
  wifiOn.value = !!c.wifi_ssid
  ssid.value = c.wifi_ssid; country.value = c.wifi_country || 'DE'
}, { immediate: true })

// The saved WLAN's password is kept unless a new one is typed.
const keepsPassword = computed(() => !!net.value?.config?.wifi_ssid && ssid.value === net.value.config.wifi_ssid)
const applying = computed(() => applySentAt.value > 0 && !answeredSince(net.value, applySentAt.value))
const scanning = computed(() => scanSentAt.value > 0 && !answeredSince(net.value, scanSentAt.value))

watch(applying, (now, before) => { if (before && !now && net.value?.state === 'ok') emit('applied') })

const message = computed(() => {
  if (error.value) return error.value
  if (applying.value) return net.value?.state === 'busy' && net.value.time * 1000 >= applySentAt.value - 2000 ? net.value.message : 'Applying...'
  if (applySentAt.value) return net.value?.message || ''
  return ''
})
const messageClass = computed(() => ({
  warn: !!error.value || (!applying.value && net.value?.state === 'failed'),
  good: !error.value && !applying.value && net.value?.state === 'ok',
}))

async function scan() {
  error.value = null
  try { await systemPost('/api/network/scan', { wifi_country: country.value.toUpperCase() }); scanSentAt.value = Date.now() }
  catch (e) { error.value = String(e.message || e) }
}

async function apply() {
  error.value = null
  const body = {
    lan_extra_ip: lanOn.value ? lanIp.value : '',
    lan_gateway: lanOn.value ? lanGateway.value : '',
    lan_dns: lanOn.value ? lanDns.value : '',
    wifi_ssid: wifiOn.value ? ssid.value : '',
    wifi_country: country.value.toUpperCase(),
  }
  if (lanOn.value && !lanIp.value) { error.value = 'Enter the additional IP address, e.g. 192.168.1.50/24.'; return }
  if (wifiOn.value && !ssid.value) { error.value = 'Enter the WLAN name.'; return }
  if (wifiOn.value && (password.value || !keepsPassword.value)) body.wifi_password = password.value
  try { await systemPost('/api/network', body); applySentAt.value = Date.now(); password.value = '' }
  catch (e) { error.value = String(e.message || e) }
}

onMounted(() => { systemPost('/api/network/status').catch(() => {}) })
</script>

<style scoped>
.hint { font-size:10px; color:#6a7090; margin:0 0 8px; line-height:1.4; }
.hint b { color:#cfd3e6; font-weight:600; }
.check { display:flex; align-items:center; gap:6px; font-size:11px; color:#cfd3e6; margin:6px 0; cursor:pointer; }
.fields { display:flex; flex-direction:column; gap:6px; margin:0 0 8px 20px; }
.fields label { display:flex; flex-direction:column; gap:2px; font-size:10px; color:#9aa0bd; }
.fields input {
  background:rgba(255,255,255,0.06); border:1px solid rgba(255,255,255,0.15); color:#cfd3e6;
  border-radius:4px; padding:5px 7px; font-size:12px; min-width:0;
}
.fields input.short { width:48px; text-transform:uppercase; }
.inline { display:flex; gap:5px; }
.inline input { flex:1; }
button {
  background:rgba(255,255,255,0.07); border:1px solid rgba(255,255,255,0.18); color:#cfd3e6;
  border-radius:4px; padding:5px 8px; font-size:11px; cursor:pointer;
}
button:hover { background:rgba(255,255,255,0.14); }
button:disabled { opacity:0.5; cursor:default; }
.apply-btn { width:100%; padding:6px; margin-top:2px; }
.net-status { font-size:11px; color:#ffc83c; margin:6px 0 0; word-break:break-word; }
.net-status.warn { color:#ff8080; }
.net-status.good { color:#48e07a; }
.live { font-size:10px; color:#6a7090; margin:6px 0 0; line-height:1.5; }
.live .ok { color:#48e07a; }
.live .no { color:#ff8080; }
</style>
