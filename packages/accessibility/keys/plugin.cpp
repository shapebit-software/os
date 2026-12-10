// The compositor's plugin for accessibility (README.md): the keyboard monitor
// that screen readers use (monitor.cpp), and sticky, slow, and bounce keys
// (aids.cpp), which the shell turns on with
// hl.plugin.accessibility.keys({ sticky, slow, bounce }), the delays in
// milliseconds (shell-extension/Accessibility.qml).
//
// Hyprland tells of a key before the keyboard's state takes it in: what the
// plugin drops, it cancels there, and keeps from the state too by a hook on
// IKeyboard::updateXkbStateWithKey, so that a dropped Shift shifts nothing.
// A slow key that comes due is told again, as the keyboard would.
#include <chrono>
#include <cstring>
#include <map>
#include <memory>
#include <optional>
#include <utility>

#include <lua.hpp>
#include <xkbcommon/xkbcommon.h>

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/debug/log/Logger.hpp>
#include <hyprland/src/devices/IKeyboard.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/managers/SeatManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopTimer.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>

#include "aids.hpp"
#include "monitor.hpp"

namespace {
    using UpdateXkb = void (*)(void*, uint32_t, bool);

    HANDLE                                           handle = nullptr;
    std::unique_ptr<monitor::KeyboardMonitor>        keyboardMonitor;
    CHyprSignalListener                              keyListener;
    CFunctionHook*                                   xkbHook = nullptr;
    aids::Filter                                     filter;
    aids::Sticky                                     sticky;
    // What sticky keys last put in the keyboard's modifiers.
    aids::Held                                       applied;
    bool                                             stickyChanged = false;
    // The key, in XKB's codes, whose next change the keyboard's state skips.
    std::optional<std::pair<uint32_t, bool>>         swallow;
    // A key the plugin tells itself, which it lets pass.
    bool                                             injecting = false;
    std::map<uint32_t, SP<CEventLoopTimer>>          slowTimers;

    uint64_t                                         nowMs() {
        return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
    }

    // The XKB mask of a modifier key, or 0 for any other key.
    uint32_t modifierMask(const SP<IKeyboard>& keyboard, xkb_keysym_t keysym) {
        const char* name = nullptr;
        switch (keysym) {
            case XKB_KEY_Shift_L:
            case XKB_KEY_Shift_R: name = XKB_MOD_NAME_SHIFT; break;
            case XKB_KEY_Control_L:
            case XKB_KEY_Control_R: name = XKB_MOD_NAME_CTRL; break;
            case XKB_KEY_Alt_L:
            case XKB_KEY_Alt_R:
            case XKB_KEY_Meta_L:
            case XKB_KEY_Meta_R: name = XKB_MOD_NAME_ALT; break;
            case XKB_KEY_Super_L:
            case XKB_KEY_Super_R: name = XKB_MOD_NAME_LOGO; break;
            default: return 0;
        }
        const auto index = xkb_keymap_mod_get_index(keyboard->m_xkbKeymap, name);
        return index == XKB_MOD_INVALID ? 0 : 1u << index;
    }

    // Puts what sticky keys hold in the keyboard's modifiers, which tells
    // the applications, once the keyboard's state has taken the key in.
    void applySticky(IKeyboard* keyboard) {
        stickyChanged    = false;
        const auto held  = sticky.held();
        if (held == applied || !keyboard)
            return;
        const auto& mods    = keyboard->m_modifiersState;
        const auto  latched = (mods.latched & ~applied.latched) | held.latched;
        const auto  locked  = (mods.locked & ~applied.locked) | held.locked;
        applied             = held;
        keyboard->updateModifiers(mods.depressed, latched, locked, mods.group);
    }

    void hkUpdateXkbStateWithKey(void* keyboard, uint32_t key, bool pressed) {
        if (swallow && *swallow == std::pair{key, pressed}) {
            swallow.reset();
            return;
        }
        reinterpret_cast<UpdateXkb>(xkbHook->m_original)(keyboard, key, pressed);
        if (stickyChanged)
            applySticky(static_cast<IKeyboard*>(keyboard));
    }

    // Tells the screen reader's monitor of a key; true if the key is its alone.
    bool monitored(const SP<IKeyboard>& keyboard, uint32_t code, bool pressed, uint32_t timeMs) {
        if (!keyboardMonitor || !keyboard->m_xkbState)
            return false;
        const auto           state = keyboard->m_xkbState;
        const monitor::Key key{
            .released = !pressed,
            .mods     = xkb_state_serialize_mods(state, XKB_STATE_MODS_EFFECTIVE),
            .keysym   = xkb_state_key_get_one_sym(state, code + 8),
            .unichar  = xkb_state_key_get_utf32(state, code + 8),
            .keycode  = static_cast<uint16_t>(code + 8),
            .timeMs   = timeMs,
        };
        const auto block = keyboardMonitor->process(key, keyboard->m_repeatDelay);
        if (block == monitor::Block::ModifierFirstPress)
            swallow = std::pair{code + 8, pressed};
        return block != monitor::Block::Pass;
    }

