# Lock

The lock screen, and what happens while the computer is idle: the package
`shapebit-lock`, a shell extension ([extension.qml](extension.qml)).

[Lock](Lock.qml) locks the session and checks the password through PAM;
[LockSurface](LockSurface.qml) covers every screen meanwhile, with the
time, the notifications, the input language, and the person. [Idle](Idle.qml)
runs hypridle ([idle.js](idle.js)), which locks after the idle time and
before the computer sleeps, turns the screens off, and suspends after the
time chosen plugged in or on battery, as [LockSettings](LockSettings.qml)
keeps them in `~/.config/desktop/lock.json`: locking in Settings > Account,
the rest in Settings > Power. The extension provides
`lock`, which the shell needs: its shortcuts work on the lock screen only
where an extension says so.
