// Unit tests for artnet.h (ArtDmx parsing, channel mapping, change
// detection). Run before every push by .githooks/pre-push.

#include "artnet.h"

#include <cmath>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

static int g_checks = 0, g_failures = 0;
static const char* g_current = "";
#define CHECK(cond) do { ++g_checks; if (!(cond)) { ++g_failures; \
    std::printf("  FAIL [%s] %s:%d: %s\n", g_current, __FILE__, __LINE__, #cond); } } while (0)
#define CHECK_NEAR(a, b, eps) do { ++g_checks; const double va_ = (a), vb_ = (b); \
    if (!(std::fabs(va_ - vb_) <= (eps))) { ++g_failures; \
    std::printf("  FAIL [%s] %s:%d: %s = %g, expected %g\n", g_current, __FILE__, __LINE__, #a, va_, vb_); } } while (0)
struct TestCase { const char* name; std::function<void()> fn; };
static std::vector<TestCase>& registry() { static std::vector<TestCase> r; return r; }
struct Register { Register(const char* n, std::function<void()> f) { registry().push_back({n, std::move(f)}); } };
#define TEST(name) static void name(); static Register reg_##name(#name, name); static void name()

static std::vector<std::uint8_t> packet(int universe, const std::vector<std::uint8_t>& dmx) {
    std::vector<std::uint8_t> p = {'A', 'r', 't', '-', 'N', 'e', 't', 0, 0x00, 0x50, 0, 14, 7, 0,
                                   (std::uint8_t)(universe & 0xff), (std::uint8_t)(universe >> 8),
                                   (std::uint8_t)(dmx.size() >> 8), (std::uint8_t)(dmx.size() & 0xff)};
    p.insert(p.end(), dmx.begin(), dmx.end());
    return p;
}

TEST(parses_a_valid_artdmx_packet) {
    const auto p = packet(3, {10, 20, 30});
    int u = -1, len = 0; const std::uint8_t* d = nullptr;
    CHECK(artnet::parse_artdmx(p.data(), p.size(), u, d, len));
    CHECK(u == 3); CHECK(len == 3); CHECK(d[0] == 10 && d[2] == 30);
}
TEST(universe_is_the_15_bit_port_address) {
    const auto p = packet(0x1234, {1});
    int u = 0, len = 0; const std::uint8_t* d = nullptr;
    CHECK(artnet::parse_artdmx(p.data(), p.size(), u, d, len));
    CHECK(u == 0x1234);
}
TEST(rejects_everything_that_is_not_artdmx) {
    int u, len; const std::uint8_t* d;
    auto p = packet(0, {1, 2});
    CHECK(!artnet::parse_artdmx(p.data(), 10, u, d, len));          // too short
    auto q = p; q[0] = 'X';                                         // wrong id
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
    q = p; q[9] = 0x20;                                             // ArtPoll
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
    q = p; q[11] = 13;                                              // old protocol version
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
    q = p; q[17] = 9;                                               // length beyond the packet
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
    q = p; q[16] = 0; q[17] = 0;                                    // zero length
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
    q = packet(0, std::vector<std::uint8_t>(513, 0));               // more than a universe
    CHECK(!artnet::parse_artdmx(q.data(), q.size(), u, d, len));
}
TEST(a_full_universe_parses) {
    const auto p = packet(0, std::vector<std::uint8_t>(512, 7));
    int u, len; const std::uint8_t* d;
    CHECK(artnet::parse_artdmx(p.data(), p.size(), u, d, len));
    CHECK(len == 512);
}

TEST(unit_and_bipolar_ranges) {
    CHECK_NEAR(artnet::unit(0), 0.0, 1e-9); CHECK_NEAR(artnet::unit(255), 1.0, 1e-9);
    CHECK_NEAR(artnet::bipolar(128), 0.0, 1e-9);
    CHECK_NEAR(artnet::bipolar(0), -1.0, 1e-9); CHECK_NEAR(artnet::bipolar(255), 1.0, 1e-9);
    for (int v = 1; v < 256; ++v) CHECK(artnet::bipolar((std::uint8_t)v) > artnet::bipolar((std::uint8_t)(v - 1)));
}
TEST(choices_split_the_range_into_equal_steps) {
    CHECK(std::string(artnet::shape_name(0)) == "circle");
    CHECK(std::string(artnet::shape_name(255)) == "text");
    CHECK(std::string(artnet::move_name(0)) == "none");
    CHECK(std::string(artnet::move_name(255)) == "random");
    int perShape[artnet::kShapeCount] = {};
    for (int v = 0; v < 256; ++v) for (int i = 0; i < artnet::kShapeCount; ++i)
        perShape[i] += std::string(artnet::shape_name((std::uint8_t)v)) == artnet::kShapes[i];
    for (int i = 0; i < artnet::kShapeCount; ++i) CHECK(perShape[i] >= 36 && perShape[i] <= 37);
    int perMove[artnet::kMoveCount] = {};
    for (int v = 0; v < 256; ++v) for (int i = 0; i < artnet::kMoveCount; ++i)
        perMove[i] += std::string(artnet::move_name((std::uint8_t)v)) == artnet::kMoves[i];
    for (int i = 0; i < artnet::kMoveCount; ++i) CHECK(perMove[i] == 32);
}
TEST(curve_is_squared_and_reaches_the_maximum) {
    CHECK_NEAR(artnet::curve(0, 6.0f), 0.0, 1e-9);
    CHECK_NEAR(artnet::curve(255, 6.0f), 6.0, 1e-5);
    CHECK_NEAR(artnet::curve(128, 6.0f), 6.0 * (128 / 255.0) * (128 / 255.0), 1e-5);
}
TEST(every_channel_has_a_name_and_a_description) {
    for (int c = 0; c < artnet::kChannelCount; ++c) CHECK(artnet::kChannelNames[c][0] && artnet::kChannelHelp[c][0]);
    CHECK(artnet::kChannelCount == 16);
}

TEST(first_packet_changes_everything_then_only_changes) {
    artnet::ChangeTracker t;
    std::vector<std::uint8_t> dmx(512, 0);
    CHECK(t.update(dmx.data(), 512, 1) == 0xffffu);
    CHECK(t.update(dmx.data(), 512, 1) == 0u);
    dmx[2] = 99; dmx[15] = 5;
    CHECK(t.update(dmx.data(), 512, 1) == ((1u << artnet::kRed) | (1u << artnet::kCue)));
    CHECK(t.update(dmx.data(), 512, 1) == 0u);
}
TEST(the_address_is_the_first_slot_of_the_fixture) {
    artnet::ChangeTracker t;
    std::vector<std::uint8_t> dmx(512, 0);
    t.update(dmx.data(), 512, 17);
    dmx[16] = 1;                                   // slot 17 = channel 1 (dimmer)
    CHECK(t.update(dmx.data(), 512, 17) == (1u << artnet::kDimmer));
    dmx[0] = 50;                                   // outside this fixture
    CHECK(t.update(dmx.data(), 512, 17) == 0u);
}
TEST(channels_beyond_the_packet_are_ignored) {
    artnet::ChangeTracker t;
    std::vector<std::uint8_t> dmx(20, 1);
    CHECK(t.update(dmx.data(), 20, 17) == 0xfu);   // slots 17..20 = channels 1..4
    CHECK(t.update(dmx.data(), 20, 600) == 0u);    // fixture entirely outside the packet
    CHECK(t.update(dmx.data(), 20, 0) == 0u);      // invalid address
}
TEST(reset_applies_everything_again) {
    artnet::ChangeTracker t;
    std::vector<std::uint8_t> dmx(16, 3);
    t.update(dmx.data(), 16, 1);
    t.reset();
    CHECK(t.update(dmx.data(), 16, 1) == 0xffffu);
}

int main() {
    for (auto& t : registry()) {
        g_current = t.name; const int before = g_failures;
        t.fn();
        std::printf("%s %s\n", g_failures == before ? "ok  " : "FAIL", t.name);
    }
    std::printf("%zu tests, %d checks, %d failed\n", registry().size(), g_checks, g_failures);
    return g_failures ? 1 : 0;
}
