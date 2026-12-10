-- Accessibility in the compositor (packages/accessibility/README.md), which
-- the compositor loads with the shortcuts (windows/compositor/shortcuts.lua,
-- shortcuts.load): its shortcuts; its plugin, which lets a screen reader hear
-- the keyboard and gives sticky, slow, and bounce keys (keys/); mouse keys and
-- dwell click, which the shell turns on through the global `accessibility`
-- (shell-extension/Accessibility.qml); and a window's bell, which the shell may flash.
-- Clicks go through wlrctl, a virtual pointer; the pointer moves in here.

-- The session's compositor asks before it loads a plugin (enforce_permissions);
-- this one it allows, by its path, as a regular expression (RE2).
hl.permission({ binary = "^/usr/lib64/shapebit/accessibility\\.so$", type = "plugin", mode = "allow" })
hl.plugin.load("/usr/lib64/shapebit/accessibility.so")

local shell, held, locked = shortcuts.shell, shortcuts.held, shortcuts.locked
-- The keys by their place: 8, =, and -, whatever the layout types there.
-- One shortcut for each.
shortcuts.bind("SUPER + ALT + S", "Screen reader", shell("screen-reader"), locked)
shortcuts.bind("SUPER + ALT + code:17", "Zoom", shell("zoom"), locked)
shortcuts.bind("SUPER + code:21", "Zoom in", shell("zoom-in"), held)
shortcuts.bind("SUPER + code:20", "Zoom out", shell("zoom-out"), held)
shortcuts.bind("SUPER + K", "On-screen keyboard", shell("keyboard"))

-- A window's bell, for Settings > Accessibility > Flash the screen, as a
-- custom event (shell-extension/Accessibility.qml).
hl.on("window.bell", function() hl.dispatch(hl.dsp.event("bell")) end)

accessibility = {}

local function click(button)
    hl.exec_cmd("wlrctl pointer click " .. button)
end

-- Mouse keys: the number pad moves the pointer, faster the longer a key is
-- held, with NumLock on or off; 5 clicks with the button chosen by /, *, or
-- -, and + double-clicks. Bound only while on, so the pad types otherwise.
local mouse = { binds = {}, button = "left", speed = 0, timer = nil }
local moves = {
    { { "KP_4", "KP_Left" }, -1, 0 }, { { "KP_6", "KP_Right" }, 1, 0 },
    { { "KP_8", "KP_Up" }, 0, -1 }, { { "KP_2", "KP_Down" }, 0, 1 },
    { { "KP_7", "KP_Home" }, -1, -1 }, { { "KP_9", "KP_Prior" }, 1, -1 },
    { { "KP_1", "KP_End" }, -1, 1 }, { { "KP_3", "KP_Next" }, 1, 1 },
}

-- How far a step goes, from 2 pixels to 40, as a key keeps repeating: the
-- step and the speed after it.
function accessibility.step(speed)
    local next = math.min(speed + 1, 20)
    return math.min(2 * next, 40), next
end

local function move(dx, dy)
    return function()
        local step
        step, mouse.speed = accessibility.step(mouse.speed)
        local at = hl.get_cursor_pos()
        if at then hl.dispatch(hl.dsp.cursor.move({ x = at.x + dx * step, y = at.y + dy * step })) end
    end
end

-- Whether a key that moves the pointer is down.
local function moving()
    for _, entry in ipairs(moves) do
        for _, key in ipairs(entry[1]) do
            if hl.is_key_down(key) then return true end
        end
    end
    return false
end

function accessibility.mouseKeys(on)
    for _, bind in ipairs(mouse.binds) do bind:remove() end
    mouse.binds = {}
    if mouse.timer then mouse.timer:set_enabled(false) end
    mouse.timer = nil
    if not on then return end
    -- The pointer starts slow again once no key moves it.
    mouse.timer = hl.timer(function() if not moving() then mouse.speed = 0 end end, { timeout = 150, type = "repeat" })
    local function add(key, action, options)
        mouse.binds[#mouse.binds + 1] = hl.bind(key, action, options)
    end
    for _, entry in ipairs(moves) do
        for _, key in ipairs(entry[1]) do add(key, move(entry[2], entry[3]), { repeating = true }) end
    end
    for _, key in ipairs({ "KP_5", "KP_Begin" }) do add(key, function() click(mouse.button) end) end
    add("KP_Divide", function() mouse.button = "left" end)
    add("KP_Multiply", function() mouse.button = "middle" end)
    add("KP_Subtract", function() mouse.button = "right" end)
    add("KP_Add", function() click(mouse.button); click(mouse.button) end)
end

-- Dwell click: resting the pointer for `ms` clicks once; it clicks again
-- only after it has moved. Each step is told to the shell, which draws the
-- time passing around the pointer: "dwell <0 to 1> <x> <y>".
local dwell = { timer = nil, still = 0, armed = false, at = nil }

-- Whether the pointer moved more than a few pixels, as a hand rests.
function accessibility.moved(a, b)
    return not a or not b or math.abs(a.x - b.x) > 3 or math.abs(a.y - b.y) > 3
end

function accessibility.dwell(ms)
    if dwell.timer then dwell.timer:set_enabled(false) end
    dwell.timer = nil
    if not ms or ms <= 0 then return end
    local tick = 100
    dwell.timer = hl.timer(function()
        local at = hl.get_cursor_pos()
        if accessibility.moved(at, dwell.at) then
            -- The ring goes, if it was there.
            if dwell.still > 0 and at then hl.dispatch(hl.dsp.event(string.format("dwell 0 %d %d", at.x, at.y))) end
            dwell.at, dwell.still, dwell.armed = at, 0, true
            return
        end
        if not dwell.armed then return end
        dwell.still = dwell.still + tick
        hl.dispatch(hl.dsp.event(string.format("dwell %.2f %d %d", math.min(dwell.still / ms, 1), at.x, at.y)))
        if dwell.still >= ms then
            dwell.armed = false
            click("left")
        end
    end, { timeout = tick, type = "repeat" })
end
