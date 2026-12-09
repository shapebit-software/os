// Shows the device recovery key once, with its QR code (qrcode.h). The installation completes only when
// the user confirms that it is saved.
import QtQuick
import QtQuick.Layouts
import Installer

Step {
    id: page

    property string recoveryKey

    objectName: "recovery-key"
    number: 8
    heading: qsTr("Save your recovery key")
    subtitle: qsTr("If this computer ever can’t unlock its disk, only this key can.")
    contentWidth: 536
    backVisible: false
    nextText: qsTr("Finish")
    nextEnabled: saved.checked && recoveryKey !== ""
    onNext: {
        recoveryKey = ""
        Backend.acknowledge()
    }
    Component.onCompleted: recoveryKey = Backend.takeRecoveryKey()

    Panel {
        Layout.fillWidth: true
        implicitHeight: Math.max(qr.height, key.implicitHeight) + 40

        // A phone keeps the key as a photo of this.
        QrCode {
            id: qr
            objectName: "qrCode"
            // The code, then the key, which reads left to right: not mirrored.
            x: 20
            y: 20
            width: 120
            height: 120
            text: page.recoveryKey
            // Its own black on white, never the theme's: what phones read best.
            Accessible.role: Accessible.Graphic
            Accessible.name: qsTr("The key as a QR code")
        }
        Text {
            id: key
            objectName: "recoveryKey"
            // Beside the code, in the box less its margins: not mirrored.
            x: qr.x + qr.width + 20
            anchors.verticalCenter: qr.verticalCenter
            width: parent.width - x - 20
            // Four groups a line, as people copy it down.
            text: page.recoveryKey.split("-").reduce((lines, group, i) => lines + (i === 0 ? "" : i % 4 === 0 ? "\n" : "-") + group, "")
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 16
            // A real key's lines fit; longer text, such as the simulated
            // key's, gets smaller.
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            lineHeight: 1.4
            Accessible.name: page.recoveryKey
        }
    }
    Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: qsTr("Write it down or photograph the code, and keep it away from this computer. It is not shown again, and a lost key can’t be restored.")
        color: Theme.muted
        font.pixelSize: 12
        lineHeight: 1.3
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        Check {
            id: saved
            objectName: "saved"
        }
        Text {
            Layout.fillWidth: true
            text: qsTr("I saved my recovery key")
            color: Theme.text
            font.pixelSize: 13
            font.weight: Font.DemiBold
            TapHandler { onTapped: saved.toggle() }
        }
    }
}
