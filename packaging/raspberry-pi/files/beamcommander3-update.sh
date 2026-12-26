#!/bin/bash
# Checks for / installs the newest BeamCommander3 release from GitHub.
#
# The web UI asks for it: the laser daemon (unprivileged) writes "check" or
# "install" to /var/lib/beamcommander3/system/update-request,
# beamcommander3-update.path notices the file and starts
# beamcommander3-update.service, which runs this script as root. Progress
# goes to /var/lib/beamcommander3-system/update-status.json (served by the
# daemon in GET /api/system). By hand:  sudo /opt/beamcommander3/beamcommander3-update.sh install
#
# An install downloads beamcommander3-pi-<arch>.tar.gz of the latest
# release, checks its SHA-256, unpacks it and runs its install.sh (app data
# is kept; the previous version stays in /opt/beamcommander3.old).
#
# Everything is inside main(), so bash has read the whole script before
# install.sh replaces /opt/beamcommander3 (where this file lives).
main() {
  set -uo pipefail
  # BC3_GITHUB: other server with GitHub's URL layout (testing).
  local repo="${BC3_GITHUB:-https://github.com}/${BC3_REPO:-oliverbyte/beamcommander3}"
  local request=/var/lib/beamcommander3/system/update-request
  local state=/var/lib/beamcommander3-system
  local app=/opt/beamcommander3
  local action="${1:-}"
  if [[ -z "$action" ]]; then
    # The request file is the daemon's: read a few bytes, no more.
    action="$(head -c 16 "$request" 2>/dev/null | tr -cd 'a-z')"
    rm -f "$request"
  fi
  [[ "$action" == check || "$action" == install ]] || { echo "nothing to do ('$action')"; return 0; }

  install -d -m 755 "$state"
  installed="$(tr -cd 'A-Za-z0-9._+-' < "$app/VERSION" 2>/dev/null)"
  latest=""
  local arch; arch="$(dpkg --print-architecture)"
  local asset="beamcommander3-pi-$arch.tar.gz"

  status busy "Looking for the latest release on GitHub..."
  latest="$(curl -fsSI --max-time 20 "$repo/releases/latest" 2>/dev/null \
            | tr -d '\r' | sed -n 's#^[Ll]ocation: .*/releases/tag/##p' | tr -cd 'A-Za-z0-9._+-')"
  if [[ -z "$latest" ]]; then
    status failed "GitHub is not reachable - the Pi needs an internet connection (WLAN or a gateway on its network, see the Raspberry Pi guide)."
    return 1
  fi
  if [[ "$action" == check ]]; then
    if [[ "$latest" == "$installed" ]]; then status up_to_date "Up to date."
    else status available "Version $latest is available."; fi
    return 0
  fi

  local work="$state/download"
  rm -rf "$work"; mkdir -p "$work"
  local url="$repo/releases/download/$latest/$asset"
  status busy "Downloading $latest..."
  if ! curl -fsSL --retry 3 --max-time 600 -o "$work/$asset" "$url" \
     || ! curl -fsSL --retry 3 --max-time 60 -o "$work/$asset.sha256" "$url.sha256"; then
    status failed "Download failed: release $latest has no Raspberry Pi package ($asset), or the connection broke."
    return 1
  fi
  if ! (cd "$work" && sha256sum -c --status "$asset.sha256"); then
    status failed "Download is damaged (SHA-256 mismatch) - nothing installed."
    return 1
  fi
  if ! tar -xzf "$work/$asset" -C "$work" || [[ ! -f "$work/bc3/install.sh" ]]; then
    status failed "Package $asset could not be unpacked - nothing installed."
    return 1
  fi

  status busy "Installing $latest - the lasers go dark for a moment..."
  if ! bash "$work/bc3/install.sh" > "$state/update-install.log" 2>&1; then
    # install.sh swaps the app folder in one step; if it failed after that,
    # put the previous version back.
    if [[ ! -x "$app/laser_daemon" && -d "$app.old" ]]; then
      rm -rf "$app"; mv "$app.old" "$app"
    fi
    systemctl start beamcommander3 || true
    local now; now="$(tr -cd 'A-Za-z0-9._+-' < "$app/VERSION" 2>/dev/null)"
    if [[ "$now" == "$latest" ]]; then installed="$now"; local kept="$latest is installed, but a setup step failed - see $state/update-install.log"
    else local kept="previous version kept"; fi
    status failed "Installing $latest failed ($(tail -n 1 "$state/update-install.log")) - $kept."
    return 1
  fi
  rm -rf "$work"
  installed="$(tr -cd 'A-Za-z0-9._+-' < "$app/VERSION" 2>/dev/null)"
  for _ in $(seq 1 30); do
    curl -fs -o /dev/null --max-time 2 http://127.0.0.1:8000/api/state && break
    sleep 1
  done
  status done "Updated to $installed."
}

# status <state> <message> - state: busy | available | up_to_date | done | failed
status() {
  local msg; msg="$(printf '%s' "$2" | tr -d '"\\' | tr '\n\t' '  ')"
  printf '{"state":"%s","message":"%s","installed":"%s","latest":"%s","time":%s}\n' \
    "$1" "$msg" "$installed" "$latest" "$(date +%s)" > /var/lib/beamcommander3-system/update-status.json.tmp
  mv -f /var/lib/beamcommander3-system/update-status.json.tmp /var/lib/beamcommander3-system/update-status.json
  echo "[update] $1: $msg"
}

main "$@"; exit
