// A page of Settings to change the account's password: the current one, and
// the new one twice. systemd-homed changes it with the home's encryption, so
// the current password, or the recovery key, must be right; homectl takes
// both from its environment, which only this account can read, not from its
// command line. Once the home has a recovery key, systemd-homed changes the
// password only with a new key, so the change makes one and shows it, in
// the old one's place (RecoveryKey.qml).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.account
import qs.controls
import qs.services

Column {
    id: page

    property string message
    property bool messageIsError
    // Whether this change goes through RecoveryKey, with a new key.
    property bool withKey
    readonly property bool busy: changer.running || RecoveryKey.busy
    readonly property bool ready: current.text !== "" && next.text !== "" && repeated.text !== "" && !busy

    function change() {
        if (next.text !== repeated.text) {
            message = qsTr("The new passwords differ");
            messageIsError = true;
            return;
        }
        message = "";
        withKey = RecoveryKey.has;
        if (withKey) {
            RecoveryKey.change(current.text, next.text);
        } else {
            changer.environment = { PASSWORD: current.text, NEWPASSWORD: next.text };
            changer.running = true;
        }
    }
    function changed() {
        clear();
        message = qsTr("Password changed");
        messageIsError = false;
    }

    function clear() {
        for (const field of [current, next, repeated])
            field.text = "";
        message = "";
    }

    spacing: 14
    onVisibleChanged: {
        clear();
        RecoveryKey.forget();
        if (visible) {
            RecoveryKey.read();
            current.forceActiveFocus();
        }
    }
    Component.onDestruction: RecoveryKey.forget()

    Connections {
        target: RecoveryKey
        enabled: page.withKey

        function onDone(ok: bool) {
            page.withKey = false;
            if (ok) {
                page.changed();
                page.message = qsTr("Password changed. Your recovery key changed too: keep the new one.");
            } else {
                page.message = RecoveryKey.error;
                page.messageIsError = true;
            }
        }
    }

    AccountField {
        id: current
        password: true
        busy: page.busy
        // systemd-homed takes the recovery key in the password's place,
        // as after signing in with it (RecoveryKey.qml).
        placeholder: qsTr("Current password or recovery key")
        next: next
    }
    AccountField {
        id: next
        password: true
        busy: page.busy
        placeholder: qsTr("New password")
        next: repeated
    }
    AccountField {
        id: repeated
        password: true
        busy: page.busy
        placeholder: qsTr("New password again")
        onDone: {
            if (page.ready)
                page.change();
        }
    }

    Text {
        width: 360
        wrapMode: Text.Wrap
        text: page.busy ? qsTr("Changing…") : page.message
        color: page.messageIsError ? Theme.dangerInk : Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    Rectangle {
        width: label.width + 28
        height: 32
        color: page.ready ? Theme.accent : Theme.disabled

        Text {
            id: label
            anchors.centerIn: parent
            text: qsTr("Change password")
            color: Theme.textOnAccent
            font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
        }
        Press {
            name: label.text
            enabled: page.ready
            onActivated: page.change()
        }
        HoverHandler {
            cursorShape: page.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
    }

    Process {
        id: changer

        command: ["homectl", "passwd", Account.user]
        stderr: StdioCollector {
            id: errors
        }
        onRunningChanged: {
            if (running)
                return;
            // homectl says nothing on success; otherwise its first line says
            // why, such as "Password too weak: The password is shorter than
            // 8 characters".
            const error = errors.text.trim().split("\n")[0];
            if (error) {
                page.message = error.startsWith("Password incorrect") ? qsTr("The current password is wrong")
                    : error.startsWith("Password too weak: ") ? qsTr("Too weak: %1").arg(error.slice(19)) : error;
                page.messageIsError = true;
            } else {
                page.changed();
            }
            changer.environment = {};
        }
    }

    // The new key, when the home has one; the old one stopped working.
    RecoveryKeyView {}
}
