// The power button, as Settings > Power chooses (DevicesSettings.qml): it
// shows the system menu, suspends, or powers off. The shell holds logind's
// handle-power-key inhibitor, so that logind leaves the key to it, as long
// as the shell runs; holding the button down still powers off at once.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.devices

Singleton {
    // "System menu", "Suspend", or "Power off".
    readonly property var choices: ["System menu", "Suspend", "Power off"]

    // The button was pressed, on the focused screen. On the lock screen,
    // where there is no system menu, it suspends.
    function press(screen: string) {
        const locked = Extensions.provided("lock")?.locked ?? false;
        const choice = DevicesSettings.powerButton;
        if (choice === "Power off")
            Quickshell.execDetached(["systemctl", "poweroff"]);
        else if (choice === "Suspend" || locked)
            Quickshell.execDetached(["systemctl", "suspend"]);
        else
            Extensions.shortcuts["system"]?.run(screen);
    }

    Process {
        command: ["systemd-inhibit", "--what=handle-power-key", "--who=Desktop", "--why=Settings > Power chooses what the power button does",
                  "--mode=block", "setpriv", "--pdeathsig", "TERM", "sleep", "infinity"]
        running: true
    }
}
