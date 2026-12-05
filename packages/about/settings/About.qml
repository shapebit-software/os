// What the computer is, for Settings > About (about.js): its name, which an
// administrator changes through hostnamectl; its model, processor, memory,
// and graphics; how it is kept safe; and what uses its storage (the storage
// helper). Read as Settings opens.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "about.js" as Logic

Singleton {
    id: about

    property string deviceName
    property string model
    property string processor
    property string memory
    property string graphics
    // "On", "Off", or "" without it; whether the system booted sealed; and
    // whether the person's home is encrypted.
    property string secureBoot
    property bool sealed
    property bool homeEncrypted
    // The storage helper's sizes, in bytes.
    property var storage: ({})

    function size(bytes: real): string {
        return Logic.size(bytes);
    }

    // Names the computer, which asks for an administrator; then reads again.
    function setDeviceName(name: string) {
        if (!name.trim() || name.trim() === deviceName)
            return;
        setter.command = ["hostnamectl", "set-hostname", name.trim()];
        setter.running = true;
    }
    // Reads it all again; the storage takes a moment longer.
    function read() {
        reader.running = true;
        measurer.running = true;
    }
    // Empties the person's trash, then measures again.
    function emptyTrash() {
        emptier.running = true;
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn)
                about.read();
        }
    }

    Process {
        id: reader

        command: ["sh", "-c", 'echo "--- cpu"; lscpu -J; echo "--- memory"; grep MemTotal /proc/meminfo; '
            + 'echo "--- graphics"; for c in 0300 0302 0380; do lspci -mm -d ::$c; done; '
            + 'echo "--- secureboot"; mokutil --sb-state; echo "--- cmdline"; cat /proc/cmdline; '
            + 'echo "--- home"; homectl inspect --json=short "$USER"; echo "--- host"; hostnamectl --json=short; '
            + 'echo "--- dmi"; for f in sys_vendor product_name product_version; do cat /sys/class/dmi/id/$f || echo; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const s = Logic.sections(text);
                about.processor = Logic.processor(s.cpu ?? "");
                about.memory = Logic.memory(s.memory ?? "");
                about.graphics = Logic.graphics(s.graphics ?? "");
                about.secureBoot = Logic.secureBoot(s.secureboot ?? "");
                about.sealed = Logic.sealed(s.cmdline ?? "");
                about.homeEncrypted = Logic.homeEncrypted(s.home ?? "");
                about.deviceName = Logic.deviceName(s.host ?? "");
                about.model = Logic.model(s.dmi ?? "");
            }
        }
    }
    Process {
        id: measurer

        command: ["/usr/libexec/desktop/storage"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    about.storage = JSON.parse(text);
                } catch (error) {
                    about.storage = {};
                }
            }
        }
    }
    Process {
        id: setter

        onRunningChanged: {
            if (!running)
                reader.running = true;
        }
    }
    Process {
        id: emptier

        command: ["gio", "trash", "--empty"]
        onRunningChanged: {
            if (!running)
                measurer.running = true;
        }
    }
}
