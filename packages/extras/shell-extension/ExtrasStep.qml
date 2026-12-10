// Welcome's step with the extras (extension.qml, Offered.qml), each with a
// switch, on at first if the computer has memory enough; locked while what
// was chosen installs.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.welcome

Column {
    spacing: 8

    Repeater {
        model: Offered.list

        Item {
            id: extraItem

            required property var modelData
            readonly property bool on: Offered.kept.includes(modelData.id)

            width: parent.width
            height: extraText.height + 8

            Column {
                id: extraText

                anchors.left: parent.left
                anchors.leftMargin: 4
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: `${extraItem.modelData.name} · ${Extras.sizeOf(extraItem.modelData)}`
                    color: extraItem.on ? Theme.ink : Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: extraItem.modelData.detail
                    color: Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                }
            }
            Switch {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                enabled: !Setup.working
                on: extraItem.on
                onToggled: Offered.toggle(extraItem.modelData.id)
            }
        }
    }
}
