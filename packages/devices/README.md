# Devices

The battery, the display's brightness, the displays, and the mice and
touchpads, as the shell shows them: the package `shapebit-devices`, a shell
extension ([extension.qml](shell-extension/extension.qml)).

The battery and the brightness are items on the bars, shown only where the
computer has them, each with its panel. Settings > Display and Mouse &
Touchpad change the displays and pointers, which
[DevicesSettings](shell-extension/DevicesSettings.qml) keeps in
`~/.config/shapebit/devices.json`; [Displays](shell-extension/displays/Displays.qml) also writes the
displays' rules to `~/.config/shapebit/displays.lua`, which the compositor
runs as it starts.

- Brightness covers the built-in display's backlight (brightnessctl) and
  external displays that answer DDC/CI (ddcutil, [brightness.js](shell-extension/brightness/brightness.js)),
  each with its slider in the panel. ddcutil finds them as the shell starts
  and when screens change, which takes a second or two; a display that does
  not answer DDC/CI, or whose DDC/CI is off in its own menu, has none.
- A display offers only the scales the compositor takes at its resolution,
  in 120ths at which both sides come to whole pixels, such as 160% in place
  of 150% at 2560 × 1600 ([displays.js](shell-extension/displays/displays.js)).
- Settings > Power has the power mode (power-profiles-daemon), what the
  power button does ([PowerButton](shell-extension/PowerButton.qml), which holds logind's
  `handle-power-key` inhibitor while the shell runs, and binds the key in
  [shortcuts.lua](shortcuts.lua)), and whether the battery stops charging
  early, where UPower can make it ([battery.js](shell-extension/battery/battery.js)); the lock
  screen adds when the screens turn off and the computer suspends.
- [Pointer](shell-extension/pointer/Pointer.qml) looks for mice and touchpads again whenever udev
  says an input device came or went, and turns touchpads off while a mouse is
  plugged in, if the person says so; a touchpad's own mouse, a pointing
  stick, or a virtual pointer is not a mouse ([pointer.js](shell-extension/pointer/pointer.js)).
