<template>
  <div v-if="system.supported && !system.setup_done" class="quick-setup-backdrop">
    <div class="quick-setup" role="dialog" aria-labelledby="qs-title">
      <h1 id="qs-title">Quick setup</h1>
      <p class="intro">Welcome to your BeamCommander3 box{{ system.installed ? ` (${system.installed})` : '' }}.
        It runs the show on its own laser network. If it should also reach a
        second network or the internet - for one-click software updates - set
        that up here. You can change it any time later in the
        <b>Lasers</b> panel under <b>Network</b>.</p>
      <NetworkForm />
      <div class="actions">
        <button @click="finish">Skip</button>
        <button class="primary" @click="finish">Finish</button>
      </div>
      <p v-if="error" class="error">{{ error }}</p>
    </div>
  </div>
</template>

<script setup>
// Shown on the first open of the web UI on a freshly set up Raspberry Pi box
// (GET /api/system: supported and not setup_done), never on desktop builds.
// Finish or Skip marks it done for every browser (POST /api/setup/done).
import { ref } from 'vue'
import NetworkForm from './NetworkForm.vue'
import { system, finishSetup } from '../composables/useSystem.js'

const error = ref(null)
async function finish() {
  try { await finishSetup(); error.value = null } catch (e) { error.value = String(e.message || e) }
}
</script>

<style scoped>
.quick-setup-backdrop {
  position:fixed; inset:0; z-index:1000; display:flex; align-items:center; justify-content:center;
  background:rgba(2,3,8,0.72); backdrop-filter:blur(4px); padding:16px; box-sizing:border-box;
}
.quick-setup {
  width:min(440px, 100%); max-height:100%; overflow-y:auto; box-sizing:border-box;
  background:rgba(8,10,18,0.96); border:1px solid rgba(120,130,200,0.3); border-radius:12px;
  padding:20px 22px; color:#cfd3e6; font-family:-apple-system,"Segoe UI",Roboto,sans-serif;
}
h1 { font-size:16px; margin:0 0 8px; color:#e6e9f7; font-weight:600; }
.intro { font-size:12px; color:#9aa0bd; line-height:1.5; margin:0 0 14px; }
.intro b { color:#cfd3e6; }
.actions { display:flex; gap:8px; margin-top:16px; }
.actions button {
  flex:1; padding:8px; font-size:12px; border-radius:5px; cursor:pointer;
  background:rgba(255,255,255,0.07); border:1px solid rgba(255,255,255,0.18); color:#cfd3e6;
}
.actions button:hover { background:rgba(255,255,255,0.14); }
.actions button.primary { background:rgba(72,224,122,0.18); border-color:#48e07a; color:#48e07a; }
.error { font-size:11px; color:#ff8080; margin:8px 0 0; }
</style>
