# BeamCommander3

A laser show controller you run on your own laptop: it drives a real laser
projector and gives you a live web page to control shapes, colors, movement,
color effects, and "cues" (saved looks you can jump back to instantly, including
ILDA show files dropped straight onto a cue) — with dedicated views and
touch-friendly faders and buttons. The official ILDA test patterns help you
tune your scanners. An optional USB
MIDI controller or foot pedal adds hands-on control too.

You don't need to know how to code to use it — see
["Using the show"](#using-the-show-no-coding-needed) below. If you're
curious how it's built, or want to modify it, the rest of this file and
[DEVELOPER.md](DEVELOPER.md) cover the technical side.

> **⚠️ Experimental project, hobby use only.** BeamCommander3 is under active,
> early-stage development. It has not been hardened, audited, or tested for
> unattended/professional/production use — treat it as a hobbyist tool for
> personal projects, not as production show-control software, and always
> supervise any real laser hardware it drives (see the safety section below).

## Screenshots

<p align="center">
   <img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-background.png" alt="Three laser sources rendering a saved test cue in the live preview" width="820">
</p>

<table>
<tr>
<td width="50%"><img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-settings.png" alt="Shapes view with labeled icons and touch-friendly faders"></td>
<td width="50%"><img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-cues.png" alt="Cues panel"></td>
</tr>
<tr>
<td width="50%"><img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-zoning.png" alt="Zoning panel"></td>
<td width="50%"><img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-lasers.png" alt="Lasers panel"></td>
</tr>
<tr>
<td colspan="2" align="center"><img src="https://oliverbyte.github.io/beamcommander3/img/screenshot-magictouch.png" alt="Magic Touch: a custom live control surface" width="50%"></td>
</tr>
</table>

## ⚠️ Safety warning: lasers can cause permanent eye injury and are heavily regulated

**Read this before connecting any real laser projector.** This software can
drive a real laser at full power the instant a laser is armed with
Blackout off — a moment of misconfiguration (wrong shape/position, an
unintended full-screen circle at max brightness, a beam left pointed at
head height, etc.) can cause **permanent eye damage or blindness**, in the
audience or to yourself, faster than a blink reflex can protect you.
Class 3B/4 laser projectors (the kind used for shows) are not toys:

- **Never look directly into the beam or aperture**, at any brightness,
  from any distance you'd expect to be safe with a flashlight or torch.
- **Never point the beam at people's eye level** unless the specific unit,
  optics, and installation are professionally certified for full-audience
  scanning (this typically requires beam attenuation, scan-fail
  interlocks, and a variance/registration with the relevant safety
  authority — e.g. FDA/CDRH in the US, or the equivalent in your country).
  Most hobbyist/DIY rigs are **not** certified for this and must be rigged
  well above head height with the beam angled so it can never sweep across
  an occupied area.
- **Test and calibrate (including the Zoning panel) with the beam aimed at
  a wall, floor, or dedicated beam dump** — never at a person, mirror, or
  reflective/glossy surface that could redirect it unexpectedly.
- **This software's safety defaults and features (`Blackout` on, brightness
  gate, safety masks) are conveniences, not certified safety interlocks.** They're ordinary
  software flags — a bug, a crash, a network hiccup, or an unexpected
  hardware/firmware quirk could leave the beam on or reset a setting.
  Never treat "Blackout is on" as a substitute for physically pointing the
  projector somewhere safe, an emergency-stop you can reach instantly, and
  a competent operator watching the beam at all times while it's armed.
- **Know and follow your local laws and regulations** for laser show
  operation, output power limits, venue permits/notifications, and
  operator certification — these vary significantly by country/region and
  are the operator's responsibility, not something this software can
  check or enforce for you.
