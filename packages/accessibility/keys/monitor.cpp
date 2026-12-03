#include "monitor.hpp"

namespace monitor {

    static const sdbus::InterfaceName INTERFACE{"org.freedesktop.a11y.KeyboardMonitor"};

    KeyboardMonitor::KeyboardMonitor(wl_event_loop* loop) {
        m_connection = sdbus::createSessionBusConnection();
        m_object     = sdbus::createObject(*m_connection, sdbus::ObjectPath{"/org/freedesktop/a11y/Manager"});
        m_object
            ->addVTable(sdbus::registerMethod("GrabKeyboard").implementedAs([this] { sender().grabbed = true; }),
                        sdbus::registerMethod("UngrabKeyboard").implementedAs([this] { sender().grabbed = false; }),
                        sdbus::registerMethod("WatchKeyboard").implementedAs([this] { sender().watched = true; }),
                        sdbus::registerMethod("UnwatchKeyboard").implementedAs([this] { sender().watched = false; }),
                        sdbus::registerMethod("SetKeyGrabs")
                            .withInputParamNames("modifiers", "keystrokes")
                            .implementedAs([this](const std::vector<uint32_t>& modifiers, const std::vector<sdbus::Struct<uint32_t, uint32_t>>& keystrokes) {
                                auto& client     = sender();
                                client.modifiers = {modifiers.begin(), modifiers.end()};
                                client.keystrokes.clear();
                                for (const auto& keystroke : keystrokes)
                                    client.keystrokes.emplace_back(std::get<0>(keystroke), std::get<1>(keystroke));
                                rebuild();
                            }),
                        sdbus::registerSignal("KeyEvent")
                            .withParameters<bool, uint32_t, uint32_t, uint32_t, uint16_t>("released", "state", "keysym", "unichar", "keycode"))
            .forInterface(INTERFACE);

        // A client that leaves loses its grabs.
        m_bus = sdbus::createProxy(*m_connection, sdbus::ServiceName{"org.freedesktop.DBus"}, sdbus::ObjectPath{"/org/freedesktop/DBus"});
        m_bus->uponSignal(sdbus::SignalName{"NameOwnerChanged"})
            .onInterface(sdbus::InterfaceName{"org.freedesktop.DBus"})
            .call([this](const std::string& name, const std::string&, const std::string& owner) {
                if (owner.empty() && m_clients.erase(name))
                    rebuild();
            });

        m_connection->requestName(sdbus::ServiceName{"org.freedesktop.a11y.Manager"});

        const auto poll = m_connection->getEventLoopPollData();
        for (const int fd : {poll.fd, poll.eventFd}) {
            if (fd >= 0)
                m_sources.push_back(wl_event_loop_add_fd(loop, fd, WL_EVENT_READABLE, readable, this));
        }
        dispatch();
    }

    KeyboardMonitor::~KeyboardMonitor() {
        for (auto* source : m_sources)
            wl_event_source_remove(source);
    }

    bool KeyboardMonitor::serving() const {
        return m_connection != nullptr;
    }

    int KeyboardMonitor::readable(int, uint32_t, void* data) {
        static_cast<KeyboardMonitor*>(data)->dispatch();
        return 0;
    }

    void KeyboardMonitor::dispatch() {
        while (m_connection->processPendingEvent()) {
        }
    }

    KeyboardMonitor::Client& KeyboardMonitor::sender() {
        return m_clients[m_object->getCurrentlyProcessedMessage().getSender()];
    }

    void KeyboardMonitor::rebuild() {
        m_grabbedModifiers.clear();
        for (const auto& [_, client] : m_clients)
            m_grabbedModifiers.insert(client.modifiers.begin(), client.modifiers.end());
    }

    bool KeyboardMonitor::grabs(const Client& client, const Key& key) const {
        if (client.grabbed)
            return true;
        for (const auto modifier : client.modifiers) {
            // This is a grabbed modifier, or one is down.
            if (modifier == key.keysym || m_suppressed.contains(modifier))
                return true;
        }
        for (const auto& [keysym, mods] : client.keystrokes) {
            if (keysym == key.keysym && mods == key.mods)
                return true;
        }
        return false;
    }

    void KeyboardMonitor::emit(const std::string& to, const Key& key) {
        auto signal = m_object->createSignal(INTERFACE, sdbus::SignalName{"KeyEvent"});
        signal.setDestination(to);
        signal << key.released << key.mods << key.keysym << key.unichar << key.keycode;
        m_object->emitSignal(signal);
    }

    Block KeyboardMonitor::process(const Key& key, uint64_t repeatDelayMs) {
        for (const auto& [name, client] : m_clients) {
            if (client.watched || grabs(client, key))
                emit(name, key);
        }

        // A grabbed modifier pressed twice quickly passes, its release too.
        if (m_grabbedModifiers.contains(key.keysym)) {
            if (key.released) {
                if (!m_suppressed.contains(key.keysym))
                    return Block::Pass;
            } else {
                const auto last               = m_modifierPressed[key.keysym];
                m_modifierPressed[key.keysym] = key.timeMs;
                if (last && key.timeMs - last <= repeatDelayMs)
                    return Block::Pass;
            }
        }

        bool block = false;
        if (key.released)
            block = m_suppressed.erase(key.keysym) > 0;
        else if (m_suppressed.contains(key.keysym))
            block = true;
        else {
            for (const auto& [_, client] : m_clients) {
                if (grabs(client, key)) {
                    m_suppressed.insert(key.keysym);
                    block = true;
                    break;
                }
            }
        }

        if (!block)
            return Block::Pass;
        return m_grabbedModifiers.contains(key.keysym) ? Block::ModifierFirstPress : Block::Block;
    }
}
