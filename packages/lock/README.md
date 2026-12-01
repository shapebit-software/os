# Lock

The lock screen, and what happens while the computer is idle: the package
`shapebit-lock`, a shell extension ([extension.qml](extension.qml)).

[Lock](Lock.qml) locks the session and checks the password through PAM;
[LockSurface](LockSurface.qml) covers every screen meanwhile, with the
time, the notifications, the input language, and the person. [Idle](Idle.qml)
runs hypridle, which locks after the idle time and before the computer
sleeps, and turns the screens off, as [LockSettings](LockSettings.qml)
keeps them in `~/.config/desktop/lock.json`. The extension provides
`lock`, which the shell needs: its shortcuts work on the lock screen only
where an extension says so.