- If you are not already experienced with laser show safety, get trained
  by a qualified professional (e.g. through the
  [International Laser Display Association](https://ilda.com/)) before
  operating real laser hardware with this or any other control software.

The authors and contributors of this project provide this software "as is",
without warranty of any kind, and accept no liability for any injury,
damage, or legal consequence arising from its use — see [LICENSE](LICENSE).
You are solely responsible for the safe operation of any laser hardware you
connect to it.

## History

BeamCommander3 is the third generation of a laser-show controller originally
built as **BeamCommander**, an [openFrameworks](https://openframeworks.cc/)
(C++ creative-coding framework, "ofx" for short) application. That version
worked, but every change meant recompiling a full openFrameworks project,
and the laser output, the UI, and the MIDI/OSC control layer were all
tangled together in one big app.

This rewrite keeps the parts that worked well from the original — the exact
Akai APC40 mkII MIDI mapping, the response-curve/smoothing math, the flash
and cue behavior — and drops openFrameworks entirely. The laser output now
talks directly to [libera-laser](https://github.com/sebleedelisle/libera-laser),
a small, focused C++ library just for driving laser hardware (Ether Dream,
Helios, LaserCube, and others). The control surface is a normal web page
(Vue 3 + Three.js) served over plain HTTP/WebSocket, so it opens in any
browser and can be styled or extended without touching any C++ at all. The
result is one small backend program plus one web page — no openFrameworks
project, no IDE-specific build system, nothing except a C++ compiler and
Node.js.

## Installing

Grab the latest build from the [Releases page](../../releases) — no
compiler, Node.js, or source checkout needed.

### macOS

1. Download the `.dmg` from the latest release.
2. Open it, drag **BeamCommander3** into **Applications**.
3. Open it from Applications. It's not notarized (no Apple Developer ID),
   so the first time macOS will refuse it as "from an unidentified
   developer" — right-click the app and choose **Open** once to approve it
   (only needed the first time).
4. A browser tab opens automatically at `http://localhost:8000` once the
   backend is ready — that page is the remote control.

### Windows

1. Download `BeamCommander3-Setup.exe` from the latest release and run it.
   It's not code-signed, so SmartScreen may warn — click **More info** →
   **Run anyway**.
2. Installs to your user profile (no admin rights needed), adds Start
   Menu/optional desktop shortcuts, and offers to launch the app right
   after install.
3. A browser tab opens automatically at `http://localhost:8000`.

### Raspberry Pi (standalone box)

A Raspberry Pi (5, 4, 3 or 2 Model B) can run BeamCommander3 on its own: it
boots straight into the laser daemon (restarted automatically after a crash)
and serves the UI at `http://10.10.10.40:8000` to any phone, tablet or laptop
on the laser network. It runs headless: plug it into the laser network or
straight into a laptop and open the UI. Write the SD card from a Mac with
`packaging/raspberry-pi/make_sdcard.sh disk4 5` (the last argument is the Pi
model; needs Docker); see
[packaging/raspberry-pi/README.md](packaging/raspberry-pi/README.md). On the
first open, a quick setup can add a second LAN address or a WLAN for
internet access (the laser network address always stays); with internet the
Pi updates itself to the latest release with one click: menu **System** →
**Software update**. There is no MIDI on the Pi.

### Updating: save and load your settings

Your settings are plain JSON files in one folder, separate from the app:

| File | Contents |
|---|---|
| `cues.json` | your cues |
| `ilda/` (folder) | the ILDA files your cues play |
| `magic_touch.json` | your Magic Touch layout |
| `lasers.json` | your lasers: IP, armed, zones, masks |
| `settings.json` | Beam settings (scan rate, output latency, dot timing) |
| `midi_map.json` | MIDI mapping |

| System | Settings folder | How to open it |
|---|---|---|
| macOS | `~/Library/Application Support/BeamCommander3` | Finder → **Go → Go to Folder…**, paste the path |
| Windows | `%APPDATA%\BeamCommander3` | paste the path into the File Explorer address bar |
| Linux | `~/.config/BeamCommander3` (or `$XDG_CONFIG_HOME/BeamCommander3` if set) | file manager: **Ctrl+H** shows the hidden `.config` folder |
| Raspberry Pi | `/var/lib/beamcommander3/BeamCommander3` (on the Pi) | over the network, see below |

Installing a newer version (or uninstalling the old one first) never touches
this folder, so your settings carry over automatically. A new version's
built-in example cues/layout are only used for files that don't exist in the
folder yet.

How to quit BeamCommander3 (needed before restoring files - the running app
keeps the settings in memory and would overwrite restored files on the next
change):

- **macOS:** right-click the BeamCommander3 icon in the Dock → **Quit**.
- **Windows:** close the `laser_daemon` console window (or end
  `laser_daemon.exe` in Task Manager).
- **Linux / from source:** press **Ctrl-C** in the terminal running `./start.sh`.

#### On a computer (macOS, Windows, Linux)

- **Save (back up), e.g. before updating:** quit BeamCommander3, copy the
  whole `BeamCommander3` settings folder somewhere safe (another folder, a USB
  stick).
- **Load (restore), after updating or on another computer:** quit
  BeamCommander3, copy the saved `.json` files and the `ilda` folder into the
  settings folder (replace the existing ones), start BeamCommander3 again.
- **Use a new version's defaults for one file:** quit, delete that file
  (e.g. `cues.json`), start again - it's recreated from the built-in defaults.

#### On a Raspberry Pi

Updating only the app on a running Pi (menu **System** → **Software
update**, or see [packaging/raspberry-pi/README.md](packaging/raspberry-pi/README.md))
keeps its settings, but
writing a new SD card erases them - save them first and load them back
afterwards. Run these from any computer on the laser network, in a terminal
(macOS/Linux: Terminal, Windows 10/11: PowerShell or Command Prompt - `ssh`
and `scp` are built in). Pi at 10.10.10.40, user `bc3`; the commands ask for
the Pi's password.

Save - copies the Pi's settings folder into a folder `BeamCommander3` in the
terminal's current folder (your home folder unless you `cd` elsewhere):

```sh
scp -r bc3@10.10.10.40:/var/lib/beamcommander3/BeamCommander3 .
```

Load - from the same folder, after the new card has booted once:

```sh
scp -r BeamCommander3 bc3@10.10.10.40:/tmp/
ssh -t bc3@10.10.10.40 "sudo systemctl stop beamcommander3 && sudo cp /tmp/BeamCommander3/*.json /var/lib/beamcommander3/BeamCommander3/ && { [ ! -d /tmp/BeamCommander3/ilda ] || sudo cp -r /tmp/BeamCommander3/ilda /var/lib/beamcommander3/BeamCommander3/; } && sudo chown -R beamcommander: /var/lib/beamcommander3 && sudo systemctl start beamcommander3"
```

If the Pi was set up from scratch, `ssh` first asks to confirm the Pi's new
host key; after re-flashing a card it may refuse with "REMOTE HOST
IDENTIFICATION HAS CHANGED" - remove the old key with
`ssh-keygen -R 10.10.10.40` and try again.

### Manual / from source (any OS, or for development)

```sh
git clone https://github.com/oliverbyte/beamcommander3.git
cd beamcommander3
./start.sh
```

This builds the backend if needed and runs both the backend and a live
frontend dev server, opening a browser tab automatically. Requires the
[developer prerequisites](DEVELOPER.md) (a C++ compiler, CMake, Node.js,
and a built copy of libera-laser) — see DEVELOPER.md for the full setup and
for how the packaged macOS/Windows builds are put together.

## Using the show (no coding needed)

1. **Start it**: use one of the options in ["Installing"](#installing)
   above. Whichever one you pick, it opens a browser tab automatically —
   that page *is* the remote control for your laser show.
2. **Connect your laser**: open the **Lasers** panel, add a laser with a
   name and its IP address (e.g. an Ether Dream is often `192.168.x.x` or a
   fixed address like `10.10.10.4` — check your laser's manual or network
   settings), then click **Arm** on it. You'll see its dot turn green
   ("connected") once the controller actually answers; an armed laser that's
   switched off or unreachable stays grey, so you can tell a network/power
   problem apart from a settings one. Any number of lasers can be armed at
   once — they all stream the exact same show in parallel. Each configured
   laser appears as its own labeled source and beam in the preview; its beam
   is shown while armed and hidden while disarmed. The preview shows each
   laser exactly as it outputs — X/Y mirroring (⇆/⇅ buttons per laser),
   zone, safety masks and the master brightness flash included; only
   Blackout leaves the preview running. If no lasers are configured, a virtual beam remains
   so you can still preview show settings. Also make sure
   **Blackout** is off and **Output Gated** is switched to **Output Enabled**
   in the Master view — both must be open for any real laser light, as a
   deliberate safety default.
   Every configured laser appears as a labeled preview marker. Drag markers
   to arrange them; positions are saved with each laser. In the **Lasers**
   panel, drag the grip to change installation order; this also determines
   MIDI laser numbering and movement phase offsets.
3. **Play with the show**: use the Color view for presets (including pure
   red, green, and blue) or the custom color picker; choose a shape in Shapes
   and a pattern in Move. Their buttons show icons and labels, while the larger
   faders are comfortable to adjust by touch. In Beam, adjust Speed/Size and
   set **Phase step per laser** to spread movement across the installation
   order. Laser 1 starts at 0°; each following laser adds one slider step
   (e.g. 90° staggers four lasers evenly). Preview and hardware use the same
   phase offsets. In Color, **Rainbow amount** fades from the current beam
   color into a rainbow (0 = off, higher = ever smaller color bands), and
   **Rainbow phase per laser** makes the rainbow run from laser to laser:
   laser 1 changes color first, each following laser follows one phase step
   later, and inside each line/wave the new colors run in from the left.
   **Sparkle** (Color) lets parts of any shape, stars, text or ILDA file
   flash in the sparkle color at random, constantly changing: **Amount**
   is how much of it sparkles at once (0 = off), **Intensity** how strongly
   it turns to the sparkle color, **Speed** how often per second each glint
   changes (0-30 Hz, default 8; 0 = a frozen glitter pattern), and the
   sparkle color itself is white by
   default (presets or any custom color). Lines and text glint in short
   pieces, dots and stars sparkle as a whole; every laser glitters
   differently.
   In Shapes (Dots & flicker), **Dot density** turns the shape into dots and
   **Flicker rate** strobes the output, **Flicker on time** sets how
   long each flash is lit (0 = auto, half of every period) and **Flicker
   phase per laser** staggers the flashes across the lasers (a chase).
   Flicker is timed per point, so the preview blinks in the same rhythm as
   the laser. Nothing needs to be "applied" or saved first: size, speed,
   movement and similar changes glide softly to their new value, while
   recalling a cue switches instantly. If dots look like short streaks on the
   wall, raise **Dot blanking** (dark time before/after each dot) and/or
   **Dot dwell** (lit time per dot) in Beam — projectors differ in how fast
   their scanners settle. **Output latency** (Beam) sets how
   far ahead frames are sent to the lasers — lower reacts faster, too low
   can cause brief gaps on a slow network.
   **Every laser has its own look.** With more than one laser, the
   **Applies to** bar next to the laser status (Master, Magic Touch, Cues,
   Color, Shapes, Move) chooses which lasers your changes and cue recalls go
   to: **All**, or any set of lasers (tap to add/remove). Only those lasers
   change - the others keep playing their look. (Saving a cue always stores
   all lasers.) The controls show the first selected
   laser's values; a yellow **mixed** mark means the selected lasers differ
   (moving the control sets all of them), a dashed shape/movement button
   means only some of them use it. The selection belongs to this browser
   only, so operators on different devices don't change each other's.
   Controls the selected lasers' shapes don't use are greyed out (e.g. color
   and dots for ILDA files), and shape options (Wave, Stars, Text, ILDA file) only
   appear for shapes in the selection - labelled with their lasers if only
   some use them, and changing only those.
   **Stars**: the **Stars** shape is a field of static dots at random spots
   over the whole area (size: Radius / Shape scale); **Amount** sets how many
   (1-200) - more stars add new ones, the others stay where they are. Every
   star is a dot with the Beam page's dot dwell/blanking times, so many stars
   lower the frame rate (the hint under Amount warns below 25 fps).
   **Text**: pick the **Text** shape, type your text, choose one of 7
   single-stroke laser fonts (Sans, Roman, Times, Script, Gothic English,
   Gothic German, Cursive), **B**/**I**/**U** (bold and italic where the font
   has them), font size and letter spacing. Color, rainbow (a color wave
   running across the text), rotation, position and movement work like for
   shapes. German umlauts work; the hint under the text shows how many frames
   per second the text can be drawn at - below 25 it flickers, so use shorter
   text, a smaller size or a higher scan rate. To put text on one laser only,
   select just that laser first.
   **Canvas mode (preview)**: a laser that projects onto a screen or wall
   (text, graphics) can be switched from **Beams** to **Canvas** - with the
   button on its marker in Preview, or **▭** in the Lasers panel. The preview
   then draws its output on a virtual wall behind it, readable for the
   viewer, instead of as beams aimed at the audience. Preview only - the
   laser's real output is the same; the setting is saved with the laser.
4. **Flash / Blackout**: the ⚡ Flash button punches the beam to full white
   brightness while held, then returns to whatever it was showing before.
   Blackout forces the real laser dark (the on-screen preview keeps
   playing) — handy for a quick "oh no" moment without losing your settings.
5. **Cues**: opens a 128-slot grid (16x8) that maximizes to fill your
   screen — drag its edges/corners to resize and the buttons scale to
   keep all 128 visible with no scrolling, or pop it out into its own
   window. Turn on "Save mode", click an empty numbered slot to store the
   current look, then click any populated (green) slot any time to
   instantly recall it. Each populated slot shows a small live preview
   icon of its shape, color and motion (rotation, movement, rainbow, wave,
   dotted look) so you can see what a cue looks like before recalling it. The
   active cue is outlined in bright green.
   Right-click a slot to clear it, or use "Move" to relocate a saved cue
   to a different slot. A cue always saves everything about every laser -
   its look (shape, color, rainbow, dots, flicker, ...), where its
   rotation/movement/rainbow animation currently is, and the cue layers
   playing on it - and recalling it brings exactly that back, on the lasers
   selected under **Applies to** (all by default), each with its own saved
   state.
   Its icon shows the looks of all lasers in it on top of each other.
   **ILDA files**: drag an `.ild` file from your computer onto a slot - it's
   stored there (replacing the slot) and plays right away; the slot then
   shows a thumbnail of the file, and clicking it recalls it like any cue.
   Animations loop at 30 frames per second. Position, size (shape scale),
   rotation, movement, mirror, master brightness, flash and flicker apply
   like for shapes - change them and **Save** into the slot to keep them;
   the file's own colors are used (the beam color/rainbow don't apply).
6. **Magic Touch**: build your own control surface. A fresh install ships with a
   ready-made "Live" layout (master fader, white flash and footswitch-style master
   brightness flash, blackout and output gate, color/shape/move pads with icons,
   knobs, and cue pads with live previews) plus a set of example cues. Switch to
   **Edit mode** to add **faders, knobs, buttons and X/Y pads**, drag them around
   (they snap to a grid and align to other elements), resize them, and pick any
   control function for each one in the floating editor (brightness, color, shape,
   movement, beam values, cues, laser arming, flash, blackout, ...). Per element you
   can also:
   - **Invert** a fader, knob or X/Y axis, and turn on a **logarithmic curve** (fine
     control at the start, faster towards the end; functions centred on 0 such as
     rotation or position get the curve mirrored around the centre).
   - Give an **X/Y pad** two functions at once (e.g. Position X / Position Y).
   - Choose a **cue button's playback**, named like on lighting consoles and in
     Pangolin Beyond:
     - **Solo** (default): the cue replaces the current look.
     - **Layer**: the cue plays *on top of* the current look instead of muting
       it; tap again to take it off. Up to 8 layers at once, each running its
       own movement/rotation/colour animation; master brightness, flash,
       blackout, zones, masks and flicker apply to everything. Switching the
       main look with a Solo cue keeps the layers running.
     - **Flash** (tick "Flash (only while held)"): only active while held. A
       Solo flash brings back the previous look on release, a Layer flash just
       removes the layer.
     - **Release all layers** (button function) takes every layer off; so does
       "Reset settings".

   **Double-tap** a knob or X/Y pad to reset it to 0 (the centre for functions
   centred on 0). On a **Rotation** knob/pad, double-tap is a full rotation
   reset: the angle snaps back to 0 and spinning stops (untick "Double tap:
   rotation reset" in the element's settings to only stop it and keep the
   angle). **Rotation reset** is also available as a button function. Page tabs sit in the header next to the Run/Edit toggle; add more
   with **+**. Button labels wrap and shrink to always fit their button. Back in
   **Run mode** everything works by touch, with **multitouch**: every finger
   operates its own control, so you can pull several faders at once while
   holding or tapping buttons. Holding several momentary cues shows the one
   pressed last; releasing falls back to the previous still-held cue, and
   releasing the last one restores the original look. **Two fingers on free
   space** (not on a control) scroll a layout that's bigger than the screen.
   The layout is **stored on the server and shared by every connected device**.
   Edits go live for everyone when the editor switches back to Run mode, so other
   devices never see half-finished changes. Edit/run mode, the open page and the
   editor window position stay per device. "Restore default layout" resets it.
7. **Optional: MIDI controller or foot pedal** — if you plug in a USB MIDI
   controller (an Akai APC40 mkII works out of the box, matching the
   original BeamCommander's exact layout), its knobs and buttons drive the
   same controls as the web page. A foot pedal can be wired up as a
   "brightness on while held" switch. None of this is required — the web
   page alone is a complete remote control. See ["MIDI control"](#midi-control-optional)
   below if you want to set one up.
8. **Optional: Zoning** — the Zoning panel lets you pan/scale the output to
   fit a physical sub-region of a laser's range (e.g. a wall or truss
   segment), independently of everything else you set up above. Pick a
   laser from the dropdown, then drag its green box to move it, or drag one
   of its edges to stretch/squeeze just that axis. Each armed laser has its
   own independent calibration, so multiple projectors in the same rig can
   each be aimed at a different physical sub-region while all showing the
   exact same content. The on-screen preview shows each laser exactly as it
   outputs (zone, mirror, masks and master brightness included - only
   blackout is ignored there),
   and it's a venue calibration, not a per-cue look, so it's unaffected by
   saving/recalling cues or resetting the show.
9. **Recommended: Safety masks** — switch the Zoning panel to **Masks** to
   add any number of red rectangles per laser over areas that must get less
   or no light (audience, balconies, cameras, ...). Drag a mask to move it,
   drag an edge or corner to resize/crop it, and choose per mask how much
   the output is reduced inside it (100% = fully blanked). Masks sit on the
   laser's real output, so they stay put in the room however the show or
   zone moves. While lining a mask up, **Show on laser** makes that laser
   draw the mask's border in red so you can see in the room exactly what's
   masked — the outline is only drawn while the laser is armed and not
   blacked out, and switches off automatically when the panel closes or the
   app restarts. Each laser has its own masks; like the zone they're not
   part of cues and survive a show reset.
10. **Optional: ILDA test pattern** — the Lasers panel's **Test pattern**
    section plays the official ILDA Standard Test Pattern (12K or 30K, ILDA's
    own files from [ilda.com](https://www.ilda.com/technical.htm)) on every
    *armed* laser instead of the show, for tuning the scanners. As the ILDA
    standard requires, it runs at exactly 12 or 30 kpps: switching it on sets
    the scan rate (shown on the Beam page) to that rate, switching it off
    puts your previous scan rate back - also after a restart, since the saved
    settings keep it. A pattern faster than the max scan rate can't be started. Scan it
    small while tuning (**Size**; ILDA: about 8° optical or less for 30K).
    Blackout, master brightness, zone, mirror and safety masks still apply.
    Switch it **Off** to get the show back; it's never saved, so a restart
    always comes back with the show.

---

## For developers

Everything below is technical reference for building, extending, or scripting
against BeamCommander3 — not needed just to run a show (see above).

## Architecture

```
start.sh
  ├── backend/laser_daemon   C++: libera-laser output + HTTP :8000 + WebSocket
  └── frontend/              Vue 3 + Vite + Three.js UI, talks to :8000
```

There is no Python and no separate daemon process — `laser_daemon` *is* the
backend. It generates a shared show frame, or phase-offset frames per laser
when movement phasing is enabled, streams those frames to the browser preview
by laser ID, and sends the matching frame to each armed, connected laser with
that laser's own pan/zoom calibration in parallel. The browser independently
replays each received frame at the configured scan rate with a 20 ms eye-
persistence fade and a subtle additive haze fan. Each source shares the same
front-facing orientation; its position and X-mirror are per laser, and a
disarmed laser keeps its marker/source but hides its beam. Preview and hardware
output are decoupled: the preview keeps animating and responding to every
parameter change even when no laser is connected.

## Quick start

```sh
./start.sh
```

This builds `backend/laser_daemon` if needed, starts it plus the Vite dev
server, and opens up:

- UI: http://localhost:5173
- API: http://localhost:8000/api/state

Press `Ctrl-C` to stop both processes cleanly.

## Connecting a real laser

Open the **Lasers** panel in the UI, add a laser with its controller's IP
address (e.g. an Ether Dream at `10.10.10.4`), then click **Arm** on it
(this is what actually connects/streams to it). Any number of lasers can be
armed at once - they all receive the same show output in parallel, each
transformed by its own pan/zoom calibration (set in the Zoning panel). Or
via the API:

```sh
curl -X POST http://localhost:8000/api/lasers -d '{"name":"Laser 1","ip":"10.10.10.4"}'
# → {"id":1,"name":"Laser 1","ip":"10.10.10.4","armed":false,"zone_x":0,"zone_y":0,"zone_scale_x":1,"zone_scale_y":1,"connected":false}
curl -X POST http://localhost:8000/api/lasers/1 -d '{"armed":true}'
curl -X POST http://localhost:8000/api/lasers/1 -d '{"armed":false}'   # disarm/disconnect
curl -X POST http://localhost:8000/api/lasers/1 -d '{"zone_x":0.2,"zone_scale_y":0.5}'  # calibration
curl -X DELETE http://localhost:8000/api/lasers/1                          # remove it entirely
```

Real hardware output also needs **Blackout** off (`POST /blackout/0`) and
the brightness gate open (`POST /brightness/gate/1` — open by default,
see below).

`connected` reports the real link to the controller, not just that the daemon
is trying. **DAC protection:** Ether Dream firmware can lock up (and drop off
the network until power-cycled) when it sees rapid connect/disconnect cycles.
The daemon therefore never reconnects because of a scan-rate change (new
rates are applied live on the same connection, at most every 500ms, clamped
to 1–100 kpps). It also spaces new connections to each DAC at least 250ms
apart and backs off up to 30s while one stays unreachable. Arming and
disarming still act immediately.

## REST API

All parameter changes take effect on the next frame — nothing restarts.

**Per-laser looks:** every laser has its own look. Look changes and cue
actions accept the target lasers as `lasers` - a query parameter
(`?lasers=2,3`) or, in a JSON body, `"lasers":[2,3]` (laser ids from
`GET /api/lasers`). Without it they go to every laser, as before. Global
settings (master brightness, blackout, flash, Beam settings, test pattern)
always apply to all lasers.

| Endpoint | Description |
|----------|-------------|
| `GET /api/state` | Full current state as JSON: the global settings, the first laser's look at the top level, and every laser's own look under `looks` (laser id -> look incl. its `layers` and `frame_points`; `"0"` = the preview's virtual laser while no laser is configured) |
| `POST /api/state` | Bulk update (send any subset of fields as JSON); look fields go to `lasers` (all without it). Text look fields: `text`, `font` (see `/api/fonts`), `text_size` (cap height, 0.02-2), `text_spacing` (-0.3-2), `text_bold`, `text_italic`, `text_underline`; `"shape":"text"` |
| `POST /api/reset` | Reset the looks of `lasers` (all without it: also master brightness) to defaults, without layers |
| `GET /api/shapes` | Shapes and the shape-dependent parameters each uses: `{"dependent":[...],"shapes":[{"id","label","selectable","params":[...]}]}` - the UI greys out the others |
| `GET /api/fonts` | Fonts of the text shape: `[{"id","label","bold","italic"}]` (`bold`/`italic` = the font has that style) |
| `POST /laser/shape/<shape>` | `circle`, `line`, `triangle`, `square`, `wave`, `stars`, `text` (the former `staticwave` = `wave` with speed 0, still accepted) |
| `POST /laser/brightness/<0-1>` | Master brightness |
| `POST /laser/color/<r>/<g>/<b>` | Beam color, each channel 0..1 |
| `POST /laser/position/<x>/<y>` | Shape offset, each axis -1..1 |
| `POST /laser/rotation/speed/<v>` | Rotation speed in rotations/sec |
| `POST /move/mode/<mode>` | `none`, `circle`, `pan`, `tilt`, `tiltup`, `tiltdown`, `eight`, `random` |
| `POST /move/speed/<v>` / `/move/size/<v>` | Movement cycle speed / amplitude |
| `POST /api/state` `move_phase_degrees` | Phase offset added per laser in configured order; laser 1 uses 0°, laser 2 uses 1× the value, laser 3 uses 2×, etc. Setting it also puts the targeted lasers' movement back in step with the first targeted laser (each laser counts its own movement phase, so a speed change or cue recall on some lasers only leaves them offset) - `0` means all lasers move in unison. Saved and recalled with cues |
| `POST /laser/rainbow/amount/<v>` / `/speed/<v>` | Rainbow amount (0 = off, rising = ever smaller color bands, 1 = 24 rainbow cycles across the shape; always starts from the current beam color and fades in over the first 10% so turning it up is seamless) / hue cycle speed |
| `POST /laser/rainbow/phase/<deg>` (or `/api/state` `rainbow_phase_degrees`) | Rainbow delay per laser in configured order, 0-360° (360° = one full hue cycle). Every laser runs the same rainbow animation; laser 2 runs 1× the value behind laser 1, laser 3 2×, etc., so new colors pass from laser to laser (left to right inside lines/waves). After switching the rainbow on, all lasers start at the beam color and join one after another. Needs `rainbow_speed` ≠ 0. Saved and recalled with cues |
| `POST /blackout/<0\|1>` | Force *hardware* output dark (never affects the browser preview) |
| `POST /brightness/gate/<0\|1>` | Footswitch-style master brightness gate (affects laser *and* browser preview): 1 = open instantly (renders the current brightness fader value), 0 = closed (fades to dark over `flash_release_ms`, or instantly if it's 0) — defaults **open**; `blackout` is the one safety gate that defaults on. Closing this only matters to rigs with a physical footswitch/pedal wired up. Never touches the `intensity` field itself |
| `POST /flash/<0\|1>` | Momentary flash: 1 = press (forces color to white + full brightness, remembering the prior values), 0 = release (always restores them instantly - `flash_release_ms` does not apply here, only to the footswitch gate above) |
| `POST /flash/release_ms/<v>` | Footswitch gate release fade time (0-2000ms), despite the name this only affects `/brightness/gate` closing, not flash's own release: `0` = instant cut, `>0` = fade brightness to 0 over this many ms instead of snapping to dark (default `200`) |
| `POST /mirror/x/<0\|1>` | Flip the output horizontally (mirror around center); 1 = mirrored, 0 = normal |
| `POST /motion/hold/<0\|1>` | Momentary freeze: 1 = press (stops movement, rotation, and the rainbow hue cycle in place, remembering the prior speeds), 0 = release (restores them) |
| `POST /rotation/reset` | Snap the rotation angle back to 0 and stop it spinning (sets `rotation_speed` to 0) |
| `GET /api/lasers` | List every configured laser (DAC): `[ {"id","name","ip","armed","zone_x","zone_y","zone_scale_x","zone_scale_y","mirror_x","mirror_y","preview_x","preview_y","masks","connected"}, ...]` |
| `GET /api/perf` | Where the daemon's time goes over the last ~2 s - to tell a slow machine from a slow network: `{"window_s","preview_fps","preview_clients","tick_ms","render_ms","preview_ms","hw_gap_ms","encode_ms","send_ms"}`, each `{"avg","max","n"}` in ms (`hw_gap_ms`: time between two frames sent to the same laser) |
| `GET /api/artnet` | Art-Net/DMX input status `{"port","listening","packets","last_packet_age_ms","channels":[{"channel","name","help"}]}` - the 16-channel laser fixture layout |
| `POST /api/lasers/order` | Persist installation order: `{"ids":[3,1,2]}`; must contain every configured laser ID exactly once |
| `POST /api/lasers` | Add a new laser: `{"name":"...","ip":"..."}` (`armed` defaults to `false`, i.e. configured but idle) |
| `POST /api/lasers/<id>` | Update a laser: any of `{"name","ip","armed","canvas","dmx_enabled","dmx_universe","dmx_address","zone_x","zone_y","zone_scale_x","zone_scale_y","mirror_x","mirror_y","preview_x","preview_y"}` - setting `armed` to `true` connects + streams this laser's own zone-calibrated output, `false` disconnects/idles it. `mirror_x`/`mirror_y` flip this laser's output horizontally/vertically in hardware and preview (both = rotated 180°, e.g. an upside-down mounted projector). `zone_x`/`zone_y` (-1..1, offset) and `zone_scale_x`/`zone_scale_y` (0.1..2, independent per-axis scale) are this laser's own pan/zoom calibration - set by dragging in the Zoning panel. `preview_x`/`preview_y` (0..1) are its position in the browser preview and do not affect hardware output; `canvas` (preview only) draws this laser's output on a virtual wall behind it instead of as beams. `dmx_enabled`, `dmx_universe` (0-32767) and `dmx_address` (1-512) make it an Art-Net/DMX fixture - see "Art-Net / DMX control" |
| `POST /api/lasers/<id>/masks` | Replace this laser's safety masks: `{"masks":[{"x0","y0","x1","y1","reduce","outline"}, ...]}` (complete list, up to 64). Coordinates are the laser's real output range (-1..1, y up, after the zone); `reduce` is 0..100 % of light removed inside; `outline` draws the border in red on the laser (setup aid, never saved). Invalid/non-numeric values → 400 |
| `DELETE /api/lasers/<id>` | Remove a laser |
| `GET /api/test-patterns` | The available official ILDA test patterns: `[{"id":"ilda_12k","label":"ILDA 12K","kpps":12}, {"id":"ilda_30k",...}]` |
| `POST /api/test-pattern` | `{"pattern":"off"\|"ilda_12k"\|"ilda_30k","size":0.05..1}` (either key optional): every armed laser outputs that pattern instead of the show, at exactly its point rate: switching a pattern on sets `rate_kpps` to it, `"off"` restores the previous `rate_kpps`. 400 for an unknown pattern or one faster than `max_rate_kpps`. `GET /api/state` reports `test_pattern` and `test_pattern_size` (runtime only, never saved) |
| `GET /api/cues` | List all populated cue slots (1-128) |
| `POST /api/cue/<n>/save` | Save everything about `lasers` (all without it - the UI always saves all) into slot `n` - per laser its look, rotation angle, animation state (movement/wave/rainbow phase, ILDA time) and the cue layers playing on it. Recalling a cue (also momentary, or an ILDA drop) onto `lasers` gives each exactly its own saved state back (layers replaced by the saved ones), or the cue's main state (the first saved laser) if the cue has none for it - so a cue saved on one laser can be put onto any other. Global settings (master brightness, blackout, Beam settings) are never part of a cue |
| `POST /api/cue/<n>/recall` | Apply slot `n`'s saved show params (keeps the global `flash_release_ms` setting - see below). The look starts exactly at the rotation angle it was saved at, with its own rotation speed - a previously spinning look doesn't turn it further |
| `POST /api/cue/<n>/momentary/<1\|0>` | Hold-to-preview cue: `1` = remember the current look and rotation angle, recall cue `n`; `0` = put both back (same as the MIDI `cue_momentary:<n>` action) |
| `POST /api/cue/<n>/layer/<on\|off\|toggle>` | Layer playback: play cue `n` *on top of* the current look instead of replacing it (up to 8 layers, the oldest is dropped; runtime only). `GET /api/state` lists active layers as `layers` |
| `POST /api/layers/clear` | Release all cue layers (`/api/reset` does too) |
| `POST /api/cue/<n>/clear` | Delete slot `n` |
| `POST /api/cue/<n>/ilda?name=<file name>` | Body: a raw ILDA file (`.ild`, any ILDA format, max 64 MB) - what the Cues view sends when a file is dropped on a slot. Stores it (see `POST /api/ilda`), makes slot `n` an ILDA look playing it (`shape` = `"ilda"`, replacing the slot) and recalls it; returns the state. 400 if it isn't a valid ILDA file. With `Content-Type: application/json` and `{"file":"<stored>.ild","name":"..."}` (`name` optional) it uses an already stored file instead (404 if unknown). The look's `ilda_file`/`ilda_name`/`ilda_fps` (1-120, default 30, settable via `/api/state`) are saved in cues |
| `GET /api/ilda` | All stored ILDA files: `[{"file":"<16 hex>.ild","name","frames","bytes","cues":[n,...]}, ...]` (`cues` = slots playing it) |
| `POST /api/ilda?name=<file name>` | Body: a raw ILDA file. Stores it without touching any cue: `{"file","name","frames"}`. Files are named by content, so the same file is only stored once. 400 if invalid |
| `GET /api/ilda/<file>` | Download a stored file (original name in `Content-Disposition`) |
| `DELETE /api/ilda/<file>` | Delete a stored file. 409 while a cue, the current look or a cue layer still plays it |
| `GET /api/ilda/<file>/preview` | Thumbnail data of a stored ILDA file: `{"frames":N,"points":[[x,y,r,g,b],...]}` (its fullest frame, at most 600 points, colors 0-255) |
| `POST /api/cue/<from>/move/<to>` | Move slot `from`'s cue into slot `to` (overwriting it), clearing `from`. 404 if `from` is empty or `from == to` |
| `GET /api/magic-touch[?rev=<n>]` | Shared Magic Touch layout: `{"rev":<n>,"layout":{...}\|null}`; with `?rev=` matching the current revision only `{"rev":<n>}` is returned (cheap polling) |
| `POST /api/magic-touch` | Replace the shared Magic Touch layout (JSON object, ≤ 4 MB); returns the new `{"rev":<n>}`. Persisted in `magic_touch.json` |
| `GET /api/system` | Raspberry Pi box: `{"supported":bool,"installed":"<version>","setup_done":bool,"update":{"state":"busy\|available\|up_to_date\|done\|failed","message","installed","latest","time"}\|null,"network":{"state","message","time","config":{...},"lan":{"base_ip","addresses"},"wifi":{"available","ip"},"internet":bool,"networks":[{"ssid","signal","secure"}]}\|null}`; `supported` is `false` on desktop builds |
| `POST /api/network` | Apply the Pi's network settings: `{"lan_extra_ip":"192.168.1.50/24","lan_gateway","lan_dns","wifi_ssid","wifi_password","wifi_country":"DE"}` (empty: off; no `wifi_password`: keep the saved one). The laser network address always stays. `202` |
| `POST /api/network/status` \| `/api/network/scan` | Refresh the network status / search for WLANs (`networks`). `202` |
| `POST /api/setup/done` | Close the quick setup for good |
| `POST /api/update/check` \| `/api/update/install` | Ask the Pi's update service to look for the latest GitHub release, or to download and install it (BeamCommander3 restarts; settings are kept). `202`, or `404` where not supported |
| `WS /ws/points` | Live preview stream, `{"pts":[[x,y,r,g,b],...]}` at ~30fps; when phase spreading is active, also includes `"laser_pts":{"<id>":[[x,y,r,g,b],...]}` for each configured laser. Always the newest frame: a client that reads slowly gets fewer frames, never stale ones |
| `WS /ws/points?v=2[&z=1]` | The same stream as compact binary frames (what the UI uses; ~5x smaller, with `z=1` deflated, ~30x smaller than the JSON) with flow control: the client answers each frame with the text `a`; at most 6 frames and 32 KiB are unanswered - so the preview stays live over WLAN and slow networks. The UI plays frames by their show time `t` through a small adaptive jitter buffer (`frontend/src/components/playout.js`), so network jitter does not show as jumps. Format: see `PreviewSnapshot` in `backend/laser_daemon.cpp` and `frontend/src/composables/previewFrame.js` |

`POST /api/state` accepts a JSON body with any of: `shape`, `radius`, `points`,
`rate_kpps`, `max_rate_kpps`, `intensity`, `flash_release_ms`, `r`, `g`, `b`,
`shape_scale`, `pos_x`, `pos_y`, `rotation_speed`, `mirror_x`, `move_mode`,
`move_speed`, `move_size`, `move_phase_degrees`, `wave_frequency`, `wave_amplitude`, `wave_speed`,
`stars_amount` (stars shape: number of stars, 1-200),
`sparkle_amount`, `sparkle_intensity` (0-1), `sparkle_speed` (0-30 changes per second, default 8; 0 = frozen pattern), `sparkle_r`, `sparkle_g`, `sparkle_b` (sparkle color, 0-1; default white),
`rainbow_amount`, `rainbow_speed`, `rainbow_phase_degrees`, `blackout`, `dot_amount`, `flicker_hz`
(flicker rate), `flicker_on_ms` (lit time per flicker flash, 0-1000 ms; `0` = auto, half of every period),
`flicker_phase_degrees` (0-360°: laser 2 flashes that much of a period after laser 1, laser 3 twice as much, ...
in configured order; `0` = all together, e.g. `90` = chase), `dot_dwell_us` (30-3000, default 400: lit time per dot), `dot_blank_us` (0-3000, default 300: dark time before
and after each dot, on top of the scanner travel time), `output_latency_ms` (10-200, default 40: how far
ahead frames are queued for the lasers - lower shows changes and cues sooner, too low can cause brief blank gaps on a
slow network).

`flash_release_ms`, `intensity`, `blackout` and the **Beam page's projector
settings** (`rate_kpps`, `max_rate_kpps`, `output_latency_ms`,
`dot_dwell_us`, `dot_blank_us`) are *global* daemon settings, not part of a
cue's show state: saving a cue never captures them, and recalling a cue, a
momentary cue, a cue layer or a show reset never changes them (a scan rate
stored in cues by older versions is ignored). The projector settings are
saved centrally in `settings.json` in the app data directory and survive a
restart. Dot density and flicker (Shapes page) are part of the look and are
saved in cues. Recalling a cue (also a momentary one, and its
release) switches instantly - no gliding between the old and the new look;
fader/knob changes still glide softly. `max_rate_kpps` also caps and defaults `rate_kpps` on
the fader/REST/MIDI - turning it down lowers the scan-rate fader's usable
range too.

Each laser's own configuration (`armed`, `mirror_x`, zone calibration,
preview position, and installation order - see `/api/lasers` above) is
excluded from cue state because it is physical setup, not a show look. It
survives cue saves/recalls and `/api/reset` untouched, and persists in
`lasers.json`. `move_phase_degrees` and `rainbow_phase_degrees`, by
contrast, are part of the show state and are saved/recalled with cues.

## Multi-client sync

The frontend polls `GET /api/state` every second, so if you change settings
from another browser tab or via `curl`, all connected UIs pick up the change
automatically. UI changes are applied optimistically, and responses from
older in-flight state requests are ignored so a slow response cannot undo a
newer move-pattern selection.

The Magic Touch layout syncs the same way through `/api/magic-touch`. Each
client asks once a second whether a newer revision exists, and only downloads
the layout when it changed. A client that is in Edit mode keeps its own copy
and publishes it when it switches back to Run mode, then everyone else picks
it up.

## Art-Net / DMX control (optional)

Any laser can also be driven from a lighting console or software as a DMX
fixture over Art-Net. In **Lasers**, press **DMX** on a laser and set its
**Universe** and start address (**Addr**); the laser then uses 16 channels from
that address on. Give every laser its own address to control them separately,
or the same universe and address to drive several together. The daemon listens
on UDP 6454 (only while at least one laser has DMX on) - send Art-Net to the
computer's IP or broadcast.

**Last change wins.** Only a channel whose value *changed* overrides the look
(and the first packet after switching DMX on applies every channel once), so a
console that keeps sending its values doesn't lock out the UI, MIDI or cues:
move a fader and it wins, touch anything else in BeamCommander and that wins.
A laser's DMX values are not stored in cues, except through the Cue channel.

| Ch | Function | Values |
|---|---|---|
| 1 | Dimmer | 0-255 = 0-100 % of this laser (on top of the master brightness) |
| 2 | Shape | 7 equal steps: circle, line, triangle, square, wave, stars, text |
| 3-5 | Red, Green, Blue | 0-255 = 0-1 |
| 6 | Size | radius, 0-255 = 0-1 |
| 7, 8 | Pos X, Pos Y | 128 = center, 0 = left/down, 255 = right/up |
| 9 | Rotation | 128 = stopped, 0 = fast reverse, 255 = fast forward |
| 10 | Move mode | 8 equal steps: none, circle, pan, tilt, tiltup, tiltdown, eight, random |
| 11, 12 | Move speed, Move size | 0-255 = 0-6 (squared curve, fine at the low end) |
| 13, 14 | Rainbow amount, speed | 0-255 = 0-1 and 0-4 |
| 15 | Dots | dot density, 0-255 = 0-1 |
| 16 | Cue | 0 = nothing, 1-128 = recall that cue on this laser (on every change) |

Turning DMX off for a laser returns its dimmer to full. The same layout is
served by `GET /api/artnet`, which also reports whether the daemon is
listening and when the last packet arrived.

## MIDI control (optional)

Any USB MIDI controller — including an Akai APC40 mkII, like the original
BeamCommander — can drive the exact same state as the REST API and the web
UI. It's entirely optional: with nothing plugged in (or no bindings
configured), this subsystem simply does nothing.

1. Plug the controller in via USB, then start `laser_daemon` — it
   auto-detects and connects to every available MIDI source (and keeps
   scanning every few seconds for hot-plugged devices, no restart needed).
   A footswitch plugged into the APC40's 1/4" jack works too — it sends CC64
   (the standard MIDI "sustain pedal" number), bound by default to
   `brightness_gate`: a "hold to show light" master switch for both the
   preview and the real laser output — hold the pedal down to let the
   current brightness fader value through instantly, release it to fade to
   dark over `flash_release_ms` (instantly if that's 0) regardless of what
   the fader is set to; the fader itself is never touched, so whatever it
   was last set to takes over immediately the next time the pedal is
   pressed. Touching the fader directly (UI/REST/MIDI) also opens the gate
   right away, so brightness isn't stuck dark if you never use the pedal.
   Most footswitches are wired normally-closed, so they report the
   *opposite* of what you'd expect (high while up, low while pressed) — the
   shipped CC64 binding has `invert: true` set to compensate; flip it if
   your pedal is normally-open instead.
2. Bindings live in `backend/midi_map.json`, a plain JSON array of
   `{ "type": "note"|"cc", "channel": 0-15|-1, "number": 0-127, "action": "..." }`
   objects (`channel: -1` matches any channel). The shipped default is
   ported directly from the original BeamCommander's Akai APC40 mkII mapping
   (`MidiToOscMapper.h` / `midi_mapping.json`), including its response-curve
   engine (see "CC response curve" below) — so it should work out of the box
   with that exact controller. For any other controller, or if your APC40's
   firmware mode sends different numbers, **the console log is the source of
   truth** (see step 3).
   On the APC40 mkII, the fader between **Wave speed** and **Dots** (channel 5,
   CC 7) controls **Phase step per laser** from 0° to 360°.
3. To calibrate: press a button / turn a knob on your controller and watch
   the daemon's console output. Every message that doesn't match a binding
   is logged, e.g. `[midi] unmapped cc ch=0 num=90 val=42` — add/edit the
   matching entry in `midi_map.json` and restart the daemon.

### CC response curve

Each `cc` binding can optionally shape its raw 0-127 value before it's
applied, matching the original BeamCommander's MIDI mapper:

| Field | Default | Meaning |
|-------|---------|---------|
| `centered` | `false` | Bipolar knob: raw MIDI 63/64 is treated as the *exact* center (0), not just `val/127`. Use for knobs that should rest at a neutral value in the middle of their travel (position, rotation speed, rainbow speed). |
| `deadzone` | `0` | (centered only) snap to exactly 0 within this distance of center (0..1) — stops a physical knob's center detent from drifting. |
| `gamma` | `1.0` | Response curve exponent (symmetric around center when `centered`). `>1` = more resolution near the low end / center; `<1` = more resolution at the extremes. |
| `invert` | `false` | Reverse direction. |
| `scale`, `offset` | `1.0`, `0.0` | Applied before clamping, non-centered mode only. |
| `outMin`, `outMax` | `0.0`, `1.0` | Final mapped range for the target field. |
| `relative` | `false` | Treat raw as a two's-complement tick delta from an endless/relative encoder (e.g. the APC40's "Cue Level" knob) instead of an absolute position: `1-63` = turned up that many ticks, `65-127` = turned down `128-raw` ticks. Each tick nudges a persistent 0..1 accumulator by `step` (still passed through `gamma`/`outMin`/`outMax` afterward) rather than jumping to a position. |
| `step` | `0.01` | (relative only) how much of the 0..1 accumulator range each single tick moves. |

### Action catalog

**Continuous (`cc`, mapped into each action's own natural range via the
curve fields above):**
`r`, `g`, `b`, `intensity`, `shape_scale`, `rotation_speed`, `pos_x`, `pos_y`,
`dot_amount`, `flicker_hz`, `flicker_on_ms`, `flicker_phase_degrees`, `wave_frequency`, `wave_amplitude`, `wave_speed`,
`stars_amount`, `rainbow_amount`, `rainbow_speed`, `rainbow_phase_degrees`, `sparkle_amount`, `sparkle_intensity`, `sparkle_speed`,
`move_size`, `move_speed`, `rate_kpps`,
`flash_release_ms` (0-2000ms; ported from the original BeamCommander's
`flashReleaseMs` knob - the shipped binding uses `relative: true` since the
APC40's "Cue Level" knob this is mapped to is an endless encoder, not an
absolute pot, see "CC response curve" above. Despite the name, this only
controls how fast the footswitch's `brightness_gate` fades to dark on
release - it does *not* affect the `flash` action's own release, which is
always instant)

**Footswitch-style (`cc`, treated as above/below the midpoint rather than a
continuous value):**
`flash` (see below - reachable from a footswitch CC as well as note buttons),
`brightness_gate` (the CC64 footswitch default: pedal held = brightness
shows the current fader value instantly, pedal up = fades to dark over
`flash_release_ms` (instantly if 0) - affects the preview and hardware
together, and never touches the `intensity` field itself, so the fader's
last value always takes over immediately the next time the pedal is
pressed).

**Buttons (`note`, note-on presses / note-off or velocity-0 releases):**
`shape:<circle|line|triangle|square|wave|stars|text>`,
`move:<none|circle|pan|tilt|eight|random>`,
`color:<red|green|blue|white>` (plus `orange`, `yellow`, `cyan`, `magenta` if
you want to bind extra buttons to them),
`rainbow_preset_slowfull` (rainbow amount 1 - the densest color bands - at a slow speed, one press),
`blackout_toggle` / `blackout_hold` (dark until pressed again, vs. dark only
while held — the original APC40 mapping uses `_hold`),
`flash` (forces color to white *and* full brightness only while held - also
forces the brightness gate open, so it's always visible even if the
footswitch was never pressed; on release, color and brightness always
restore to the prior values instantly - `flash_release_ms` does not apply
here, only to the footswitch gate's own release, see above),
`motion_hold`
(freezes the current movement pattern, rotation, *and* rainbow hue cycle in
place while held, resumes all three on release), `mirror_hold` (flips the
output horizontally while held, un-flips on release),
`rotation_reset` (one-shot: snaps the rotation angle back to 0 and stops it
spinning, unlike the hold actions above this fires once on press and doesn't
do anything special on release),
`cue_save_arm` (arm save mode — the *next* `cue:<n>` button saves instead of
recalls) + `cue:<1-32>` (latching save/recall),
`cue_momentary:<1-32>` (hold to preview that cue, release to snap back to
whatever was showing before — matches the original APC40 grid buttons),
`cue_layer:<n>` (each press toggles cue `n` as a layer on top of the current
look), `cue_layer_flash:<n>` (layer only while held), `layers_clear`
(release all layers).

## Credits

- **Hershey fonts** (laser text): The Hershey Fonts were originally created
  by Dr. A. V. Hershey while working at the U. S. National Bureau of
  Standards. The format of the Font data in this distribution was originally
  created by James Hurt, Cognition, Inc., 900 Technology Park Drive,
  Billerica, MA 01821. See
  [backend/fonts/hershey/LICENSE-HERSHEY.txt](backend/fonts/hershey/LICENSE-HERSHEY.txt)
  (also shipped with every release).
- **ILDA test patterns and file format**: International Laser Display
  Association, [ilda.com](https://www.ilda.com/technical.htm).

## Supported hardware

Via libera-laser: Ether Dream, Helios USB, Helios Pro (IDN), LaserCube USB,
LaserCube Network, AVB/Audio.

## Development

See [DEVELOPER.md](DEVELOPER.md) for build instructions and internals.

## License

Licensed under the [GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0).
