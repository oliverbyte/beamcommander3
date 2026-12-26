#!/usr/bin/env bash
# Assembles the Raspberry Pi app package ("bc3" folder): laser_daemon, the
# built frontend, first-run data, the systemd units and install.sh. Used for
# the SD card (make_sdcard.sh copies it onto the boot partition) and for the
# release asset beamcommander3-pi-<arch>.tar.gz the Pi's web UI updates from
# (.github/workflows/release.yml, files/beamcommander3-update.sh).
#
#   make_payload.sh <laser_daemon> <out dir> [version]
#
# Build the frontend first (cd frontend && npm run build).
set -euo pipefail
DAEMON="${1:?usage: make_payload.sh <laser_daemon> <out dir> [version]}"
OUT="${2:?usage: make_payload.sh <laser_daemon> <out dir> [version]}"
VERSION="${3:-local-$(git -C "$(dirname "$0")" rev-parse --short HEAD 2>/dev/null || echo build)}"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
[[ -d "$REPO/frontend/dist" ]] || { echo "frontend/dist missing - run npm run build in frontend/"; exit 1; }

rm -rf "$OUT"; mkdir -p "$OUT/data"
cp "$HERE"/files/* "$OUT/"
cp "$DAEMON" "$OUT/laser_daemon"
cp -R "$REPO/frontend/dist" "$OUT/frontend_dist"
# First-run seeds next to the binary (like the desktop releases) ...
cp "$REPO"/backend/{cues,magic_touch,midi_map,lasers,settings}.json "$OUT/"
cp -R "$REPO/backend/ilda" "$OUT/ilda"   # ILDA files the cues play
cp "$REPO/backend/fonts/hershey/LICENSE-HERSHEY.txt" "$OUT/"   # required with the embedded fonts
# ... and the complete data set for the Pi's data directory (only copied
# where a file doesn't exist yet - an update never overwrites user data).
cp "$REPO"/backend/{cues,magic_touch,lasers,settings}.json "$OUT/data/"
echo "$VERSION" > "$OUT/VERSION"
chmod +x "$OUT"/*.sh "$OUT/laser_daemon"
