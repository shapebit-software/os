# Clock

The clock on the shell's bars, how times and dates read across the desktop,
and the time's rows in Settings > Language & Region, the language's section:
the package `shapebit-clock`, a shell extension ([extension.qml](shell-extension/extension.qml)).

[Time](shell-extension/Time.qml) keeps the time format, the region's date format, and what
the clock on a bar shows (the weekday, the date, and the seconds, which are
off at first), in `~/.config/shapebit/clock.json`, and gives the patterns
([clock.js](shell-extension/clock.js)) that other extensions format with, such as the lock screen's; it changes the system's
time zone and network time through timedatectl.
