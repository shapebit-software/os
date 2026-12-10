# Accessibility

The screen reader, zoom, filters, the keyboard's and the pointer's aids, the
on-screen keyboard, and live captions: the packages `shapebit-accessibility`
and `shapebit-accessibility-shell`. What a person sees is in the
[guide](../../guide/Accessibility.md).

## Goals

- Everything the desktop shows works without a pointer and is read by a
  screen reader: every control the shell draws has an accessible role and
  name and takes the keyboard (the shell's
  [test_accessible.py](../shell/tests/test_accessible.py) holds every
  extension to it, and `Press` in the shell's controls makes it one line).
- Reuse what is built in: Hyprland's zoom and screen shaders, Orca and
  espeak-ng, WirePlumber's mono audio, GNOME's settings that applications
  read, and dictation's speech model for captions. Build only what is
  missing on Hyprland: the keyboard monitor and the keyboard's aids.
- Nothing leaves the computer: captions are made on it, and the screen
  reader's voice is espeak-ng's.

## Parts

| Path | What it is |
| --- | --- |
| [keys/](keys/) | The compositor's plugin, C++ as Hyprland's plugins must be: `org.freedesktop.a11y.KeyboardMonitor` for screen readers (`monitor.cpp`, as GNOME's, KDE's, and niri's compositors offer it), and sticky, slow, and bounce keys (`aids.cpp`, decisions alone, which `tst_aids.cpp` tests). |
| [filters/](filters/) | The color filters, the compositor's screen shaders. |
| [on-screen-keyboard/](on-screen-keyboard/main.rs) | The on-screen keyboard's helper, Rust, while it shows: the letter rows of the active layout, from xkb, and Fcitx5's on-screen keyboard (its `virtualkeyboard` addon's D-Bus interfaces): what an input method composes and its candidates come to the keyboard, its keys and choices go to Fcitx5. |
| [shell-extension/](shell-extension/) | The shell extension `qs.accessibility`: Settings > Accessibility, the quick switches, the on-screen keyboard, the flash, dwell click's ring, and live captions; `Accessibility.qml` applies the settings. |
| `compositor/compositor.lua` | In the session's compositor: the shortcuts, loading the plugin, mouse keys, dwell click, and the bell. |
| `compositor/login.lua` | On the login screen, which has no shell: the screen reader's and zoom's shortcuts. |
| `shapebit-screen-reader.service` | Orca, which Settings starts and stops. |

The shell keeps the settings its own drawing follows (text size, contrast,
transparency, motion; [Settings.qml](../shell/quickshell/services/preferences/Settings.qml)),
and hands them to applications through GNOME's settings; increased contrast
puts ShapeBit's themes with more contrast, at 7 to 1, in place of the chosen
ones ([themes](../themes/README.md)).

## Guidelines

- The plugin is built against the exact Hyprland of the image
  (`hyprland_version`, from the image build); it loads only there.
- A setting that the compositor applies is a Lua call, guarded so that a
  compositor without the plugin or `compositor/compositor.lua` ignores it.
- Pointer-only interactions say what does the same without a pointer, in a
  comment starting "Pointer only:".

## Not yet implemented ([#56](https://github.com/shapebit-software/os/issues/56))

- The installer's medium has no screen reader: the installer runs in cage,
  which has no keyboard monitor.
- On the login screen, the screen reader still needs checking on hardware:
  it runs as the greeter's user, whose sound may not be started.
- Sticky keys were checked with their decisions' tests and in a nested
  compositor with a virtual keyboard, which sets its own modifiers; a real
  keyboard is still to be checked on a machine.
- Mouse keys cannot hold a button for dragging: wlrctl only clicks.
- The on-screen keyboard was checked with its tests and a made-up Fcitx5;
  typing pinyin in a session is still to be checked on a machine. Keys go
  through wtype unless an input method is active: Fcitx5 takes the keyboard's
  keys only while a text field has its focus.
