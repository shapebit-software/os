// What the lock screen adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/lock.qml, with its
// QML as the module qs.lock beside it: the lock screen and hypridle, from
// the start; when to lock, in Settings > Account, and when to turn the
// screens off and sleep, in Settings > Power;
// the lock shortcut; and `lock`, which it provides to the shell and others.
import QtQuick
import Quickshell.Services.UPower
import qs.lock
import qs.services

Extension {
    // hypridle runs from the start (Idle.qml) and locks through the lock
    // screen, so both start with the shell rather than when first used.
    readonly property string idle: Idle.config
    readonly property bool locked: Lock.locked

    name: "lock"
    api: 2
    shortcuts: ({ "lock": () => Lock.lock() })
    provides: ({ lock: Lock })
    rows: ({ account: [
        { label: "Lock automatically", detail: "After the screen has been idle", kind: "choice",
          options: Object.keys(LockSettings.lockTimes), selected: LockSettings.autolock,
          select: o => LockSettings.autolock = o },
    ], power: [
        { label: "When idle", kind: "heading" },
        { label: "Turn screen off", detail: "After the screen has been idle", kind: "choice",
          options: Object.keys(LockSettings.screenOffTimes), selected: LockSettings.screenOff,
          select: o => LockSettings.screenOff = o },
        { label: UPower.displayDevice.isLaptopBattery ? "Suspend when plugged in" : "Suspend", kind: "choice",
          detail: "After the computer has been idle; it locks first",
          options: Object.keys(LockSettings.suspendTimes), selected: LockSettings.suspendPluggedIn,
          select: o => LockSettings.suspendPluggedIn = o },
        ...(UPower.displayDevice.isLaptopBattery ? [{ label: "Suspend on battery", kind: "choice",
          detail: "After the computer has been idle; it locks first",
          options: Object.keys(LockSettings.suspendTimes), selected: LockSettings.suspendOnBattery,
          select: o => LockSettings.suspendOnBattery = o }] : []),
    ] })
}
