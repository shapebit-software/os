-- The devices' shortcuts, which the compositor binds (windows/compositor/shortcuts.lua,
-- shortcuts.load): the power button, which does what Settings > Power
-- chooses (PowerButton.qml), on the lock screen too.
shortcuts.bind("XF86PowerOff", "Power button", shortcuts.shell("power-button"), shortcuts.locked)
