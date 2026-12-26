#!/usr/bin/env bash
# Builds laser_daemon for the Raspberry Pi in Docker (docker_build.sh, a few
# minutes on Apple Silicon: arm64 builds natively, armhf is cross-compiled -
# no emulation either way).
#
#   packaging/raspberry-pi/build_daemon.sh arm64   # Pi 3/4/5, 64-bit OS
#   packaging/raspberry-pi/build_daemon.sh armhf   # Pi 2 (and newer), 32-bit OS
#
# Output: $BC3_PI_WORK/out/<arch>/laser_daemon (default work dir ~/bc3-pi,
# outside the repo).
set -euo pipefail
ARCH="${1:?usage: build_daemon.sh arm64|armhf}"
[[ "$ARCH" == arm64 || "$ARCH" == armhf ]] || { echo "unknown arch '$ARCH' (arm64 or armhf)"; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
WORK="${BC3_PI_WORK:-$HOME/bc3-pi}"
OUT="$WORK/out/$ARCH"
mkdir -p "$OUT"
# The build container runs as the host's architecture where possible
# (arm64 on Apple Silicon, amd64 on Intel); docker_build.sh cross-compiles
# whatever that isn't.
case "$(uname -m)" in x86_64|amd64) HOST=amd64 ;; *) HOST=arm64 ;; esac
echo "[pi] building laser_daemon for $ARCH (log: $OUT/build.log)..."
docker run --rm --platform "linux/$HOST" -e ARCH="$ARCH" \
  -v "$REPO:/src:ro" -v "$OUT:/out" -v "$HERE:/scripts:ro" \
  debian:trixie bash /scripts/docker_build.sh > "$OUT/build.log" 2>&1 \
  || { tail -30 "$OUT/build.log"; exit 1; }
echo "[pi] built $OUT/laser_daemon"
