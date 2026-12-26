#!/usr/bin/env bash
# Builds laser_daemon for the Raspberry Pi. Runs INSIDE a debian:trixie
# container started by build_daemon.sh (or the release workflow):
# /src = this repo (read-only), /out = where laser_daemon is written.
#
#   ARCH=arm64  native build (container platform linux/arm64) - Pi 3/4/5 with
#               64-bit Raspberry Pi OS
#   ARCH=armhf  cross build with Debian's arm-linux-gnueabihf toolchain (ARMv7,
#               hard float) - Pi 2/3/4/5 with 32-bit Raspberry Pi OS. Runs in
#               an arm64 or amd64 container, no emulation needed.
#
# libstdc++/libgcc are linked statically; the remaining shared libraries
# (libc, libusb, libudev) are part of Raspberry Pi OS Lite.
set -euxo pipefail
ARCH="${ARCH:?set ARCH=arm64 or ARCH=armhf}"
export DEBIAN_FRONTEND=noninteractive
host="$(dpkg --print-architecture)"
cmake_cross=()
if [[ "$ARCH" == "$host" ]]; then
  apt-get update -qq
  apt-get install -y -qq build-essential cmake ninja-build git pkg-config libusb-1.0-0-dev ca-certificates >/dev/null
  STRIP=strip
else
  triplet="$(case "$ARCH" in armhf) echo arm-linux-gnueabihf;; arm64) echo aarch64-linux-gnu;; *) exit 1;; esac)"
  dpkg --add-architecture "$ARCH"
  apt-get update -qq
  apt-get install -y -qq "crossbuild-essential-$ARCH" cmake ninja-build git pkg-config \
    "libusb-1.0-0-dev:$ARCH" ca-certificates >/dev/null
  export PKG_CONFIG_LIBDIR="/usr/lib/$triplet/pkgconfig:/usr/share/pkgconfig"
  cmake_cross=(-DCMAKE_SYSTEM_NAME=Linux
               -DCMAKE_SYSTEM_PROCESSOR="$(case "$ARCH" in armhf) echo arm;; arm64) echo aarch64;; esac)"
               -DCMAKE_C_COMPILER="$triplet-gcc" -DCMAKE_CXX_COMPILER="$triplet-g++")
  # No CMAKE_FIND_ROOT_PATH: Debian's multiarch libraries (/usr/lib/$triplet)
  # are found through the library architecture CMake reads from the compiler.
  STRIP="$triplet-strip"
fi
git clone -q --depth=1 https://github.com/sebleedelisle/libera-laser.git /libera
(cd /libera && git submodule update --init --recursive -q)
cp -r /src/backend /work
cmake -S /work -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DLIBERA_DIR=/libera \
  "${cmake_cross[@]}" -DCMAKE_EXE_LINKER_FLAGS="-static-libstdc++ -static-libgcc"
cmake --build /build -j"$(nproc)"
cp /build/laser_daemon /out/
"$STRIP" /out/laser_daemon
file /out/laser_daemon 2>/dev/null || true
readelf -hd /out/laser_daemon | grep -E 'Machine|NEEDED'
