-- Accessibility on the login screen (packages/login/session/compositor.lua loads this
-- where it is): the same shortcuts as in the session, done in the compositor
-- alone, as no shell runs there. Super+Alt+S starts and stops the screen
-- reader, which hears the keyboard through the plugin (keys/); Super+Alt+8
-- zooms around the pointer, and Super+= or - zooms more or less.

-- Allowed by its path, as a regular expression (RE2), as in the session,
-- whose compositor asks before it loads a plugin.
hl.permission({ binary = "^/usr/lib64/shapebit/accessibility\\.so$", type = "plugin", mode = "allow" })
hl.plugin.load("/usr/lib64/shapebit/accessibility.so")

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