    void stickyKey(const SP<IKeyboard>& keyboard, uint32_t code, bool pressed) {
        if (!filter.settings.sticky || !keyboard->m_xkbState)
            return;
        const auto mask = modifierMask(keyboard, xkb_state_key_get_one_sym(keyboard->m_xkbState, code + 8));
        if (pressed)
            sticky.press(mask, nowMs());
        else
            sticky.release(mask, nowMs());
        stickyChanged = true;
    }

    // A slow key held long enough: told again, as the keyboard would.
    void slowKeyDue(uint32_t code) {
        slowTimers.erase(code);
        const auto keyboard = g_pSeatManager->m_keyboard.lock();
        if (!keyboard || !filter.due(code, nowMs()))
            return;
        injecting = true;
        keyboard->m_keyboardEvents.key.emit(IKeyboard::SKeyEvent{
            .timeMs  = static_cast<uint32_t>(nowMs()),
            .keycode = code,
            .state   = WL_KEYBOARD_KEY_STATE_PRESSED,
        });
        injecting = false;
        reinterpret_cast<UpdateXkb>(xkbHook->m_original)(keyboard.get(), code + 8, true);
        if (stickyChanged)
            applySticky(keyboard.get());
    }

    void onKey(const IKeyboard::SKeyEvent& event, Event::SCallbackInfo& info) {
        const auto keyboard = g_pSeatManager->m_keyboard.lock();
        if (!keyboard)
            return;
        const bool pressed = event.state == WL_KEYBOARD_KEY_STATE_PRESSED;
        if (!injecting) {
            const auto fate = filter.key(event.keycode, pressed, nowMs());
            if (fate != aids::Fate::Pass) {
                info.cancelled = true;
                swallow        = std::pair{event.keycode + 8, pressed};
                if (fate == aids::Fate::Wait) {
                    const uint32_t code = event.keycode;
                    auto           timer = makeShared<CEventLoopTimer>(
                        std::chrono::milliseconds(filter.settings.slowMs), [code](SP<CEventLoopTimer>, void*) { slowKeyDue(code); }, nullptr);
                    slowTimers[code] = timer;
                    g_pEventLoopManager->addTimer(timer);
                }
                return;
            }
        }
        stickyKey(keyboard, event.keycode, pressed);
        if (monitored(keyboard, event.keycode, pressed, event.timeMs))
            info.cancelled = true;
    }

    // hl.plugin.accessibility.keys({ sticky = bool, slow = ms, bounce = ms }).
    int luaKeys(lua_State* L) {
        if (!lua_istable(L, 1))
            return luaL_error(L, "hl.plugin.accessibility.keys: expected a table { sticky, slow, bounce }");
        lua_getfield(L, 1, "sticky");
        const bool stickyOn = lua_toboolean(L, -1);
        lua_getfield(L, 1, "slow");
        const int slow = static_cast<int>(lua_tointeger(L, -1));
        lua_getfield(L, 1, "bounce");
        const int bounce = static_cast<int>(lua_tointeger(L, -1));
        lua_pop(L, 3);

        filter.settings = {.sticky = stickyOn, .slowMs = std::max(0, slow), .bounceMs = std::max(0, bounce)};
        filter.reset();
        slowTimers.clear();
        sticky.reset();
        stickyChanged = true;
        applySticky(g_pSeatManager->m_keyboard.lock().get());
        return 0;
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE h) {
    handle = h;
    if (std::string{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash())
        throw std::runtime_error("accessibility: built for another Hyprland");

    // The function's address, as the dynamic linker resolves it from
    // Hyprland's exported symbols: Hyprland's own search by name needs nm,
    // which the image does not have. A pointer to a non-virtual member
    // function is its address first (the Itanium C++ ABI).
    auto       member  = &IKeyboard::updateXkbStateWithKey;
    void*      address = nullptr;
    static_assert(sizeof(member) >= sizeof(address));
    std::memcpy(&address, &member, sizeof(address));
    xkbHook = HyprlandAPI::createFunctionHook(handle, address, reinterpret_cast<void*>(&hkUpdateXkbStateWithKey));
    if (!xkbHook || !xkbHook->hook())
        throw std::runtime_error("accessibility: cannot hook the keyboard's state");

    keyListener = Event::bus()->m_events.input.keyboard.key.listen(
        [](const IKeyboard::SKeyEvent& event, Event::SCallbackInfo& info) { onKey(event, info); });

    try {
        keyboardMonitor = std::make_unique<monitor::KeyboardMonitor>(g_pCompositor->m_wlEventLoop);
    } catch (const sdbus::Error& error) {
        LOG(Log::ERR, "accessibility: no keyboard monitor for screen readers: {}", error.what());
    }

    if (!HyprlandAPI::addLuaFunction(handle, "accessibility", "keys", luaKeys))
        LOG(Log::ERR, "accessibility: cannot add hl.plugin.accessibility.keys");

    return {"accessibility", "A keyboard monitor for screen readers, and sticky, slow, and bounce keys", "ShapeBit", "1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    keyListener.reset();
    slowTimers.clear();
    keyboardMonitor.reset();
}
