# Lock

The lock screen, and what happens while the computer is idle: the package
`shapebit-lock`, a shell extension ([extension.qml](shell-extension/extension.qml)).

[Lock](shell-extension/Lock.qml) locks the session and checks the password through PAM;
[LockSurface](shell-extension/LockSurface.qml) covers every screen meanwhile, with the
time, the notifications, the input language, and the person. [Idle](shell-extension/Idle.qml)
runs hypridle ([idle.js](shell-extension/idle.js)), which locks after the idle time and
before the computer sleeps, turns the screens off, and suspends after the
time chosen plugged in or on battery, as [LockSettings](shell-extension/LockSettings.qml)
keeps them in `~/.config/shapebit/lock.json`: locking in Settings > Account,
the rest in Settings > Power. The extension provides
`lock`, which the shell needs: its shortcuts work on the lock screen only
where an extension says so.
