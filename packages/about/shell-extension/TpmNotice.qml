// A notification, once a session, after the computer asked for the recovery
// key because the TPM refused, and then let the TPM open the disk again
// (disk-keys, packages/boot): as after a firmware update, or someone
// changing the firmware's settings, which the person should know about.
// Told once a session: the note is in /run, the telling in the session's
// runtime folder.
pragma Singleton
pragma Translator: "about"
import QtQuick
import Quickshell
import Quickshell.Io
import qs.notifications

Singleton {
    id: notice

    readonly property bool resealed: note.loaded

    FileView {
        id: note

        path: "/run/shapebit/disk-keys/resealed"
        printErrors: false
        onLoaded: told.reload()
    }
    FileView {
        id: told

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/disk-keys-told`
        printErrors: false
        preload: false
        onLoadFailed: {
            Notifications.post(qsTr("Security"), "security-high",
                qsTr("The firmware or Secure Boot changed"),
                qsTr("So the computer asked for the recovery key; it opens the disk by itself again. If nobody updated the firmware or changed its settings, someone may have tampered with this computer."),
                "settings:about", false);
            told.setText("");
        }
    }
}
