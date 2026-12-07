-- Dictation's shortcuts, which the compositor binds (windows/compositor/shortcuts.lua,
-- shortcuts.load). A tap starts and stops dictation; held, it listens until
-- let go. With Shift, the words are only copied.
shortcuts.bind("SUPER + D", "Dictate", shortcuts.shell("dictate"))
hl.bind("SUPER + D", shortcuts.shell("dictate-release"), { release = true })
shortcuts.bind("SUPER + SHIFT + D", "Dictate, only to copy", shortcuts.shell("dictate-copy"))
hl.bind("SUPER + SHIFT + D", shortcuts.shell("dictate-release"), { release = true })
-- Tidy up what was dictated last, in its place, with the assistant's model.
shortcuts.bind("SUPER + T", "Tidy up dictation", shortcuts.shell("tidy"))
