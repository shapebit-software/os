// Settings > About > Computer recovery key: asking for a new key for the disk,
// which the computer makes when it restarts (ComputerKey.qml), then showing
// it, to write down, photograph as a QR code, copy, or save to a USB stick
// (RecoveryKeyView.qml); once the person has it, the old one stops working.
// The key shows only here, until the page closes.
import QtQuick
import qs.about
import qs.account
import qs.controls
import qs.services

Column {
    spacing: 14
    Component.onCompleted: ComputerKey.refresh()
    onVisibleChanged: {
        ComputerKey.forget();
        if (visible)
            ComputerKey.refresh();
    }
    Component.onDestruction: ComputerKey.forget()

    Text {
        width: 360
        wrapMode: Text.Wrap
        text: ComputerKey.keeper.key ? qsTr("Keep this key somewhere other than this computer. With it, anyone can read the disk. Once you have it, the old key stops working.")
            : ComputerKey.kept ? qsTr("Your new key works now. The old one no longer does.")
            : ComputerKey.ready ? qsTr("Your new key is ready. Until you have it, the old one still works.")
            : ComputerKey.asked ? qsTr("The computer makes the new key when it restarts. Until you have it, the old one still works.")
            : qsTr("The computer unlocks its disk by itself. If it ever can’t, such as after a repair, only the recovery key can. A new key replaces the one you have, and the computer makes it when it restarts.")
        color: Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    Text {
        visible: text !== ""
        text: ComputerKey.error
        color: Theme.dangerInk
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    Row {
        spacing: 8

        DialogButton {
            visible: !ComputerKey.asked && !ComputerKey.ready && !ComputerKey.kept
            strong: true
            enabled: !ComputerKey.busy
            text: qsTr("Make a new key")
            onActivated: ComputerKey.ask()
        }
        DialogButton {
            visible: ComputerKey.asked && !ComputerKey.ready
            strong: true
            text: qsTr("Restart now")
            onActivated: ComputerKey.restart()
        }
        DialogButton {
            visible: ComputerKey.asked && !ComputerKey.ready
            enabled: !ComputerKey.busy
            text: qsTr("Cancel")
            onActivated: ComputerKey.cancel()
        }
        DialogButton {
            visible: ComputerKey.ready && !ComputerKey.keeper.key
            strong: true
            enabled: !ComputerKey.busy
            text: qsTr("Show the key")
            onActivated: ComputerKey.show()
        }
        DialogButton {
            visible: ComputerKey.keeper.key !== ""
            strong: true
            enabled: !ComputerKey.busy
            text: qsTr("I have the key")
            onActivated: ComputerKey.keep()
        }
    }

    RecoveryKeyView {
        keeper: ComputerKey.keeper
    }
}
