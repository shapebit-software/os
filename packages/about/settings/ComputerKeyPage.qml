// Settings > About > Computer recovery key: making a new key for the disk
// (ComputerKey.qml), then showing it, to write down, photograph as a QR
// code, copy, or save to a USB stick (RecoveryKeyView.qml). The key shows
// only here, until the page closes.
import QtQuick
import qs.about
import qs.account
import qs.controls
import qs.services

Column {
    spacing: 14
    onVisibleChanged: ComputerKey.forget()
    Component.onDestruction: ComputerKey.forget()

    Text {
        width: 360
        wrapMode: Text.Wrap
        text: ComputerKey.keeper.key ? qsTr("Keep this key somewhere other than this computer. With it, anyone can read the disk.")
            : qsTr("The computer unlocks its disk by itself. If it ever can’t, such as after a repair, only the recovery key can. A new key replaces the one you have: the old one stops working.")
        color: Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    Column {
        visible: !ComputerKey.keeper.key
        spacing: 14

        Text {
            height: 16
            text: ComputerKey.busy ? qsTr("Making the key…") : ComputerKey.error
            color: ComputerKey.busy ? Theme.textBody : Theme.dangerInk
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
        DialogButton {
            strong: true
            enabled: !ComputerKey.busy
            text: qsTr("Make a new key")
            onActivated: ComputerKey.make()
        }
    }

    RecoveryKeyView {
        keeper: ComputerKey.keeper
    }
}
