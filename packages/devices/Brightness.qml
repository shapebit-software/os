// The brightness of the displays: the built-in one's backlight, through
// brightnessctl, which sets it without administrator rights through logind,
// and external displays that answer DDC/CI, through ddcutil, which reaches
// their I2C buses through its udev rule (brightness.js). Computers without a
// backlight, such as most desktops, have only those. The brightness keys
// change the backlight in the compositor; the panel reads every display
// again when it opens. ddcutil finds the displays as the shell starts and
// when they change, which takes a second or two, and sets a display's at
// most a few times a second, as DDC/CI is slow.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "brightness.js" as Logic

Singleton {
    id: brightness

    // The backlight, such as "intel_backlight", or none.
    property string device
    // From 0 to 1.
    property real value
    // The external displays: { bus, name, model, value }, value from 0 to 1.
    property var external: []
    readonly property bool available: device !== "" || external.length > 0
    // A sun, for the button and the panel.
    readonly property string icon: "M5.4 8a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0-5.2 0zM8 1.6v1.5M8 12.9v1.5M1.6 8h1.5M12.9 8h1.5"
        + "M3.5 3.5l1.1 1.1M11.4 11.4l1.1 1.1M3.5 12.5l1.1-1.1M11.4 4.6l1.1-1.1"

    function refresh() {
        reader.running = true;
        readExternal();
    }

    // Never fully dark: the screen would look off.
    function percentOf(value: real): int {
        return Math.max(1, Math.min(100, Math.round(value * 100)));
    }

    function set(value: real) {
        const percent = percentOf(value);
        brightness.value = percent / 100;
        Quickshell.execDetached(["brightnessctl", "--class=backlight", "--device=" + device, "--quiet", "set", percent + "%"]);
    }

    // An external display's, by its bus.
    function setExternal(bus: int, value: real) {
        const percent = percentOf(value);
        external = external.map(d => d.bus === bus ? Object.assign({}, d, { value: percent / 100 }) : d);
        sending.pending = Object.assign({}, sending.pending, { [bus]: percent });
        if (!sending.running)
            sending.start();
    }

    // The wheel over the bar's button: the backlight, or else the first
    // external display.
    function step(change: real) {
        if (device)
            set(value + change);
        else if (external.length)
            setExternal(external[0].bus, external[0].value + change);
    }

    function readExternal() {
        if (!external.length || levels.running)
            return;
        levels.command = ["sh", "-c", 'for bus; do printf "%s " "$bus"; ddcutil --bus "$bus" getvcp 10 --brief || echo; done',
                          "sh", ...external.map(d => String(d.bus))];
        levels.running = true;
    }

    // brightnessctl --machine-readable prints "device,class,current,percent,max".
    Process {
        id: reader

        command: ["brightnessctl", "--class=backlight", "--machine-readable"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.split("\n")[0].split(",");
                brightness.device = fields.length === 5 ? fields[0] : "";
                if (brightness.device)
                    brightness.value = parseInt(fields[3]) / 100;
            }
        }
    }

    // The external displays, found again when the screens change.
    readonly property int screens: Quickshell.screens.length
    onScreensChanged: detector.running = true
    Process {
        id: detector

        command: ["ddcutil", "detect", "--terse"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                brightness.external = Logic.displays(text).map(d => Object.assign(d, { value: 0.5 }));
                brightness.readExternal();
            }
        }
    }
    Process {
        id: levels

        stdout: StdioCollector {
            onStreamFinished: {
                const found = Logic.levels(text);
                brightness.external = brightness.external.map(d => Object.assign({}, d, { value: found[d.bus] ?? d.value }));
            }
        }
    }
    // The last value asked of each display, by bus, sent at most every 250 ms.
    Timer {
        id: sending

        property var pending: ({})

        interval: 250
        onTriggered: {
            for (const bus in pending)
                Quickshell.execDetached(["ddcutil", "--bus", bus, "--noverify", "setvcp", "10", String(pending[bus])]);
            pending = {};
        }
    }
}
