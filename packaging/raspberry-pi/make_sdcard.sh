#!/usr/bin/env bash
# Writes a ready-to-boot BeamCommander3 SD card for a Raspberry Pi on macOS -
# see README.md in this folder.
#
#   packaging/raspberry-pi/make_sdcard.sh disk4 5    # Pi 5 (also 3, 4): 64-bit
#   packaging/raspberry-pi/make_sdcard.sh disk4 2    # Pi 2 Model B: 32-bit
#
# The second argument is the Pi model (2, 3, 4 or 5; default 2). Pi 2 gets
# 32-bit Raspberry Pi OS Lite (armhf), Pi 3/4/5 the 64-bit one (arm64).
#
# 1. syncs the current user data (app data dir -> backend/), so the
#    card gets exactly the settings in use on this Mac,
# 2. downloads + verifies Raspberry Pi OS Lite (cached in $BC3_PI_WORK),
# 3. builds laser_daemon for the Pi (build_daemon.sh) if not built yet and the
#    frontend,
# 4. writes the image to the card (asks for confirmation + sudo password),
# 5. adds the first-boot setup to the boot partition: user + password,
#    static IP on the laser network, and bc3/ (the app, installed by
#    files/install.sh). Everything else (second LAN address, gateway, WLAN
#    for internet/updates) is set in the web UI's quick setup on first open.
#
# Env: PI_USER (default bc3), PI_PASSWORD (asked if unset),
#      PI_IP (default 10.10.10.40/24) - eth0 on the laser network,
#      BC3_PI_WORK (default ~/bc3-pi), REBUILD=1 forces a daemon rebuild.
set -euo pipefail
DISK="${1:?usage: make_sdcard.sh diskN [2|3|4|5]   (see: diskutil list external)}"
MODEL="${2:-2}"
case "$MODEL" in
  2)     ARCH=armhf ;;
  3|4|5) ARCH=arm64 ;;
  *) echo "unknown Pi model '$MODEL' - use 2, 3, 4 or 5"; exit 1 ;;
esac
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
WORK="${BC3_PI_WORK:-$HOME/bc3-pi}"
IMG_DATE=2026-10-06
IMG_NAME="$IMG_DATE-raspios-trixie-$ARCH-lite"
IMG_URL="https://downloads.raspberrypi.com/raspios_lite_$ARCH/images/raspios_lite_$ARCH-$IMG_DATE/$IMG_NAME.img.xz"
PI_USER="${PI_USER:-bc3}"
PI_IP="${PI_IP:-10.10.10.40/24}"
[[ "$PI_IP" == */* ]] || PI_IP="$PI_IP/24"
echo "[pi] Raspberry Pi $MODEL: Raspberry Pi OS Lite $ARCH ($IMG_DATE), eth0 ${PI_IP}"

# ── Target disk: only an external, removable disk ──────────────────────────
info="$(diskutil info "$DISK")"
grep -q "Device Location: *External" <<<"$info" || { echo "$DISK is not external - abort"; exit 1; }
grep -q "Removable Media: *Removable" <<<"$info" || { echo "$DISK is not removable - abort"; exit 1; }
diskutil list "$DISK"
read -r -p "ERASE everything on $DISK? Type the disk name to confirm: " answer
[[ "$answer" == "$DISK" ]] || { echo "not confirmed - abort"; exit 1; }
if [[ -z "${PI_PASSWORD:-}" ]]; then
  read -r -s -p "Password for Pi user '$PI_USER': " PI_PASSWORD; echo
fi
[[ -n "$PI_PASSWORD" ]] || { echo "empty password - abort"; exit 1; }

# ── Current settings into the repo ─────────────────────────────────────────
bash "$REPO/packaging/sync_default_data.sh"

# ── Image ──────────────────────────────────────────────────────────────────
mkdir -p "$WORK/image"
IMG="$WORK/image/$IMG_NAME.img"
if [[ ! -f "$IMG" ]]; then
  (cd "$WORK/image"
   curl -fL# -O "$IMG_URL" -O "$IMG_URL.sha256"
   shasum -a 256 -c "$IMG_NAME.img.xz.sha256"
   xz -dk -T0 "$IMG_NAME.img.xz")
fi

# ── Daemon + frontend ──────────────────────────────────────────────────────
DAEMON="$WORK/out/$ARCH/laser_daemon"
[[ -x "$DAEMON" && -z "${REBUILD:-}" ]] || bash "$HERE/build_daemon.sh" "$ARCH"
(cd "$REPO/frontend" && npm run build --silent)

# ── Boot partition payload ─────────────────────────────────────────────────
STAGE="$WORK/boot"
rm -rf "$STAGE"; mkdir -p "$STAGE"
touch "$STAGE/ssh"
echo "$PI_USER:$(openssl passwd -6 "$PI_PASSWORD")" > "$STAGE/userconf.txt"
cp "$HERE/boot/user-data" "$STAGE/"
bash "$HERE/make_payload.sh" "$DAEMON" "$STAGE/bc3"

# cloud-init network config (netplan v2, NetworkManager): eth0 static on the
# laser network, no gateway. More (a second LAN address, gateway, WLAN for
# internet) is set up in the web UI's quick setup on first open.
cat > "$STAGE/network-config" <<EOF
# BeamCommander3: static IP on the laser network (written by make_sdcard.sh).
network:
  version: 2
  renderer: NetworkManager
  ethernets:
    eth0:
      dhcp4: false
      dhcp6: false
      addresses: [$PI_IP]
      optional: true
EOF

# ── Write the card ─────────────────────────────────────────────────────────
echo "[pi] writing image to /dev/r$DISK (a few minutes)..."
# write_image.py instead of dd: macOS remounts the card's partitions mid-write
# ("Resource busy"); it locks the device, writes the partition table last,
# retries after unmounting, and verifies the card by reading it back.
# SUDO_ASKPASS set (e.g. to a password dialog helper): sudo asks through it.
sudo ${SUDO_ASKPASS:+-A} /usr/bin/python3 -I "$HERE/write_image.py" "$IMG" "$DISK"
diskutil mountDisk "/dev/$DISK" || true
BOOT=/Volumes/bootfs
for _ in $(seq 1 20); do [[ -d "$BOOT" ]] && break; sleep 1; done
[[ -d "$BOOT" ]] || { echo "boot partition did not mount - abort"; exit 1; }
cp "$STAGE"/{ssh,userconf.txt,user-data,network-config} "$BOOT/"
cp -R "$STAGE/bc3" "$BOOT/"
find "$BOOT" -name '._*' -delete 2>/dev/null || true
sync
diskutil eject "/dev/$DISK"
echo "[pi] done - put the card into the Pi and power it up."
echo "     UI: http://${PI_IP%/*}:8000   SSH: ssh $PI_USER@${PI_IP%/*}"
