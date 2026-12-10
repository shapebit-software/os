// A page of Settings to change the person's own name, which the lock screen
// and the system menu show: systemd-homed keeps it in the home's record, so
// it takes the person's password (Users.qml).
import QtQuick
import qs.account
import qs.controls
import qs.services

Column {
    id: page

    property bool busy
    property string message
    readonly property bool ready: name.text.trim() !== "" && password.text !== "" && !busy

    function change() {
        busy = true;
        message = "";
        Users.rename(name.text.trim(), password.text);
    }

    spacing: 14
    onVisibleChanged: {
        name.text = Account.displayName;
        password.text = "";
        message = "";
        if (visible)
            name.forceActiveFocus();
    }

    Connections {
        target: Users

        function onDone(ok: bool) {
            if (!page.busy)
                return;
            page.busy = false;
            password.text = "";
            page.message = ok ? qsTr("Name changed") : Users.error.startsWith("Password incorrect") ? qsTr("The password is wrong") : Users.error;
        }
    }

    AccountField {
        id: name
        busy: page.busy
        placeholder: qsTr("Name")
        next: password
    }
    AccountField {
        id: password
        password: true
        busy: page.busy
        placeholder: qsTr("Your password")
        onDone: {
            if (page.ready)
                page.change();
        }
    }
    Text {
        height: 16
        text: page.busy ? "Changing…" : page.message
        color: page.message && page.message !== qsTr("Name changed") ? Theme.dangerInk : Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    DialogButton {
        strong: true
        text: qsTr("Change name")
        opacity: page.ready ? 1 : 0.5
        onActivated: {
            if (page.ready)
                page.change();
        }
    }
}
