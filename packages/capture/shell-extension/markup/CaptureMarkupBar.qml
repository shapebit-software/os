// The markup bar at the bottom of the capture overlay (CaptureWindow.qml),
// while a screenshot is marked up (CaptureMarkup.qml): its tools, its colors,
// Delete, Undo and Redo, and Copy and Save, or Share when an application
// asked for the screenshot. What it marks up is the screen's, and so it stays
// as it is in every language: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services
import qs.capture

CaptureBar {
    id: markupBar

    required property CaptureWindow window
    required property CaptureMarkup markup

    visible: window.marking

    Repeater {
        model: [
            { name: "Move", tip: qsTr("Move"), strokes: "M10 2.75v14.5M2.75 10h14.5M7.75 5 10 2.75 12.25 5M7.75 15 10 17.25 12.25 15M5 7.75 2.75 10 5 12.25M15 7.75 17.25 10 15 12.25" },
            { name: "Arrow", tip: qsTr("Arrow"), strokes: "M4 16L16 4M9.5 4H16v6.5" },
            { name: "Highlight", tip: qsTr("Highlight"), strokes: "M3 17h14M5 13.5l7.5-7.5 2.5 2.5L7.5 16H5z" },
            { name: "Pixelate", tip: qsTr("Pixelate"), strokes: "M3.5 3.5h13v13h-13zM3.5 7.83h13M3.5 12.17h13M7.83 3.5v13M12.17 3.5v13" },
            { name: "Number", tip: qsTr("Number"), strokes: "M3.5 10a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0-13 0zM8.8 7.8l1.4-1v6.6" },
            { name: "Text", tip: qsTr("Text"), strokes: "M4.5 5.5V4h11v1.5M10 4v12M8 16h4" },
        ]

        CaptureChoice {
            required property var modelData

            tip: modelData.tip
            strokes: modelData.strokes
            on: markupBar.markup.tool === modelData.name
            onActivated: {
                markupBar.markup.commit();
                markupBar.markup.tool = modelData.name;
            }
        }
    }
    CaptureDivider {}
    Repeater {
        model: Theme.pens

        Item {
            id: swatch

            required property color modelData
            required property int index
            readonly property bool current: Qt.colorEqual(markupBar.markup.ink, modelData)

            anchors.verticalCenter: parent?.verticalCenter
            width: 40
            height: 52

            // The color chosen, ringed.
            Rectangle {
                anchors.centerIn: parent
                visible: swatch.current
                width: 32
                height: 32
                radius: 16
                color: "transparent"
                border.color: Theme.accent
                border.width: 2
            }
            Rectangle {
                anchors.centerIn: parent
                width: swatchHover.hovered && !swatch.current ? 24 : 22
                height: width
                radius: width / 2
                color: swatch.modelData
                border.color: Theme.veil(0.2)
            }
            Press {
                name: qsTr("Pen %1").arg(swatch.index + 1)
                role: Accessible.RadioButton
                checkable: true
                checked: swatch.current
                onActivated: markupBar.markup.ink = swatch.modelData
            }
            HoverHandler {
                id: swatchHover
                cursorShape: Qt.PointingHandCursor
            }
        }
    }
    CaptureDivider {}
    CaptureOption {
        tip: qsTr("Delete")
        strokes: "M3.75 5.5h12.5M8 5.5V3.75h4V5.5M5.25 5.5l.75 10.75h8l.75-10.75M8.5 8.5v5M11.5 8.5v5"
        opacity: markupBar.markup.selected >= 0 ? 1 : 0.4
        onActivated: markupBar.markup.remove()
    }
    CaptureOption {
        tip: qsTr("Undo")
        strokes: "M7 4.5 3.5 8l3.5 3.5M3.5 8H12a4 4 0 0 1 0 8H9"
        directional: true
        opacity: markupBar.markup.history.length || markupBar.markup.editing ? 1 : 0.4
        onActivated: markupBar.markup.undo()
    }
    CaptureOption {
        tip: qsTr("Redo")
        strokes: "M13 4.5 16.5 8 13 11.5M16.5 8H8a4 4 0 0 0 0 8h3"
        opacity: markupBar.markup.future.length && !markupBar.markup.editing ? 1 : 0.4
        onActivated: markupBar.markup.redo()
    }
    CaptureDivider {}
    TextButton {
        visible: !markupBar.window.portal
        text: qsTr("Copy")
        strokes: "M7.25 7.25h9v9h-9zM12.75 7.25v-3.5h-9v9h3.5"
        onActivated: markupBar.window.copy()
    }
    TextButton {
        text: markupBar.window.portal ? qsTr("Share") : qsTr("Save")
        strokes: "M10 3.5v9M6.25 9 10 12.75 13.75 9M3.75 13.5v1.75a1.5 1.5 0 0 0 1.5 1.5h9.5a1.5 1.5 0 0 0 1.5-1.5V13.5"
        strong: true
        onActivated: markupBar.window.save()
    }

    // A button with an icon and a name: raised in white, or filled with the
    // accent for the action itself.
    component TextButton: Rectangle {
        id: textButton

        property alias text: label.text
        property string strokes
        property bool strong
        signal activated

        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Keys.onSpacePressed: activated()
        Keys.onReturnPressed: activated()
        Accessible.onPressAction: activated()
        Accessible.name: text

        anchors.verticalCenter: parent?.verticalCenter
        width: content.width + 32
        height: 44
        radius: 12
        color: strong ? (textHover.hovered ? Qt.darker(Theme.accent, 1.08) : Theme.accent)
            : textHover.hovered ? Theme.popoverHover : Theme.surface
        scale: textTap.pressed ? 0.96 : 1

        Behavior on scale { NumberAnimation { duration: Theme.duration(90) } }

        FocusRing {
            radius: textButton.radius + outset
        }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            z: -1
            radius: parent.radius
            color: textButton.strong ? Qt.darker(Theme.accent, 1.3) : Theme.veil(0.12)
        }
        Row {
            id: content

            anchors.centerIn: parent
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                gridWidth: 20
                gridHeight: 20
                strokeWidth: 1.6
                capStyle: ShapePath.RoundCap
                color: textButton.strong ? Theme.textOnAccent : Theme.ink
                strokes: textButton.strokes
            }
            Text {
                id: label
                anchors.verticalCenter: parent.verticalCenter
                color: textButton.strong ? Theme.textOnAccent : Theme.ink
                font { family: Theme.font; pixelSize: Theme.fontSize(14); weight: Font.DemiBold }
            }
        }

        TapHandler {
            id: textTap
            onTapped: textButton.activated()
        }
        HoverHandler {
            id: textHover
            cursorShape: Qt.PointingHandCursor
        }
    }
}
