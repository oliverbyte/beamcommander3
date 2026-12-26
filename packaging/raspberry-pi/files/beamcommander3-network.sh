#!/bin/bash
# Network setup of the BeamCommander3 Pi box, asked for in the web UI (quick
# setup on first open, later Lasers panel > System > Network).
#
# The laser daemon (unprivileged) writes a request to
# /var/lib/beamcommander3/system/network-request, beamcommander3-network.path
# starts beamcommander3-network.service, which runs this script as root. The
# result goes to /var/lib/beamcommander3-system/network-status.json (served by
# the daemon in GET /api/system).
#
# Request: key=value lines. action=status | scan | apply (init: run once by
# install.sh - records the laser network address and adds a link-local
# address on eth0); for apply:
#   lan_extra_ip   second static address on eth0, e.g. 192.168.1.50/24 (empty: none)
#   lan_gateway    default gateway on eth0 (empty: none)
#   lan_dns        DNS servers, comma separated (empty: none)
#   wifi_ssid      WLAN to join as a DHCP client (empty: WLAN off)
#   wifi_password  its password (empty: open network; missing: keep the saved one)
#   wifi_country   WLAN country code, e.g. DE
#
# The laser network address (eth0's address when the box was set up, e.g.
# 10.10.10.40/24, kept in base-ip) is always kept - a wrong extra address,
# gateway or WLAN can never cut the box off the laser network.
set -uo pipefail
REQUEST=/var/lib/beamcommander3/system/network-request
STATE=/var/lib/beamcommander3-system
CONF="$STATE/network.conf"      # applied settings, without the WLAN password
WIFI_CON=bc3-wifi

