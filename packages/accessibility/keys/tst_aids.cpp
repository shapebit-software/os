// Sticky, slow, and bounce keys' decisions (aids.cpp), which test_aids.py
// builds and runs: each check prints what failed, and the program fails.
#include "aids.hpp"

#include <cstdio>

static int failed = 0;

#define CHECK(what)                                                                                                                                                                \
    do {                                                                                                                                                                           \
        if (!(what)) {                                                                                                                                                             \
            std::printf("%s:%d: %s\n", __FILE__, __LINE__, #what);                                                                                                                 \
            failed++;                                                                                                                                                              \
        }                                                                                                                                                                          \
    } while (false)

using aids::Fate;

static void keys_pass_when_off() {
    aids::Filter filter;
    CHECK(filter.key(30, true, 0) == Fate::Pass);
    CHECK(filter.key(30, false, 10) == Fate::Pass);
    CHECK(filter.key(30, true, 20) == Fate::Pass);
}

static void a_slow_key_counts_once_held_long_enough() {
    aids::Filter filter;
    filter.settings.slowMs = 300;
    CHECK(filter.key(30, true, 0) == Fate::Wait);
    CHECK(!filter.due(30, 200));
    CHECK(filter.due(30, 300));
    CHECK(filter.key(30, false, 400) == Fate::Pass);
}

static void a_slow_key_let_go_too_soon_never_happened() {
    aids::Filter filter;
    filter.settings.slowMs = 300;
    CHECK(filter.key(30, true, 0) == Fate::Wait);
    CHECK(filter.key(30, false, 100) == Fate::Drop);
    CHECK(!filter.due(30, 300));
}

static void a_bounce_is_ignored_and_so_is_its_release() {
    aids::Filter filter;
    filter.settings.bounceMs = 300;
    CHECK(filter.key(30, true, 0) == Fate::Pass);
    CHECK(filter.key(30, false, 50) == Fate::Pass);
    CHECK(filter.key(30, true, 100) == Fate::Drop);
    CHECK(filter.key(30, false, 120) == Fate::Drop);
    // Only the same key bounces, and only for a while after it was let go.
    CHECK(filter.key(31, true, 130) == Fate::Pass);
    CHECK(filter.key(30, true, 500) == Fate::Pass);
}

static constexpr uint32_t SHIFT = 1, CTRL = 4;

static void a_tapped_modifier_holds_for_the_next_key_only() {
    aids::Sticky sticky;
    sticky.press(SHIFT, 0);
    sticky.release(SHIFT, 50);
    CHECK(sticky.held() == (aids::Held{SHIFT, 0}));
    sticky.press(0, 100);
    CHECK(sticky.held() == (aids::Held{SHIFT, 0}));
    sticky.release(0, 150);
    CHECK(sticky.held() == (aids::Held{}));
}

static void tapped_modifiers_add_up() {
    aids::Sticky sticky;
    sticky.press(CTRL, 0);
    sticky.release(CTRL, 10);
    sticky.press(SHIFT, 1000);
    sticky.release(SHIFT, 1010);
    CHECK(sticky.held() == (aids::Held{CTRL | SHIFT, 0}));
}

static void a_modifier_tapped_twice_locks_until_tapped_again() {
    aids::Sticky sticky;
    sticky.press(SHIFT, 0);
    sticky.release(SHIFT, 50);
    sticky.press(SHIFT, 200);
    sticky.release(SHIFT, 250);
    CHECK(sticky.held() == (aids::Held{0, SHIFT}));
    sticky.press(0, 300);
    sticky.release(0, 350);
    CHECK(sticky.held() == (aids::Held{0, SHIFT}));
    sticky.press(SHIFT, 2000);
    sticky.release(SHIFT, 2050);
    CHECK(sticky.held() == (aids::Held{}));
}

static void a_latched_modifier_tapped_again_later_is_let_go() {
    aids::Sticky sticky;
    sticky.press(SHIFT, 0);
    sticky.release(SHIFT, 50);
    sticky.press(SHIFT, 2000);
    sticky.release(SHIFT, 2050);
    CHECK(sticky.held() == (aids::Held{}));
}

static void a_chord_held_down_is_no_tap() {
    aids::Sticky sticky;
    sticky.press(CTRL, 0);
    sticky.press(0, 10);
    sticky.release(0, 20);
    sticky.release(CTRL, 30);
    CHECK(sticky.held() == (aids::Held{}));
    // Two modifiers held together are no tap either.
    sticky.press(CTRL, 100);
    sticky.press(SHIFT, 110);
    sticky.release(SHIFT, 120);
    sticky.release(CTRL, 130);
    CHECK(sticky.held() == (aids::Held{}));
}

int main() {
    keys_pass_when_off();
    a_slow_key_counts_once_held_long_enough();
    a_slow_key_let_go_too_soon_never_happened();
    a_bounce_is_ignored_and_so_is_its_release();
    a_tapped_modifier_holds_for_the_next_key_only();
    tapped_modifiers_add_up();
    a_modifier_tapped_twice_locks_until_tapped_again();
    a_latched_modifier_tapped_again_later_is_let_go();
    a_chord_held_down_is_no_tap();
    return failed ? 1 : 0;
}
