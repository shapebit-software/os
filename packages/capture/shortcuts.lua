-- Capture's shortcuts, which the compositor binds (windows/compositor/shortcuts.lua,
-- shortcuts.load) and capture's extension.qml answers. With Alt, Print is SysRq,
-- so it is bound by its place.
local print = "code:107"
shortcuts.bind(print, "Capture", shortcuts.shell("capture"))
shortcuts.bind("ALT + " .. print, "Capture window", shortcuts.shell("capture-window"))
shortcuts.bind("SUPER + " .. print, "Capture screen", shortcuts.shell("capture-screen"))
shortcuts.bind("SHIFT + " .. print, "Record", shortcuts.shell("capture-record"))
