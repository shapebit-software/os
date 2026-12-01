# Tray

The icons of the applications running in the background on the shell's
bars: the package `shapebit-tray`, a shell extension ([extension.qml](extension.qml)).

[Tray](Tray.qml) watches the applications that show an icon
(StatusNotifierItem) and keeps how the icons stand, side by side or
stacked, in `~/.config/desktop/tray.json`; [TrayIcons](TrayIcons.qml) draws
them, and [TrayMenu](TrayMenu.qml) is an icon's menu. What is shown and how
far apart the icons stand is data in [tray.js](tray.js), tested by
[tst_tray.qml](tst_tray.qml).
