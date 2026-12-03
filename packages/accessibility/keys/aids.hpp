// Sticky, slow, and bounce keys, as decisions on key events alone, with no
// compositor in them, so that tst_aids.cpp tests them as they are
// (README.md). plugin.cpp acts on what they decide.
#pragma once

#include <cstdint>
#include <map>
#include <set>

namespace aids {

    struct Settings {
        // A modifier pressed and let go alone stays on for the next key;
        // twice, it stays on until pressed again.
        bool sticky = false;
        // A key counts only once held this long, in milliseconds; 0 is off.
        int slowMs = 0;
        // A key pressed again this soon after it was let go is ignored, in
        // milliseconds; 0 is off.
        int bounceMs = 0;
    };

    // What becomes of a key event: it passes; it is dropped, as if it never
    // happened; or it waits, for a slow key, until due() says.
    enum class Fate {
        Pass,
        Drop,
        Wait,
    };

    // Slow and bounce keys, for every key, by its code.
    class Filter {
      public:
        Settings settings;

        Fate     key(uint32_t code, bool pressed, uint64_t nowMs);
        // A slow key that waited: whether it is still held and now counts,
        // as pressed then; then its release passes.
        bool due(uint32_t code, uint64_t nowMs);
        // Forgets every key, as when the settings change.
        void reset();

      private:
        std::map<uint32_t, uint64_t> m_waiting;
        std::set<uint32_t>           m_accepted;
        std::set<uint32_t>           m_dropped;
        std::map<uint32_t, uint64_t> m_released;
    };

    // The modifiers that sticky keys hold, as XKB masks: latched, for the next
    // key alone, and locked, until the modifier is pressed again.
    struct Held {
        uint32_t latched = 0;
        uint32_t locked  = 0;

        bool     operator==(const Held&) const = default;
    };

    class Sticky {
      public:
        // How soon a second tap locks a modifier, in milliseconds.
        static constexpr uint64_t DOUBLE_TAP_MS = 500;

        // A modifier key, with its XKB mask, or another key, with 0.
        void     press(uint32_t mask, uint64_t nowMs);
        void     release(uint32_t mask, uint64_t nowMs);
        Held     held() const;
        void     reset();

      private:
        Held                         m_held;
        // The modifier pressed last, while no other key came: a tap so far.
        uint32_t                     m_tapping = 0;
        // Modifiers down now, by mask, and whether another key came meanwhile.
        uint32_t                     m_down    = 0;
        bool                         m_chord   = false;
        // The latched modifiers that a key now down used, cleared when it
        // is let go.
        uint32_t                     m_using = 0;
        std::map<uint32_t, uint64_t> m_tapped;
    };
}