ipv4() {      # ipv4 <addr> [cidr] - valid dotted quad (with /prefix if cidr)
  local a="$1" ip="$1"
  if [[ "${2:-}" == cidr ]]; then
    [[ "$a" =~ ^([0-9.]+)/([0-9]{1,2})$ ]] || return 1
    ip="${BASH_REMATCH[1]}"; (( BASH_REMATCH[2] >= 1 && BASH_REMATCH[2] <= 32 )) || return 1
  fi
  [[ "$ip" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
  local o; for o in "${BASH_REMATCH[@]:1}"; do (( 10#$o <= 255 )) || return 1; done
}
js() {        # js <string> - JSON string literal, control characters dropped
  local s; s="$(printf '%s' "$1" | tr -d '\000-\037')"
  s="${s//\\/\\\\}"; printf '"%s"' "${s//\"/\\\"}"
}
eth_con() {   # NetworkManager connection of eth0 (active or not)
  local c; c="$(nmcli -g GENERAL.CONNECTION device show eth0 2>/dev/null)"
  if [[ -z "$c" ]]; then
    while IFS= read -r c; do
      [[ "$(nmcli -g connection.interface-name con show "$c" 2>/dev/null)" == eth0 ]] && break
      c=""
    done < <(nmcli -g NAME,TYPE con show | sed -n 's/:802-3-ethernet$//p')
  fi
  printf '%s' "$c"
}
base_ip() {   # the laser network address: recorded once, from eth0's connection
  local b; b="$(cat "$STATE/base-ip" 2>/dev/null)"
  if [[ -z "$b" ]]; then
    local con; con="$(eth_con)"
    [[ -n "$con" ]] && b="$(nmcli -g ipv4.addresses con show "$con" | cut -d, -f1 | tr -d ' ')"
    ipv4 "$b" cidr || return 1
    echo "$b" > "$STATE/base-ip"
  fi
  printf '%s' "$b"
}
has_wifi() { nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi; }
set_country() {
  [[ "$1" =~ ^[A-Z]{2}$ ]] || return 0
  if command -v raspi-config >/dev/null; then raspi-config nonint do_wifi_country "$1" >/dev/null 2>&1 || true
  else iw reg set "$1" 2>/dev/null || true; fi
  rfkill unblock wifi 2>/dev/null || true
  nmcli radio wifi on 2>/dev/null || true
}

declare -A cfg=()
load_conf() { local line; while IFS= read -r line; do [[ "$line" == *=* ]] && cfg["${line%%=*}"]="${line#*=}"; done < "$1"; }

# status <ok|busy|failed> <message> [networks JSON array]
status() {
  local base addrs wifi_ip internet=false
  base="$(base_ip)"
  addrs="$(ip -4 -o addr show dev eth0 2>/dev/null | awk '{printf "%s\"%s\"", (n++ ? "," : ""), $4}')"
  wifi_ip="$(ip -4 -o addr show dev wlan0 2>/dev/null | awk '{print $4; exit}')"
  [[ "$1" == busy ]] || ! curl -fsI -o /dev/null --max-time 5 https://github.com || internet=true
  declare -A cfg=(); [[ ! -f "$CONF" ]] || load_conf "$CONF"
  {
    printf '{"state":%s,"message":%s,"time":%s,' "$(js "$1")" "$(js "$2")" "$(date +%s)"
    printf '"config":{"lan_extra_ip":%s,"lan_gateway":%s,"lan_dns":%s,"wifi_ssid":%s,"wifi_country":%s},' \
      "$(js "${cfg[lan_extra_ip]:-}")" "$(js "${cfg[lan_gateway]:-}")" "$(js "${cfg[lan_dns]:-}")" \
      "$(js "${cfg[wifi_ssid]:-}")" "$(js "${cfg[wifi_country]:-DE}")"
    printf '"lan":{"base_ip":%s,"addresses":[%s]},' "$(js "$base")" "$addrs"
    printf '"wifi":{"available":%s,"ip":%s},' "$(has_wifi && echo true || echo false)" "$(js "$wifi_ip")"
    printf '"internet":%s,"networks":%s}\n' "$internet" "${3:-[]}"
  } > "$STATE/network-status.json.tmp"
  mv -f "$STATE/network-status.json.tmp" "$STATE/network-status.json"
  echo "[network] $1: $2"
}

scan() {      # WLANs in range as a JSON array, strongest first, one per name
  has_wifi || { echo '[]'; return; }
  rfkill unblock wifi 2>/dev/null || true
  local line sec rest sig ssid out="" n=0
  declare -A seen=()
  while IFS= read -r line; do
    sec="${line##*:}"; rest="${line%:*}"; sig="${rest##*:}"; ssid="${rest%:*}"
    ssid="${ssid//\\:/:}"; ssid="${ssid//\\\\/\\}"
    [[ -n "$ssid" && -z "${seen[$ssid]:-}" && "$sig" =~ ^[0-9]+$ ]] || continue
    seen[$ssid]=1
    out+="$( ((n++)) && echo ,){\"ssid\":$(js "$ssid"),\"signal\":$sig,\"secure\":$([[ -n "$sec" && "$sec" != "--" ]] && echo true || echo false)}"
  done < <(nmcli -t -f SSID,SIGNAL,SECURITY device wifi list --rescan yes 2>/dev/null | sort -t: -k2 -rn)
  echo "[$out]"
}

apply() {
  local extra="${req[lan_extra_ip]:-}" gw="${req[lan_gateway]:-}" dns="${req[lan_dns]:-}"
  local ssid="${req[wifi_ssid]:-}" psk="${req[wifi_password]:-}" country="${req[wifi_country]:-DE}"
  # No wifi_password in the request: keep the saved WLAN's password.
  [[ -v 'req[wifi_password]' ]] || psk="$(nmcli -s -g 802-11-wireless-security.psk con show "$WIFI_CON" 2>/dev/null)"
  dns="${dns// /}"
  # Validate everything before changing anything.
  [[ -z "$extra" ]] || ipv4 "$extra" cidr || { status failed "Additional IP '$extra' is not an address like 192.168.1.50/24."; return 1; }
  [[ -z "$gw" ]] || ipv4 "$gw" || { status failed "Gateway '$gw' is not an IP address."; return 1; }
  local d; for d in ${dns//,/ }; do ipv4 "$d" || { status failed "DNS server '$d' is not an IP address."; return 1; }; done
  [[ "$country" =~ ^[A-Z]{2}$ ]] || { status failed "WLAN country '$country' must be two letters, e.g. DE."; return 1; }
  (( ${#ssid} <= 32 )) || { status failed "WLAN name is longer than 32 characters."; return 1; }
  [[ -z "$psk" ]] || (( ${#psk} >= 8 && ${#psk} <= 63 )) || { status failed "WLAN password must have 8 to 63 characters."; return 1; }
  [[ -z "$ssid" ]] || has_wifi || { status failed "This Pi has no WLAN."; return 1; }

  local con; con="$(eth_con)"
  [[ -n "$con" ]] || { status failed "No network connection for eth0 found."; return 1; }
  local base; base="$(base_ip)" || { status failed "Could not read the laser network address of eth0."; return 1; }
  status busy "Applying network settings..."
  local addrs="$base"; [[ -z "$extra" || "$extra" == "$base" ]] || addrs="$base,$extra"
  if ! nmcli con mod "$con" ipv4.method manual ipv4.addresses "$addrs" ipv4.gateway "$gw" \
         ipv4.dns "${dns//,/ }" ipv4.ignore-auto-dns yes ipv4.route-metric 100; then
    status failed "Could not change the LAN settings."; return 1
  fi
  nmcli device reapply eth0 >/dev/null 2>&1 || nmcli con up "$con" >/dev/null 2>&1 || true   # no cable: applied when plugged in

  nmcli con delete "$WIFI_CON" >/dev/null 2>&1 || true
  local msg="Network settings applied."
  if [[ -n "$ssid" ]]; then
    set_country "$country"
    local args=(con add type wifi ifname wlan0 con-name "$WIFI_CON" ssid "$ssid" connection.autoconnect yes
                ipv4.method auto ipv4.route-metric 600 ipv6.method auto)
    [[ -z "$psk" ]] || args+=(wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$psk")
    nmcli "${args[@]}" >/dev/null || { status failed "Could not save the WLAN settings."; return 1; }
    status busy "Connecting to WLAN '$ssid'..."
    if nmcli --wait 45 con up "$WIFI_CON" >/dev/null 2>&1; then msg="Connected to WLAN '$ssid'."
    else msg="WLAN '$ssid' saved, but not connected (wrong password or out of range?) - it keeps trying."; fi
  fi
  printf 'lan_extra_ip=%s\nlan_gateway=%s\nlan_dns=%s\nwifi_ssid=%s\nwifi_country=%s\n' \
    "$extra" "$gw" "$dns" "$ssid" "$country" > "$CONF"
  status ok "$msg"
}

install -d -m 755 "$STATE"
declare -A req=()
if [[ -f "$REQUEST" ]]; then
  # The request is the daemon's file: read at most 4 KB of it, then remove it.
  load_conf <(head -c 4096 "$REQUEST"); for k in "${!cfg[@]}"; do req[$k]="${cfg[$k]}"; done; cfg=()
  rm -f "$REQUEST"
fi
action="${1:-${req[action]:-status}}"
case "$action" in
  status) status ok "" ;;
  scan)   set_country "${req[wifi_country]:-}"; status busy "Searching for WLANs..."; status ok "" "$(scan)" ;;
  apply)  apply ;;
  init)   # A laptop plugged straight into the Pi without a configured IP
          # (169.254.x.x) reaches it too, as beamcommander.local.
          base_ip >/dev/null || true
          con="$(eth_con)"
          if [[ -n "$con" ]] && nmcli con mod "$con" ipv4.link-local enabled 2>/dev/null; then
            nmcli device reapply eth0 >/dev/null 2>&1 || true
          fi
          status ok "" ;;
  *)      echo "unknown action '$action'"; exit 1 ;;
esac
