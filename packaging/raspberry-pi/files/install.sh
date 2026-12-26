#!/bin/bash
# Installs or updates BeamCommander3 from the folder this script is in: the
# boot partition's bc3/ on first boot (run by cloud-init), or a release
# package unpacked by beamcommander3-update.sh (update from the web UI).
# Safe to run again: sudo bash /boot/firmware/bc3/install.sh
# Existing app data in /var/lib/beamcommander3 is never overwritten. The
# previously installed version is kept in /opt/beamcommander3.old.
set -euxo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
APP=/opt/beamcommander3
DATA=/var/lib/beamcommander3/BeamCommander3
SYSTEM=/var/lib/beamcommander3/system        # requests written by the daemon
SYSTEM_STATE=/var/lib/beamcommander3-system  # root only: status, network, downloads

id beamcommander >/dev/null 2>&1 || \
  useradd --system --home-dir /var/lib/beamcommander3 --shell /usr/sbin/nologin --groups plugdev beamcommander

# Stage the new version next to the running one, then swap (short downtime,
# and a failed copy leaves the installed version untouched).
rm -rf "$APP.new"; install -d "$APP.new"
install -m 755 "$SRC/laser_daemon" "$SRC/beamcommander3-health.sh" "$SRC/beamcommander3-update.sh" \
  "$SRC/beamcommander3-network.sh" "$APP.new/"
cp -r "$SRC/frontend_dist" "$APP.new/"
# Seeds, copied into the data dir by the daemon if missing there.
cp "$SRC/cues.json" "$SRC/magic_touch.json" "$SRC/midi_map.json" "$APP.new/"
# ILDA files the cues play - the daemon copies missing ones into the data dir.
cp -r "$SRC/ilda" "$APP.new/" 2>/dev/null || true
cp "$SRC/LICENSE-HERSHEY.txt" "$SRC/VERSION" "$APP.new/" 2>/dev/null || true

systemctl stop beamcommander3 2>/dev/null || true
rm -rf "$APP.old"
[ ! -d "$APP" ] || mv "$APP" "$APP.old"
mv "$APP.new" "$APP"

install -d "$DATA"
install -d -m 700 "$SYSTEM"   # may hold a WLAN password for a moment
install -d -m 755 "$SYSTEM_STATE"
for f in "$SRC"/data/*.json; do
  [ -e "$DATA/$(basename "$f")" ] || cp "$f" "$DATA/"
done
chown -R beamcommander:beamcommander /var/lib/beamcommander3

install -m 644 "$SRC"/beamcommander3.service "$SRC"/beamcommander3-health.service \
  "$SRC"/beamcommander3-health.timer "$SRC"/beamcommander3-update.service \
  "$SRC"/beamcommander3-update.path "$SRC"/beamcommander3-network.service \
  "$SRC"/beamcommander3-network.path /etc/systemd/system/
install -D -m 644 "$SRC/60-beamcommander3-dacs.rules" /etc/udev/rules.d/60-beamcommander3-dacs.rules
udevadm control --reload || true

systemctl daemon-reload
systemctl enable ssh beamcommander3 beamcommander3-health.timer beamcommander3-update.path beamcommander3-network.path
systemctl restart beamcommander3
systemctl start ssh beamcommander3-health.timer beamcommander3-update.path beamcommander3-network.path

# Record the laser network address (always kept by the network setup) and
# add a link-local address to eth0 - first install only.
[ -s "$SYSTEM_STATE/base-ip" ] || "$APP/beamcommander3-network.sh" init || true

# First boot only (run from the boot partition): skip cloud-init on later
# boots (faster start).
if [ "$SRC" = /boot/firmware/bc3 ] && [ -d /etc/cloud ]; then
  touch /etc/cloud/cloud-init.disabled
fi
echo "BeamCommander3 $(cat "$APP/VERSION" 2>/dev/null || echo '') installed."
