// Welcome's step with the recommended apps (extension.qml, Recommended.qml), each
// with a switch, all on at first; locked while what was chosen installs.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.welcome

Column {
    spacing: 2

    Repeater {
        model: Recommended.apps

        Item {
            id: app

            required property var modelData
            readonly property bool on: Recommended.kept.includes(modelData.id)

            width: parent.width
            height: 40

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: app.modelData.name
                    color: app.on ? Theme.ink : Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
                }
                Text {
                    text: app.modelData.detail
                    color: Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                }
            }
            Switch {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                enabled: !Setup.working
                on: app.on
                onToggled: Recommended.toggle(app.modelData.id)
            }
        }
    }
}

