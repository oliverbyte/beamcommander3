# BeamCommander3 on a Raspberry Pi (standalone)

Turns a Raspberry Pi into a standalone BeamCommander3 box: it boots, starts
the laser daemon on its own and serves the UI to any browser on the laser
network. Works on a Raspberry Pi 5, 4, 3 (64-bit Raspberry Pi OS) and a
Raspberry Pi 2 Model B v1.1 (32-bit).

| | |
|---|---|
| OS | Raspberry Pi OS Lite (Trixie), 2026-10-06: 64-bit (arm64) for Pi 3/4/5, 32-bit (armhf) for Pi 2 |
| Network | `eth0` static `10.10.10.40/24`, no gateway, plus a link-local address; second LAN address and/or WLAN set in the quick setup |
| Hostname | `beamcommander` (`beamcommander.local` via mDNS) |
| UI | http://10.10.10.40:8000 |
| Login | SSH/console, user `bc3` (password chosen when writing the card), sudo |
| Daemon | `/opt/beamcommander3/laser_daemon`, systemd `beamcommander3.service` |
| Data | `/var/lib/beamcommander3/BeamCommander3/` (on the SD card, persistent) |
| Setup | quick setup on first open of the UI; later menu **System** (Network, Software update) |

## Write a card (macOS)

```sh
diskutil list external                          # find the SD card, e.g. disk4
packaging/raspberry-pi/make_sdcard.sh disk4 5   # Raspberry Pi 5
```

The second argument is the Pi model: `5`, `4` or `3` write the 64-bit
system, `2` (the default) the 32-bit one. The script asks you to type the
disk name to confirm the erase, asks for the Pi user's password, then:

1. runs `packaging/sync_default_data.sh`, so the card gets the settings
   currently in use on this Mac: cues, Magic Touch layout, lasers and Beam
   settings (`backend/*.json`),
2. downloads and verifies the Raspberry Pi OS image (cached in `~/bc3-pi`),
3. builds `laser_daemon` for the Pi in Docker (`build_daemon.sh`, a few
   minutes the first time; `REBUILD=1` forces a rebuild after backend
   changes) and the frontend,
4. writes the image and copies the first-boot setup onto the boot partition.

Needs Docker Desktop, Node.js, `xz`.

Optional: `PI_IP=10.10.20.5/24` gives the Pi a different laser network
address (default `10.10.10.40/24`).

## First boot

The Pi runs headless - no screen or keyboard needed. The first boot takes a
few minutes. cloud-init sets the hostname and the network, `userconf.txt` creates the user, and `files/install.sh` (run from
`/boot/firmware/bc3/`, log in `bc3/install.log` on the boot partition)
installs the daemon, copies the data files into the data directory and
enables the services. Afterwards cloud-init is switched off, so later boots
are quicker.

## Connect and quick setup

Plug the Pi into the laser network (switch), or straight into a laptop with
a LAN cable, and open **http://10.10.10.40:8000**. The laptop needs an
address in the same network, e.g. `10.10.10.10`, subnet mask
`255.255.255.0`, no router (macOS: System Settings → Network → Ethernet →
Details → TCP/IP → Configure IPv4: Manually). A laptop left on automatic
(169.254.x.x after a while without DHCP) reaches the Pi too, at
**http://beamcommander.local:8000**.

The first time the UI is opened, a **quick setup** asks how the box should
be connected besides the laser network. The laser network address
(10.10.10.40) always stays - whatever is set here, the box stays reachable
on it for the show:

- **Additional IP address on the LAN**: a second static address on the same
  Ethernet port (e.g. `192.168.1.50/24`), optionally with gateway and DNS
  server - for a venue network with internet access.
- **Join a WLAN**: the Pi (3/4/5) connects to a WLAN as a client (DHCP) for
  internet access, while the show keeps running on the isolated laser
  network over Ethernet. **Search** lists the WLANs in range.

**Apply network settings** applies them right away (shows the addresses and
whether the internet is reachable); **Finish** or **Skip** closes the quick
setup for good. Change it any time later: menu **System** → **Network**.

How it works: the daemon runs without root rights; it writes the request to
`/var/lib/beamcommander3/system/network-request`, and
`beamcommander3-network.path` starts the root service
`beamcommander3-network.service` (`/opt/beamcommander3/beamcommander3-network.sh`),
which applies it with NetworkManager (`nmcli`): eth0's connection gets the
laser address plus the additional one, the WLAN is the connection
`bc3-wifi`. Result in `/var/lib/beamcommander3-system/network-status.json`,
log: `journalctl -u beamcommander3-network`. On the console: `sudo nmtui`.

## Running

- `beamcommander3.service` starts at boot and restarts 2 s after any crash,
  without ever giving up (`Restart=always`, `StartLimitIntervalSec=0`).
- `beamcommander3-health.timer` checks every 30 s that the daemon answers
  HTTP and restarts it if it hangs.
- The daemon always starts blacked out, even with lasers armed.
- Every change made in the UI (cues, lasers, zones, masks, Magic Touch
  layout, Beam settings) is saved to the data directory on the SD card. The
  current look itself (faders on screen) is not saved, same as on the desktop.
- MIDI is not available on the Pi (the daemon's MIDI support is macOS only).

```sh
ssh bc3@10.10.10.40
systemctl status beamcommander3
journalctl -u beamcommander3 -f
```

## Update the app

### From the web UI

Open **System** in the menu (only shown on the Pi) and go to **Software
update**: it shows the
installed version. The Pi needs internet for it (quick setup / **Network**:
WLAN or an additional LAN address with gateway). **Check for update** asks
GitHub for the latest release;
**Install** downloads its Raspberry Pi package
(`beamcommander3-pi-arm64.tar.gz` or `-armhf`, matching the Pi's system),
checks its SHA-256 and installs it. BeamCommander3 restarts (the lasers go
dark for up to a minute) and the page reloads with the new version. Cues,
lasers, zones, masks, Magic Touch and Beam settings are kept.

How it works: the daemon runs without root rights, so it only writes a
request file (`/var/lib/beamcommander3/system/update-request`);
`beamcommander3-update.path` sees it and starts
`beamcommander3-update.service`, which runs
`/opt/beamcommander3/beamcommander3-update.sh` as root. Its progress is in
`/var/lib/beamcommander3-system/update-status.json` (shown in the UI) and
`journalctl -u beamcommander3-update`.

The same from SSH:

```sh
sudo /opt/beamcommander3/beamcommander3-update.sh check     # or: install
```

**Go back to the previous version** (kept in `/opt/beamcommander3.old`):

```sh
sudo systemctl stop beamcommander3
sudo mv /opt/beamcommander3 /opt/beamcommander3.bad && sudo mv /opt/beamcommander3.old /opt/beamcommander3
sudo systemctl start beamcommander3
```

### Without internet (from a Mac)

Build the package on the Mac and install it over the laser network. Existing
data files are never overwritten:

```sh
packaging/raspberry-pi/build_daemon.sh arm64          # armhf for a Pi 2
(cd frontend && npm run build)
packaging/raspberry-pi/make_payload.sh ~/bc3-pi/out/arm64/laser_daemon ~/bc3-pi/pkg/bc3
scp -r ~/bc3-pi/pkg/bc3 bc3@10.10.10.40:/tmp/
ssh -t bc3@10.10.10.40 'sudo bash /tmp/bc3/install.sh'
```
