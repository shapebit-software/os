-- Accessibility on the login screen (packages/login/compositor.lua loads this
-- where it is): the same shortcuts as in the session, done in the compositor
-- alone, as no shell runs there. Super+Alt+S starts and stops the screen
-- reader, which hears the keyboard through the plugin (keys/); Super+Alt+8
-- zooms around the pointer, and Super+= or - zooms more or less.

local plugin = "/usr/lib64/desktop/accessibility.so"
hl.permission({ binary = "^" .. plugin:gsub("%.", "%%.") .. "$", type = "plugin", mode = "allow" })
hl.plugin.load(plugin)

local levels = { 1, 1.5, 2, 3, 4, 6, 8 }
local zoom = 1

local function zoomTo(index)
    zoom = math.max(1, math.min(#levels, index))
    hl.config({ cursor = { zoom_factor = levels[zoom] } })
end

hl.bind("SUPER + ALT + code:17", function() zoomTo(zoom > 1 and 1 or 3) end)
hl.bind("SUPER + code:21", function() zoomTo(zoom + 1) end, { repeating = true })
hl.bind("SUPER + code:20", function() zoomTo(zoom - 1) end, { repeating = true })
hl.bind("SUPER + ALT + S", hl.dsp.exec_cmd("sh -c 'pkill -x orca || exec orca --replace'"))
