// Making the person's recovery key (RecoveryKey.qml), as Welcome's step and
// as a page of Settings > Account: their password, then the key, to write
// down, photograph as a QR code, copy, or save to a USB stick, kept somewhere
// other than this computer. The key shows only here, until the page closes.
pragma ComponentBehavior: Bound
import QtQuick
import qs.account
import qs.controls
import qs.services

Column {
    id: page

    readonly property bool ready: password.text !== "" && !RecoveryKey.busy

    function make() {
        RecoveryKey.make(password.text);
        password.text = "";
    }

    spacing: 14
    onVisibleChanged: {
        RecoveryKey.forget();
        password.text = "";
        if (visible) {
            RecoveryKey.read();
            password.forceActiveFocus();
        }
    }
    Component.onDestruction: RecoveryKey.forget()

    Text {
        width: 360
        wrapMode: Text.Wrap
        text: RecoveryKey.key ? qsTr("Keep this key somewhere other than this computer. Anyone who has it can open your home.")
            : RecoveryKey.has ? qsTr("You have a recovery key. A new one replaces it: the old one stops working.")
            : qsTr("If you forget your password, a recovery key is the only way into your home: no one else can open it.")
        color: Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    // Asking for the password.
    Column {
        visible: !RecoveryKey.key
        spacing: 14

        AccountField {
            id: password
            password: true
            busy: RecoveryKey.busy
            placeholder: qsTr("Your password")
            onDone: {
                if (page.ready)
                    page.make();
            }
        }
        Text {
            height: 16
            text: RecoveryKey.busy ? qsTr("Making the key…") : RecoveryKey.error
            color: RecoveryKey.busy ? Theme.textBody : Theme.dangerInk
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
        DialogButton {
            strong: true
            enabled: page.ready
            text: RecoveryKey.has ? qsTr("Make a new key") : qsTr("Make a key")
            onActivated: page.make()
        }
    }

    RecoveryKeyView {}
}
