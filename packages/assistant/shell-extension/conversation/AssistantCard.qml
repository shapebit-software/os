// An action of the assistant among its messages, as in the demo: what it is,
// and below, what can be done with it. A proposed one waits: Apply does it
// once, Always allow does it and lets the assistant do the like from then on
// (only changes and looks at the screen, never what asks every time), Don't
// refuses. A change done in this session can be undone.
import QtQuick
import qs.controls
import qs.services
import qs.assistant

Rectangle {
    id: card

    required property var message
    readonly property string phase: message.state ?? "running"
    readonly property bool proposed: phase === "proposed"
    readonly property string heading: ({
        proposed: message.risk === "confirm" ? qsTr("Confirm") : qsTr("Proposed action"),
        running: qsTr("Working"),
        done: message.risk === "read" || message.risk === "see" ? qsTr("Checked") : qsTr("Applied"),
        failed: qsTr("Failed"),
        declined: qsTr("Not done"),
        cancelled: qsTr("Stopped"),
        undone: qsTr("Undone"),
    })[phase] ?? phase

    width: parent?.width ?? 300
    height: column.height
    color: "transparent"
    border.color: Theme.veil(0.12)

    Column {
        id: column

        width: parent.width

        Column {
            width: parent.width
            padding: 10
            spacing: 5

            Text {
                text: card.heading.toUpperCase()
                color: card.phase === "failed" ? Theme.danger : Theme.inkFaint
                font { family: Theme.mono; pixelSize: Theme.fontSize(10); letterSpacing: 1 }
            }
            Text {
                width: parent.width - 20
                text: card.message.title ?? ""
                color: Theme.ink
                wrapMode: Text.Wrap
                font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
            }
            Text {
                width: parent.width - 20
                visible: text !== ""
                text: card.phase === "failed" ? card.message.error ?? ""
                    : card.phase === "done" && card.message.risk === "change" ? "" : card.message.detail ?? ""
                color: card.phase === "failed" ? Theme.danger : Theme.inkFaint
                wrapMode: Text.Wrap
                font { family: Theme.mono; pixelSize: Theme.fontSize(11) }
            }
        }

        // What can be done with it.
        Rectangle {
            visible: card.proposed || card.message.undoable === true
            width: parent.width
            height: 1
            color: Theme.veil(0.07)
        }
        Row {
            visible: card.proposed
            padding: 7
            leftPadding: 10
            spacing: 5

            CardButton {
                text: card.message.risk === "confirm" ? card.message.title : qsTr("Apply")
                strong: true
                onActivated: Assistant.answer(card.message.id, "apply")
            }
            CardButton {
                visible: card.message.risk === "change" || card.message.risk === "see"
                text: qsTr("Always allow")
                tip: Assistant.groups[card.message.group] ?? ""
                onActivated: Assistant.answer(card.message.id, "always")
            }
            CardButton {
                text: card.message.risk === "confirm" ? "Cancel" : "Don't"
                onActivated: Assistant.answer(card.message.id, "decline")
            }
        }
        Item {
            visible: !card.proposed && card.message.undoable === true
            width: parent.width
            height: 30

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Applied")
                color: Theme.inkFaint
                font { family: Theme.font; pixelSize: Theme.fontSize(11) }
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: qsTr("Undo")
                color: Theme.accentText
                font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Medium }

                Press {
                    name: qsTr("Undo")
                    onActivated: Assistant.undo(card.message.id)
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }

    component CardButton: Rectangle {
        id: button

        property alias text: label.text
        property bool strong
        property string tip
        signal activated

        width: label.width + 22
        height: 24
        color: strong ? Theme.accent : buttonHover.hovered ? Theme.veil(0.07) : "transparent"
        border.color: strong ? "transparent" : Theme.veil(0.12)

        Text {
            id: label
            anchors.centerIn: parent
            color: button.strong ? Theme.textOnAccent : Theme.inkSoft
            font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: button.strong ? Font.Medium : Font.Normal }
        }

        Press {
            name: label.text
            onActivated: button.activated()
        }
        HoverHandler {
            id: buttonHover
            cursorShape: Qt.PointingHandCursor
        }
    }
}
