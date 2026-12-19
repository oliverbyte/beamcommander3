// Art-Net (DMX over UDP) input: packet parser, the laser's DMX channel
// profile and change detection. Header-only and free of sockets and daemon
// state so it can be unit-tested (backend/tests/test_artnet.cpp); the UDP
// listener and the mapping onto looks live in laser_daemon.cpp.
#pragma once

#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>

namespace artnet {

inline constexpr int kPort = 6454;

// Parses an ArtDmx packet (opcode 0x5000). Returns false for anything else
// (ArtPoll, other opcodes, too short, wrong protocol version, bad length).
// `universe` is the 15-bit port address (Net / Sub-Net / Universe), `data`
// points into `buf` at the first DMX slot, `length` is the slot count.
inline bool parse_artdmx(const std::uint8_t* buf, std::size_t n, int& universe,
                         const std::uint8_t*& data, int& length) {
    static const char kId[8] = {'A', 'r', 't', '-', 'N', 'e', 't', '\0'};
    if (n < 18 || std::memcmp(buf, kId, 8) != 0) return false;
    if (buf[8] != 0x00 || buf[9] != 0x50) return false;   // OpCode, little endian
    if (buf[10] != 0 || buf[11] < 14) return false;       // protocol version >= 14
    const int len = (buf[16] << 8) | buf[17];             // big endian
    if (len < 1 || len > 512 || n < 18 + (std::size_t)len) return false;
    universe = buf[14] | ((buf[15] & 0x7f) << 8);         // SubUni, Net
    data = buf + 18;
    length = len;
    return true;
}

// ── The laser fixture: 16 channels ──────────────────────────────────────────
enum Channel {
    kDimmer = 0, kShape, kRed, kGreen, kBlue, kSize, kPosX, kPosY, kRotation,
    kMoveMode, kMoveSpeed, kMoveSize, kRainbowAmount, kRainbowSpeed, kDots, kCue,
    kChannelCount
};
inline constexpr const char* kChannelNames[kChannelCount] = {
    "Dimmer", "Shape", "Red", "Green", "Blue", "Size", "Pos X", "Pos Y", "Rotation",
    "Move mode", "Move speed", "Move size", "Rainbow amount", "Rainbow speed", "Dots", "Cue",
};
inline constexpr const char* kChannelHelp[kChannelCount] = {
    "0-255 = 0-100 % brightness of this laser (on top of the master brightness)",
    "7 equal steps: circle, line, triangle, square, wave, stars, text",
    "0-255 = 0-1", "0-255 = 0-1", "0-255 = 0-1",
    "radius, 0-255 = 0-1",
    "128 = center, 0 = left, 255 = right",
    "128 = center, 0 = down, 255 = up",
    "128 = stopped, 0 = fast reverse, 255 = fast forward (rot/s -1..1)",
    "8 equal steps: none, circle, pan, tilt, tiltup, tiltdown, eight, random",
    "0-255 = 0-6 (squared curve: fine at the low end)",
    "0-255 = 0-6 (squared curve: fine at the low end)",
    "0-255 = 0-1",
    "0-255 = 0-4",
    "dot density, 0-255 = 0-1",
    "0 = nothing, 1-128 = recall that cue on this laser (on every change)",
};

inline constexpr int kShapeCount = 7;
inline constexpr const char* kShapes[kShapeCount] = {"circle", "line", "triangle", "square", "wave", "stars", "text"};
inline constexpr int kMoveCount = 8;
inline constexpr const char* kMoves[kMoveCount] = {"none", "circle", "pan", "tilt", "tiltup", "tiltdown", "eight", "random"};

inline float unit(std::uint8_t v) { return v / 255.0f; }
// 128 is exactly 0, 0 is -1 and 255 is +1.
inline float bipolar(std::uint8_t v) { return v >= 128 ? (v - 128) / 127.0f : -(128 - v) / 128.0f; }
// n equal steps over 0..255.
inline int choice(std::uint8_t v, int n) { return std::min(n - 1, (int)v * n / 256); }
inline const char* shape_name(std::uint8_t v) { return kShapes[choice(v, kShapeCount)]; }
inline const char* move_name(std::uint8_t v) { return kMoves[choice(v, kMoveCount)]; }
// Squared 0..max curve: DMX has only 256 steps, speeds and sizes need the fine end.
inline float curve(std::uint8_t v, float max) { const float u = unit(v); return u * u * max; }

// Which of a fixture's channels changed since the last packet. A console
// sends every channel ~44 times a second; only a *changed* channel may
// override the look, so the UI, MIDI and cues still work on everything else.
// The first packet after construction/reset() counts as "everything changed".
class ChangeTracker {
public:
    ChangeTracker() { reset(); }
    void reset() { last_.fill(-1); }
    // `address` is the fixture's 1-based start slot. Updates the stored
    // values and returns a bit mask (bit = Channel) of the changed channels;
    // channels the packet doesn't reach are ignored.
    std::uint32_t update(const std::uint8_t* data, int length, int address) {
        std::uint32_t changed = 0;
        for (int c = 0; c < kChannelCount; ++c) {
            const int slot = address - 1 + c;
            if (address < 1 || slot >= length) break;
            if (last_[c] != data[slot]) { last_[c] = data[slot]; changed |= 1u << c; }
        }
        return changed;
    }
private:
    std::array<int, kChannelCount> last_;
};

} // namespace artnet
