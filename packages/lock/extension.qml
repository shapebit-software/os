// What the lock screen adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/lock.qml, with its
// QML as the module qs.lock beside it: the lock screen and hypridle, from
// the start; when to lock, in Settings > Account, and when to turn the
// screens off and sleep, in Settings > Power;
// the lock shortcut; and `lock`, which it provides to the shell and others.
pragma Translator: "lock"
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
    // The times as people read them; the settings keep the keys.
    readonly property var times: ({ "1 min": qsTr("1 min"), "2 min": qsTr("2 min"), "5 min": qsTr("5 min"), "10 min": qsTr("10 min"),
        "15 min": qsTr("15 min"), "30 min": qsTr("30 min"), "1 hour": qsTr("1 hour"), "Never": qsTr("Never") })
    rows: ({ account: [
        { label: qsTr("Lock automatically"), detail: qsTr("After the screen has been idle"), kind: "choice",
          options: Object.keys(LockSettings.lockTimes).map(k => [times[k] ?? k, k]), selected: LockSettings.autolock,
          select: o => LockSettings.autolock = o },
    ], power: [
        { label: qsTr("When idle"), kind: "heading" },
        { label: qsTr("Turn screen off"), detail: qsTr("After the screen has been idle"), kind: "choice",
          options: Object.keys(LockSettings.screenOffTimes).map(k => [times[k] ?? k, k]), selected: LockSettings.screenOff,
          select: o => LockSettings.screenOff = o },
        { label: UPower.displayDevice.isLaptopBattery ? qsTr("Suspend when plugged in") : qsTr("Suspend"), kind: "choice",
          detail: qsTr("After the computer has been idle; it locks first"),
          options: Object.keys(LockSettings.suspendTimes).map(k => [times[k] ?? k, k]), selected: LockSettings.suspendPluggedIn,
          select: o => LockSettings.suspendPluggedIn = o },
        ...(UPower.displayDevice.isLaptopBattery ? [{ label: qsTr("Suspend on battery"), kind: "choice",
          detail: qsTr("After the computer has been idle; it locks first"),
          options: Object.keys(LockSettings.suspendTimes).map(k => [times[k] ?? k, k]), selected: LockSettings.suspendOnBattery,
          select: o => LockSettings.suspendOnBattery = o }] : []),
    ] })
}
