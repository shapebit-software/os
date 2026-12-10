// What the shell says in safe mode (Extensions.safe), at the top of each
// screen: only the extensions it needs are on, and how to try again. A
// notification cannot say it, as what shows notifications is an extension.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: notice

    required property ShellScreen modelData

    screen: modelData
    visible: Extensions.safe
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "safe-mode"
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    implicitWidth: text.width + 32
    implicitHeight: text.height + 16 + 12
    color: "transparent"

    Rectangle {
        y: 12
        width: parent.width
        height: parent.height - 12
        radius: height / 2
        color: Theme.hud(0.85)

        Text {
            id: text

            anchors.centerIn: parent
            text: qsTr("Safe mode: the shell failed again and again, so only what it needs is on. Sign out and in, or run %1, to try again.").arg("systemctl --user restart shapebit-shell")
            color: Theme.textOnDark
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }
}
