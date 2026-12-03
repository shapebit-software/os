#include "aids.hpp"

namespace aids {

    Fate Filter::key(uint32_t code, bool pressed, uint64_t nowMs) {
        if (!pressed) {
            m_released[code] = nowMs;
            if (m_dropped.erase(code))
                return Fate::Drop;
            if (m_waiting.erase(code))
                return Fate::Drop;
            m_accepted.erase(code);
            return Fate::Pass;
        }
        if (settings.bounceMs > 0) {
            const auto last = m_released.find(code);
            if (last != m_released.end() && nowMs - last->second < static_cast<uint64_t>(settings.bounceMs)) {
                m_dropped.insert(code);
                return Fate::Drop;
            }
        }
        if (settings.slowMs > 0) {
            m_waiting[code] = nowMs;
            return Fate::Wait;
        }
        return Fate::Pass;
    }

    bool Filter::due(uint32_t code, uint64_t nowMs) {
        const auto waiting = m_waiting.find(code);
        if (waiting == m_waiting.end() || nowMs - waiting->second < static_cast<uint64_t>(settings.slowMs))
            return false;
        m_waiting.erase(waiting);
        m_accepted.insert(code);
        return true;
    }

    void Filter::reset() {
        m_waiting.clear();
        m_accepted.clear();
        m_dropped.clear();
        m_released.clear();
    }

    void Sticky::press(uint32_t mask, uint64_t) {
        if (mask) {
            m_down |= mask;
            m_tapping = m_down == mask ? mask : 0;
            return;
        }
        // Another key: a chord with the modifiers held, or the next key of
        // the latched ones.
        if (m_down)
            m_chord = true;
        m_tapping = 0;
        m_using |= m_held.latched;
    }

    void Sticky::release(uint32_t mask, uint64_t nowMs) {
        if (!mask) {
            m_held.latched &= ~m_using;
            m_using = 0;
            return;
        }
        m_down &= ~mask;
        const bool tap = m_tapping == mask && !m_chord;
        if (!m_down)
            m_chord = false;
        m_tapping = 0;
        if (!tap)
            return;
        const auto last = m_tapped.find(mask);
        const bool twice = last != m_tapped.end() && nowMs - last->second < DOUBLE_TAP_MS;
        m_tapped[mask] = nowMs;
        if (m_held.locked & mask) {
            m_held.locked &= ~mask;
            m_held.latched &= ~mask;
        } else if ((m_held.latched & mask) && twice) {
            m_held.latched &= ~mask;
            m_held.locked |= mask;
        } else if (m_held.latched & mask) {
            m_held.latched &= ~mask;
        } else {
            m_held.latched |= mask;
        }
    }

    Held Sticky::held() const {
        return m_held;
    }

    void Sticky::reset() {
        *this = Sticky{};
    }
}
