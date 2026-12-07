// The recovery key just made (RecoveryKey.qml), on RecoveryKeyPage.qml and
// PasswordPage.qml: its QR code, for a phone to keep, the key in groups to
// write down, and copying it or saving it to a USB stick.
pragma ComponentBehavior: Bound
import QtQuick
import qs.account
import qs.controls
import qs.services

Row {
    id: view

    visible: RecoveryKey.key !== ""
    spacing: 20

    Image {
        width: 132
        height: 132
        source: RecoveryKey.qrVersion > 0 ? `file://${RecoveryKey.qrPath}?${RecoveryKey.qrVersion}` : ""
        sourceSize { width: 132; height: 132 }
        smooth: false
        cache: false
        Accessible.name: qsTr("The key as a QR code")
    }
    Column {
        spacing: 10

        Text {
            // Four groups a line, as people copy it down.
            text: RecoveryKey.key.split("-").reduce((lines, group, i) => lines + (i === 0 ? "" : i % 4 === 0 ? "\n" : "-") + group, "")
            color: Theme.ink
            font { family: Theme.mono; pixelSize: Theme.fontSize(14) }
            Accessible.name: RecoveryKey.key
        }
        Row {
            spacing: 8

            DialogButton {
                text: qsTr("Copy")
                onActivated: RecoveryKey.copy()
            }
            Repeater {
                model: RecoveryKey.sticks

                DialogButton {
                    required property string modelData
                    text: qsTr("Save to %1").arg(modelData.split("/").pop())
                    onActivated: RecoveryKey.save(modelData)
                }
            }
        }
        Text {
            width: 220
            wrapMode: Text.Wrap
            text: RecoveryKey.saved ? qsTr("Saved to the USB stick.") : RecoveryKey.saveError
                || (RecoveryKey.sticks.length === 0 ? qsTr("Plug in a USB stick to save it there.") : "")
            color: RecoveryKey.saveError ? Theme.dangerInk : Theme.inkFaint
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }

    // USB sticks come and go while the key shows.
    Timer {
        interval: 2000
        repeat: true
        running: view.visible
        onTriggered: RecoveryKey.read()
    }
}
