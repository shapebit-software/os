// What happens while the computer is idle or asleep, carried out by hypridle:
// the lock screen locks after the idle time in Settings (LockSettings.qml), and before the
// computer sleeps, which waits for it; the screens turn off after their own
// idle time and come back on with input or after sleep; and the computer
// sleeps after its own, which differs plugged in and on battery (idle.js). The shell writes
// hypridle's configuration from Settings and runs it again when they change.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.lock
import Quickshell.Services.UPower
import qs.services
import "idle.js" as Logic

Singleton {
    id: idle

    // hypridle's configuration file: one for each shell, in the runtime
    // directory, which goes with the session.
    readonly property string path: `${Quickshell.env("XDG_RUNTIME_DIR")}/shapebit/idle-${Quickshell.processId}.conf`
    // hypridle reaches this shell, by its process, through its IPC (Lock.qml).
    readonly property string lockCommand: `qs ipc --pid ${Quickshell.processId} call lock lock`
    // The computer sleeps after its own idle time, plugged in or on battery.
    readonly property int suspendAfter: UPower.onBattery ? LockSettings.suspendOnBatteryAfter : LockSettings.suspendPluggedInAfter
    readonly property string config: Logic.config({ lockCommand: lockCommand, lockAfter: LockSettings.lockAfter,
                                                    screenOffAfter: LockSettings.screenOffAfter, suspendAfter: suspendAfter })

    onConfigChanged: {
        hypridle.running = false;
        hypridle.running = true;
    }

    Process {
        id: hypridle

        // Those of shells that have ended go first: the session may have
        // started its shell again.
        command: ["sh", "-c", 'mkdir -p "${1%/*}" && for f in "${1%/*}"/idle-*.conf; do p=${f##*-}; '
            + 'kill -0 "${p%.conf}" 2>/dev/null || rm -f "$f"; done; printf %s "$2" >"$1" && exec hypridle --quiet --config "$1"',
            "sh", idle.path, idle.config]
        running: true
    }
}
