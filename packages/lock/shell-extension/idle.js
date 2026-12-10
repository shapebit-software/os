.pragma library
// hypridle's configuration (Idle.qml), from the idle times, in seconds, 0
// for never: { lockCommand, lockAfter, screenOffAfter, suspendAfter }. Pure,
// so that tst_idle.qml checks it.

var screensOn = `hyprctl dispatch 'hl.dsp.dpms("on")'`;

function listener(timeout, onTimeout, onResume) {
    return timeout > 0 ? ["listener {", `    timeout = ${timeout}`, `    on-timeout = ${onTimeout}`,
                          ...onResume ? [`    on-resume = ${onResume}`] : [], "}"] : [];
}

function config(s) {
    return [
        "general {",
        `    lock_cmd = ${s.lockCommand}`,
        `    before_sleep_cmd = ${s.lockCommand}`,
        `    after_sleep_cmd = ${screensOn}`,
        // Sleep waits until the screen is locked.
        "    inhibit_sleep = 3",
        "}",
        ...listener(s.lockAfter, s.lockCommand),
        ...listener(s.screenOffAfter, `hyprctl dispatch 'hl.dsp.dpms("off")'`, screensOn),
        // Locks first, as sleep waits for it (before_sleep_cmd).
        ...listener(s.suspendAfter, "systemctl suspend"),
    ].join("\n") + "\n";
}
