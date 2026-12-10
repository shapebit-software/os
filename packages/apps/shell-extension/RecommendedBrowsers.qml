// Welcome's step that picks the default browser (extension.qml, Recommended.qml),
// none picked at first; locked while what was chosen installs.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.welcome

Grid {
    columns: 2
    spacing: 10

    Repeater {
        model: Recommended.browsers

        Rectangle {
            id: card

            required property var modelData
            readonly property bool picked: Recommended.browser === modelData.id
            readonly property bool locked: Setup.working

            width: 255
            height: 64
            radius: Theme.rounded ? 10 : 0
            color: picked ? Theme.accentSoft : cardHover.hovered && !locked ? Theme.veil(0.08) : Theme.veil(0.04)
            border.width: picked ? 1.5 : 0
            border.color: Theme.accent

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: card.modelData.name
                    color: Theme.ink
                    font { family: Theme.font; pixelSize: Theme.fontSize(14); weight: Font.Medium }
                }
                Text {
                    text: card.picked && Setup.progressOf(Recommended.browserChoices[0]).state === "done"
                        ? qsTr("Installed · your default browser") : card.modelData.from
                    color: Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                }
            }
            HoverHandler {
                id: cardHover
                cursorShape: card.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
            }
            Press {
                name: card.modelData.name
                checkable: true
                checked: card.picked
                enabled: !card.locked
                onActivated: Recommended.browser = card.modelData.id
            }
        }
    }
}

