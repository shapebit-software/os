// The keyboard monitor that screen readers such as Orca use on Wayland:
// org.freedesktop.a11y.KeyboardMonitor, on the session bus as
// org.freedesktop.a11y.Manager at /org/freedesktop/a11y/Manager, as GNOME's
// and KDE's compositors and niri offer it. A client watches every key, grabs
// every key, or grabs some: its modifiers, such as Insert, and keystrokes.
// A grabbed key goes to the client alone; a grabbed modifier pressed twice
// quickly passes, as Insert does for a person who wants it.
#pragma once

#include <cstdint>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include <sdbus-c++/sdbus-c++.h>
#include <wayland-server-core.h>

namespace monitor {

    // What becomes of a key: it passes, as if no client were there; it goes
    // to clients alone; or it does and, as the first press of a grabbed
    // modifier, does not change the keyboard's modifiers either.
    enum class Block {
        Pass,
        Block,
        ModifierFirstPress,
    };

    struct Key {
        bool     released = false;
        // The modifiers in effect, as an XKB mask.
        uint32_t mods    = 0;
        uint32_t keysym  = 0;
        uint32_t unichar = 0;
        // XKB's keycode: evdev's plus 8.
        uint16_t keycode = 0;
        uint64_t timeMs  = 0;
    };

    class KeyboardMonitor {
      public:
        // Serves on the session bus, its messages answered in `loop`.
        explicit KeyboardMonitor(wl_event_loop* loop);
        ~KeyboardMonitor();

        // Tells the clients of a key as they asked, and says whether it is
        // theirs alone. `repeatDelayMs` is how soon a grabbed modifier's
        // second press passes.
        Block process(const Key& key, uint64_t repeatDelayMs);

        bool  serving() const;

      private:
        struct Client {
            bool                                     watched = false;
            bool                                     grabbed = false;
            std::set<uint32_t>                       modifiers;
            std::vector<std::pair<uint32_t, uint32_t>> keystrokes;
        };

        Client& sender();
        void    rebuild();
        bool    grabs(const Client& client, const Key& key) const;
        void    emit(const std::string& to, const Key& key);
        void    dispatch();

        static int readable(int fd, uint32_t mask, void* data);

        std::unique_ptr<sdbus::IConnection> m_connection;
        std::unique_ptr<sdbus::IObject>     m_object;
        std::unique_ptr<sdbus::IProxy>      m_bus;
        std::vector<wl_event_source*>       m_sources;

        std::map<std::string, Client>       m_clients;
        std::set<uint32_t>                  m_grabbedModifiers;
        std::map<uint32_t, uint64_t>        m_modifierPressed;
        std::set<uint32_t>                  m_suppressed;
    };
}
