// A notification as the homes run out of room (home-sizes state,
// packages/homes): once as the room left gets low, again if it gets critical
// or full, and anew after it was fine again (about.js, warns). Opening it
// opens Settings > About, with its Storage page.
pragma Singleton
pragma Translator: "about"
import QtQuick
import Quickshell
import Quickshell.Io
import qs.about
import qs.notifications
import "about.js" as Logic

Singleton {
    id: warning

    // ok, low, critical, or full, as last read.
    property string level: "ok"
    // The last level told; ok when none is due.
    property string told: "ok"

    Timer {
        interval: 5 * 60 * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: reader.running = true
    }

    Process {
        id: reader

        command: ["/usr/libexec/home-sizes", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                let state;
                try {
                    state = JSON.parse(text);
                } catch (e) {
                    return;
                }
                warning.level = state.level;
                if (Logic.warns(state.level, warning.told)) {
                    const left = About.size(state.left);
                    if (state.level === "full")
                        Notifications.post(qsTr("Storage"), "drive-harddisk", qsTr("The disk is full"),
                            qsTr("Files can't be saved until you empty the trash or remove what you don't need."), "settings:about", false);
                    else if (state.level === "critical")
                        Notifications.post(qsTr("Storage"), "drive-harddisk", qsTr("The disk is almost full"),
                            qsTr("Only %1 left. Empty the trash or remove what you don't need.").arg(left), "settings:about", false);
                    else
                        Notifications.post(qsTr("Storage"), "drive-harddisk", qsTr("The disk is getting full"),
                            qsTr("%1 left. Empty the trash or remove what you don't need.").arg(left), "settings:about", false);
                }
                warning.told = Logic.told(state.level, warning.told);
            }
        }
    }
}
