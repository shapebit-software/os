# Devices

The battery, the display's brightness, the displays, and the mice and
touchpads, as the shell shows them: the package `shapebit-devices`, a shell
extension ([extension.qml](extension.qml)).

The battery and the brightness are items on the bars, shown only where the
computer has them, each with its panel. Settings > Display and Mouse change
the displays and pointers, which [DevicesSettings](DevicesSettings.qml)
keeps in `~/.config/desktop/devices.json`; [Displays](Displays.qml) also
writes the displays' rules to `~/.config/desktop/displays.lua`, which the
compositor runs as it starts.
