# Tray

The icons of the applications running in the background on the shell's
bars: the package `shapebit-tray`, a shell extension ([extension.qml](shell-extension/extension.qml)).

[Tray](shell-extension/Tray.qml) watches the applications that show an icon
(StatusNotifierItem) and keeps how the icons stand, side by side or
stacked, in `~/.config/shapebit/tray.json`; [TrayIcons](shell-extension/TrayIcons.qml) draws
them, and [TrayMenu](shell-extension/TrayMenu.qml) is an icon's menu. What is shown and how
far apart the icons stand is data in [tray.js](shell-extension/tray.js), tested by
[tst_tray.qml](shell-extension/tst_tray.qml).
