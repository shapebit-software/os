// A recovery key just made, as its `keeper` has it (KeyKeeper.qml): the
// person's own, on RecoveryKeyPage.qml and PasswordPage.qml, or the
// computer's (packages/about). Its QR code, for a phone to keep, the key in
// groups to write down, and copying it or saving it to a USB stick.
pragma ComponentBehavior: Bound
import QtQuick
import qs.account
import qs.controls
import qs.services

Row {
    id: view

    property KeyKeeper keeper: RecoveryKey.keeper

    visible: keeper.key !== ""
    spacing: 20

    Image {
        width: 132
        height: 132
        source: view.keeper.qrVersion > 0 ? `file://${view.keeper.qrPath}?${view.keeper.qrVersion}` : ""
        sourceSize { width: 132; height: 132 }
        smooth: false
        cache: false
        Accessible.name: qsTr("The key as a QR code")
    }
    Column {
        spacing: 10

        Text {
            // Four groups a line, as people copy it down.
            text: view.keeper.key.split("-").reduce((lines, group, i) => lines + (i === 0 ? "" : i % 4 === 0 ? "\n" : "-") + group, "")
            color: Theme.ink
            font { family: Theme.mono; pixelSize: Theme.fontSize(14) }
            Accessible.name: view.keeper.key
        }
        Row {
            spacing: 8

            DialogButton {
                text: qsTr("Copy")
                onActivated: view.keeper.copy()
            }
            Repeater {
                model: view.keeper.sticks

                DialogButton {
                    required property string modelData
                    text: qsTr("Save to %1").arg(modelData.split("/").pop())
                    onActivated: view.keeper.save(modelData)
                }
            }
        }
        Text {
            width: 220
            wrapMode: Text.Wrap
            text: view.keeper.saved ? qsTr("Saved to the USB stick.") : view.keeper.saveError
                || (view.keeper.sticks.length === 0 ? qsTr("Plug in a USB stick to save it there.") : "")
            color: view.keeper.saveError ? Theme.dangerInk : Theme.inkFaint
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }

    // USB sticks come and go while the key shows.
    Timer {
        interval: 2000
        repeat: true
        running: view.visible
        triggeredOnStart: true
        onTriggered: view.keeper.findSticks()
    }
}
